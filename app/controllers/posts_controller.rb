# frozen_string_literal: true

# PostsController lets a logged-in pet owner draft private care-request posts (issue #17).
# Index/new/create stay on the current owner's profile. Show hides anyone else's
# private post behind "Post not found" instead of revealing that it exists.
# Issue #30: any logged-in user (a sitter too) can open a published post, where sitters make offers.
class PostsController < ApplicationController
  include InlineCareTaskBuilder
  include PostViewable

  before_action :require_login
  before_action :require_owner_profile, except: [ :show ]
  before_action :set_own_post, only: [ :edit, :update, :destroy, :available_care_tasks ]
  before_action :set_viewable_post, only: [ :show ]
  # GET /posts
  def index
    @posts = owner_profile.posts.includes({ pets: { photo_attachment: :blob } }, care_tasks: :pet).with_attached_image.order(created_at: :desc)
  end

  # GET /posts/new
  def new
    @post = owner_profile.posts.build
    @pets = owner_pets
    @available_tasks = owner_tasks
  end

  # POST /posts
  def create
    permitted = post_params
    @post = owner_profile.posts.build(permitted.except(:new_care_task, :new_care_tasks, :care_task_ids))

    selected_existing_tasks = fetch_selected_existing_tasks(permitted)
    inline_records = build_inline_task_records(permitted)

    if save_post_with_tasks(selected_existing_tasks, inline_records, permitted)
      redirect_to posts_path, notice: "Post created"
    else
      prepare_new_form_data(selected_existing_tasks, inline_records, permitted)
      render :new, status: :unprocessable_content
    end
  end

  # GET /posts/:id
  def show
    @post_care_tasks = @post.care_tasks.includes(:pet).order(:created_at, :id)
    @schedule = DailySchedule.new(@post, tasks: @post_care_tasks)
    sitter_profile = current_account.caretaker_profile
    @my_offer = @post.offers.find_by(caretaker_profile: sitter_profile) if sitter_profile
    # Issue #31: the owner sees the offers on their post to accept or decline.
    @offers = @post.offers.includes(caretaker_profile: :account).order(:created_at) if @owns_post
    # Issue #34: comments on the post (eager-load author avatars for #196).
    @comments = @post.comments.includes(account: { avatar_attachment: :blob })
    load_sitter_task_records(sitter_profile)
  end

  def edit
    load_edit_form_data(@post.pets)
    restore_draft
  end

  def update
    permitted = post_params
    base_params = permitted.except(:new_care_task, :new_care_tasks, :care_task_ids)

    updated = false
    ActiveRecord::Base.transaction do
      raise ActiveRecord::Rollback unless @post.update(base_params)

      if permitted.key?(:care_task_ids)
        task_ids = Array(permitted[:care_task_ids]).map(&:to_i).reject(&:zero?).uniq
        @post.care_tasks = owner_tasks.where(id: task_ids, pet_id: @post.pet_ids)
      end
      updated = true
    end

    if updated
      redirect_to posts_path, notice: "Post updated"
    else
      load_edit_form_data(owner_pets.where(id: @post.pet_ids))
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    if @post.destroy
      redirect_to posts_path, notice: "Post deleted", status: :see_other
    else
      redirect_to post_path(@post), alert: @post.errors.full_messages.to_sentence, status: :see_other
    end
  end

  # GET /posts/:id/available_care_tasks
  def available_care_tasks
    selected_ids = Array(params[:pet_ids]).map(&:to_i).reject(&:zero?)
    selected_pets = owner_pets.where(id: selected_ids)

    exclude_ids = if params.key?(:exclude_task_ids)
                    Array(params[:exclude_task_ids]).map(&:to_i).reject(&:zero?)
    else
                    @post.care_task_ids
    end

    tasks = CareTask.where(pet_id: selected_pets.select(:id))
                    .where.not(id: exclude_ids)
                    .includes(:pet)
                    .order(:name)

    render json: {
      pets: selected_pets.map { |p| { id: p.id, name: p.name } },
      tasks: tasks.map { |t| task_json(t) }
    }
  end

  private

  # Issue #40: the booked sitter records care tasks on the post page and sees today's records under each one.
  def load_sitter_task_records(sitter_profile)
    booking = @post.booking
    return unless booking && sitter_profile && booking.offer.caretaker_profile_id == sitter_profile.id

    @sitter_booking = booking
    @todays_task_executions = booking.task_executions.on_day(Date.current).order(:performed_at).group_by(&:care_task_id)
  end

  def task_json(task)
    {
      id: task.id,
      pet_id: task.pet_id,
      pet_name: task.pet.name,
      summary: task.summary,
      notes: task.notes,
      label: task.display_with_details
    }
  end

  def load_edit_form_data(pets_scope)
    @pets = owner_pets
    @post_pets = pets_scope.order(:name)
    @post_care_tasks = @post.care_tasks.includes(:pet).order(:created_at, :id)
    @available_tasks = CareTask.where(pet_id: @post.pet_ids)
                               .where.not(id: @post.care_task_ids)
                               .includes(:pet)
                               .order(:name)
  end

  def fetch_selected_existing_tasks(permitted)
    task_ids = Array(permitted[:care_task_ids]).map(&:to_i).reject(&:zero?)
    task_ids << params[:saved_care_task_picker].to_i if params[:saved_care_task_picker].present?
    task_ids = task_ids.reject(&:zero?).uniq
    return [] if task_ids.empty?

    owner_tasks.where(id: task_ids, pet_id: @post.pet_ids).order(:created_at, :id).to_a
  end

  def build_inline_task_records(permitted)
    collect_inline_task_entries(permitted).map do |entry|
      attrs = entry[:attrs]
      pet = owner_pets.find_by(id: attrs[:pet_id])
      task = build_care_task_from_attrs(attrs, pet)
      { source: entry[:source], task: task, pet_selected: pet.present? && @post.pet_ids.include?(pet.id) }
    end
  end

  def validate_post_and_tasks(selected_existing_tasks, inline_records)
    selected_existing_tasks.each do |task|
      @post.post_care_tasks.build(care_task: task)
    end
    @post.valid?

    seen_names = Set.new
    inline_records.each do |entry|
      task = entry[:task]
      task.valid?

      if task.pet.present? && !entry[:pet_selected]
        @post.errors.add(:base, "#{task_error_label(task)}: Pet must be selected for this post")
      elsif task.pet.nil?
        @post.errors.add(:base, "#{task_error_label(task)}: Please select a pet")
      end

      if task.pet_id.present? && task.name.present?
        key = [ task.pet_id, task.name.downcase ]
        if seen_names.include?(key)
          task.errors.add(:name, "has already been added for this pet")
        else
          seen_names << key
        end
      end

      task.errors.each do |error|
        next if error.attribute == :pet

        @post.errors.add(:base, "#{task_error_label(task)}: #{error.full_message}")
      end
    end

    @post.errors.empty?
  end

  def save_post_with_tasks(selected_existing_tasks, inline_records, permitted)
    return false unless validate_post_and_tasks(selected_existing_tasks, inline_records)

    ActiveRecord::Base.transaction do
      @post.save!
      inline_records.each do |entry|
        task = entry[:task]
        task.save!
        @post.post_care_tasks.create!(care_task: task)
      end
    end
    true
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique => e
    existing_errors = @post.errors.full_messages
    @post = owner_profile.posts.build(permitted.except(:new_care_task, :new_care_tasks, :care_task_ids))
    existing_errors.each { |msg| @post.errors.add(:base, msg) }
    @post.errors.add(:base, friendly_task_persistence_error(e)) if @post.errors.empty?
    false
  end

  def prepare_new_form_data(selected_existing_tasks, inline_records, permitted)
    @pets = owner_pets
    @available_tasks = owner_tasks
    @preserved_saved_tasks = selected_existing_tasks
    @preserved_inline_tasks = inline_records.select { |entry| entry[:source] == :list }.map { |entry| entry[:task] }
    @submitted_new_care_task = build_submitted_care_task_form(permitted[:new_care_task])
  end

  def owner_tasks
    CareTask.joins(:pet).where(pets: { pet_owner_profile_id: owner_profile.id }).includes(:pet).order(:name)
  end

  def owner_profile
    current_account.pet_owner_profile
  end

  def owner_pets
    owner_profile.pets.order(:name)
  end

  def require_owner_profile
    return if owner_profile.present?
    flash[:alert] = "Set up an owner profile to post care requests"
    redirect_to account_path
  end

  # Issue #99: fill in the unsaved changes kept (PostDraftsController) while the owner edited one of this
  # post's care tasks. The draft is used once, and only when coming back from that task (restore_draft).
  def restore_draft
    draft = session.delete(:post_draft)
    return unless params[:restore_draft].present? && draft.is_a?(Hash) && draft["post_id"] == @post.id

    @post.assign_attributes(draft["fields"].to_h.slice(*Post::DRAFT_FIELDS.map(&:to_s)))
    @checked_pet_ids = Array(draft["pet_ids"]).map(&:to_i)
  end

  def set_own_post
    @post = owner_profile.posts.find_by(id: params[:id])
    return if @post

    render :not_found, status: :not_found
  end

  # vis check is not needed, the model defaults the posts to "private".
  # pet_ids: [] lets the form submit a list of checked pet ids
  def post_params
    params.require(:post).permit(
      :title,
      :start_date,
      :end_date,
      :service_type,
      :place,
      :place_name,
      :place_address,
      :instructions,
      :overnight,
      :overnight_instructions,
      :quoted_price,
      :price_unit,
      :visibility,
      :comment_permission,
      # Issue #50: the uploaded photo; an attachment is permitted like any scalar field.
      # https://guides.rubyonrails.org/active_storage_overview.html#has-one-attached
      :image,
      pet_ids: [],
      care_task_ids: [],
      new_care_task: [ :pet_id, :name, :times_per_day, :duration, :notes, days_of_week: [] ],
      new_care_tasks: [ :pet_id, :name, :times_per_day, :duration, :notes, days_of_week: [] ]
    )
  end
end
