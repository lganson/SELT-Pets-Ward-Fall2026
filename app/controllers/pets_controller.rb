# frozen_string_literal: true

# PetsController lets a logged-in pet owner list, add, view and edit their pets
# (issues #6 and #20, Req 2a-b). Owners manage their own pets; since issue #49 an
# accepted co-manager can also view and edit a shared pet. PetPolicy decides who may do what.
class PetsController < ApplicationController
  include InlineCareTaskBuilder

  before_action :require_login
  # Runs before the owner-profile check so anyone opening a pet they can't manage,
  # including caretaker-only accounts, gets the same "only your own pets" message.
  before_action :set_pet, only: [ :show, :edit, :update, :destroy ]
  before_action :require_edit_access, only: [ :edit, :update ]
  before_action :require_owner, only: [ :destroy ]
  before_action :require_owner_profile, only: [ :index, :new, :create ]

  # GET /pets
  # My Pets: the current owner's pets, then pets shared with them (issue #49), alphabetical.
  # Pending shares are listed separately so the collaborator can accept them.
  # includes avoids one query per card: https://guides.rubyonrails.org/v7.2/active_record_querying.html#includes
  def index
    @pets = owner_profile.pets.with_attached_photo.order(:name)
    @shared_pets = current_account.shared_pets.with_attached_photo.order(:name)
    @pending_shares = current_account.pet_collaborations.pending.includes(pet: { pet_owner_profile: :account })
  end

  # GET /pets/:id
  def show
    @care_tasks = @pet.care_tasks.includes(:pet).order(:created_at, :id)
  end

  # GET /pets/new
  def new
    @pet = owner_profile.pets.build
  end

  # GET /pets/:id/edit
  def edit
  end

  # POST /pets
  # The pet is always built from the current owner's profile, never from a submitted id.
  def create
    permitted = pet_params
    @pet = owner_profile.pets.build(permitted.except(:new_care_task, :new_care_tasks))
    inline_records = build_inline_care_tasks(permitted)

    if save_pet_with_care_tasks(inline_records, permitted)
      redirect_to pets_path, notice: "#{@pet.name} was added to My Pets"
    else
      @submitted_inline_tasks = inline_records.select { |entry| entry[:source] == :list }.map { |entry| entry[:task] }
      @submitted_new_care_task = build_submitted_care_task_form(permitted[:new_care_task])
      render :new, status: :unprocessable_content
    end
  end

  # PATCH /pets/:id
  def update
    # Care tasks stay owner-only (issue #49), so a co-manager's update can't change them.
    attrs = pet_params.except(:new_care_task, :new_care_tasks)
    attrs = attrs.except(:care_tasks_attributes) unless policy(@pet).share?
    if @pet.update(attrs)
      redirect_to pet_path(@pet), notice: "#{@pet.name} was updated"
    else
      render :edit, status: :unprocessable_content
    end
  end

  # DELETE /pets/:id
  # 303 See Other so Turbo follows the redirect with a GET.
  def destroy
    @pet.destroy
    redirect_to pets_path, notice: "#{@pet.name} was removed", status: :see_other
  end

  private

  def owner_profile
    current_account.pet_owner_profile
  end

  # Caretaker-only accounts have no owner profile, so they can't manage pets.
  def require_owner_profile
    return if owner_profile.present?

    redirect_to account_path, alert: "You need a pet owner profile to manage pets"
  end

  # Loads the pet only if the current account owns or co-manages it. Missing pets and
  # other people's pets get the same response, so ids can't be probed.
  # policy(...) comes from Pundit::Authorization: https://github.com/varvet/pundit#policies
  def set_pet
    @pet = Pet.find_by(id: params[:id])
    return if policy(@pet).show?

    redirect_to (owner_profile ? pets_path : account_path), alert: "You can only manage your own pets"
  end

  def require_edit_access
    return if policy(@pet).update?

    redirect_to pet_path(@pet), alert: "You can only manage your own pets"
  end

  # Co-managers can edit a shared pet but only the owner can remove it (issue #49).
  def require_owner
    return if policy(@pet).destroy?

    redirect_to pet_path(@pet), alert: "Only the owner can remove this pet", status: :see_other
  end

  def build_inline_care_tasks(permitted)
    collect_inline_task_entries(permitted).map do |entry|
      { source: entry[:source], task: build_care_task_from_attrs(entry[:attrs], @pet) }
    end
  end

  def save_pet_with_care_tasks(inline_records, permitted)
    @pet.valid?
    seen_names = Set.new

    inline_records.each do |entry|
      task = entry[:task]
      task.valid?

      if task.name.present?
        key = task.name.downcase
        if seen_names.include?(key)
          task.errors.add(:name, "has already been added for this pet")
        else
          seen_names << key
        end
      end

      task.errors.full_messages.each do |msg|
        @pet.errors.add(:base, "#{task_error_label(task)}: #{msg}")
      end
    end

    return false if @pet.errors.any?

    ActiveRecord::Base.transaction do
      @pet.save!
      inline_records.each do |entry|
        entry[:task].pet = @pet
        entry[:task].save!
      end
    end
    true
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique => e
    existing_errors = @pet.errors.full_messages
    @pet = owner_profile.pets.build(permitted.except(:new_care_task, :new_care_tasks))
    existing_errors.each { |msg| @pet.errors.add(:base, msg) }
    @pet.errors.add(:base, friendly_task_persistence_error(e)) if @pet.errors.empty?
    false
  end

  # pet_owner_profile_id is deliberately not permitted.
  def pet_params
    params.require(:pet).permit(
      :name, :species, :breed, :age, :care_notes, :photo, :remove_photo,
      care_tasks_attributes: [ :id, :name, :times_per_day, :duration, :notes, :_destroy, days_of_week: [] ],
      new_care_task: [ :name, :times_per_day, :duration, :notes, days_of_week: [] ],
      new_care_tasks: [ :name, :times_per_day, :duration, :notes, days_of_week: [] ]
    )
  end
end
