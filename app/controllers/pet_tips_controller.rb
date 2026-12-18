# frozen_string_literal: true

# Issue #45: share a pet tip, usually started from a chatbot answer on the Pet Tips page (#44).
# Tips are listed on that page (ChatbotsController#show), so there's no separate index.
class PetTipsController < ApplicationController
  before_action :require_login

  # GET /pet_tips/new. The chatbot's "Make this a pet tip post" button sends the question
  # and answer, cut to fit, so the user can edit them before publishing.
  def new
    @draft = PetTipDraft.new(params[:chat_context], current_account)
    @pet_tip = PetTip.new(title: prefill[:title].to_s.truncate(PetTip::MAX_TITLE_LENGTH),
                          body: prefill[:body].to_s.truncate(PetTip::MAX_BODY_LENGTH),
                          image_url: prefill[:image_url])
    load_selections
    load_pet_images
  end

  # POST /pet_tips/draft. The chatbot's share button in the browser sends the whole chat
  # (chat_context): its turns, attached pets and AI visuals. With summarize=1 the title becomes
  # a summary of the chat; without it (e.g. "Find images" on this form) the user's edits stay.
  def draft
    @draft = PetTipDraft.new(params[:chat_context], current_account)
    title = (@draft.suggested_title if params[:summarize] == "1") || prefill[:title]
    @pet_tip = PetTip.new(title: title.to_s.truncate(PetTip::MAX_TITLE_LENGTH),
                          body: prefill[:body].to_s.truncate(PetTip::MAX_BODY_LENGTH),
                          image_url: prefill[:image_url])
    load_selections
    load_pet_images
    render :new
  end

  # POST /pet_tips
  def create
    @draft = PetTipDraft.new(params[:chat_context], current_account)
    load_selections
    @pet_tip = current_account.pet_tips.build(pet_tip_params)
    @pet_tip.visuals = @draft.visuals_at(@selected_visual_indexes)
    @draft.pets_with_ids(@selected_pet_ids).each { |pet| @pet_tip.photos.attach(pet.photo.blob) }
    if @pet_tip.save
      redirect_to pet_tip_path(@pet_tip), notice: "Pet tip published"
    else
      load_pet_images
      render :new, status: :unprocessable_entity
    end
  end

  # GET /pet_tips/:id
  def show
    @pet_tip = PetTip.includes(:account).with_attached_photos.find_by(id: params[:id])
    redirect_to chatbot_path, alert: "Pet tip not found" unless @pet_tip
  end

  # DELETE /pet_tips/:id
  def destroy
    @pet_tip = PetTip.find_by(id: params[:id])
    return redirect_to chatbot_path, alert: "Pet tip not found" unless @pet_tip

    unless @pet_tip.account_id == current_account.id
      return redirect_to pet_tip_path(@pet_tip), alert: "You can only delete your own pet tips"
    end

    @pet_tip.destroy!
    destination = params[:from] == "feed" ? chatbot_path(tab: "feed") : chatbot_path
    redirect_to destination, notice: "Pet tip deleted"
  end

  private

  # Permitting the nested keys drops a pet_tip that isn't a hash (e.g. ?pet_tip=foo). Liam's review on !61.
  def prefill
    @prefill ||= params.permit(pet_tip: [ :title, :body, :image_url ]).fetch(:pet_tip, {})
  end

  # Which chat photos and visuals are ticked. Fresh from the chat, every pet photo starts ticked.
  def load_selections
    @selected_pet_ids = Array(params[:pet_photo_ids]).map(&:to_i)
    @selected_pet_ids = @draft.pets.first(PetTipDraft::MAX_PHOTOS).map(&:id) if params[:summarize] == "1"
    @selected_visual_indexes = Array(params[:visual_indexes]).map(&:to_i)
  end

  def load_pet_images
    @image_query = params[:image_query].to_s.strip.presence ||
                   PetApiClient.extract_pet_query("#{@pet_tip.title} #{@pet_tip.body}")
    @image_result = PetApiClient.search(@image_query)
  end

  def pet_tip_params
    params.require(:pet_tip).permit(:title, :body, :image_url)
  end
end
