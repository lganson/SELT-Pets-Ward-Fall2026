# frozen_string_literal: true

# Issue #44: the Pet Tips page. GET /chatbot shows the question form and POST /chatbot asks
# PetTipsClient. Supports both HTML form submission and JSON fetch for continuous multi-turn chat.
class ChatbotsController < ApplicationController
  MAX_QUESTION_LENGTH = 500
  # The Pet Tips page shows the newest shared tips only (Liam's review on !61). Paging would replace this at scale.
  SHARED_TIPS_LIMIT = 50
  # Each app process counts its own requests. At scale this would move to a shared cache
  # (e.g. Redis) so every process sees the same count.
  RATE_LIMIT_STORE = ActiveSupport::Cache::MemoryStore.new

  before_action :require_login
  before_action :load_pet_tips
  before_action :load_chatbot_pets
  # Rails 7.2 rate limiting keeps one user from using up the free-tier Gemini quota:
  # https://api.rubyonrails.org/v7.2/classes/ActionController/RateLimiting/ClassMethods.html
  rate_limit to: 10, within: 1.minute, only: :create, store: RATE_LIMIT_STORE,
             by: -> { current_account.id }, with: -> { too_many_questions }

  # GET /chatbot
  def show
    @active_tab = params[:tab] == "feed" ? "feed" : "chat"
  end

  # POST /chatbot
  def create
    @question = params[:question].to_s.strip
    attachments, attachment_error = extract_attachments
    @error = attachment_error || question_error(attachments_present: attachments.any?)
    if @error
      return respond_to do |format|
        format.json { render json: { error: @error }, status: :unprocessable_entity }
        format.html { render :show, status: :unprocessable_entity }
      end
    end

    prompt_for_ai = @question.presence || default_prompt_for(attachments)
    history = sanitized_history
    account_ctx = ChatbotAccountContext.new(
      current_account,
      question: prompt_for_ai,
      selected_pet_ids: parsed_pet_ids,
      url_helpers: Rails.application.routes.url_helpers
    )
    @answer = ask_client(
      prompt_for_ai,
      history: history,
      attachments: attachments,
      account_context: (account_ctx.system_context if account_ctx.context_relevant?)
    )
    @visuals = ChatbotVisuals.for(prompt_for_ai, @answer.text)
    rich_cards = account_ctx.rich_cards
    ui_blocks = enrich_ui_blocks(@answer.ui_blocks, account_ctx.accessible_pets_payload)
    # Generic reference charts (all species, all sizes) don't belong next to an answer about a tagged pet.
    @visuals = @visuals.except(:chart) if rich_cards.any? || ui_blocks.any? || account_ctx.attached_pets.any?
    @visuals = @visuals.merge(account_cards: rich_cards) if rich_cards.any?
    @visuals = @visuals.merge(ui_blocks: ui_blocks) if ui_blocks.any?
    attachment_summaries = attachments.map { |att| summarize_attachment(att) }
    attached_pets = account_ctx.attached_pets
    respond_to do |format|
      format.json do
        render json: {
          question: @question.presence || attachment_display_label(attachments),
          answer: @answer.text,
          live: @answer.live?,
          steps: helpers.chatbot_thinking_steps(
            prompt_for_ai,
            history: history,
            attachments: attachment_summaries,
            account_cards: rich_cards,
            attached_pets: attached_pets
          ),
          sources: helpers.chatbot_sources_for(prompt_for_ai, @answer),
          visuals: @visuals,
          attachments: attachment_summaries,
          attached_pets: attached_pets
        }
      end
      format.html { render :show }
    end
  end

  private

  def load_chatbot_pets
    @chatbot_pets = ChatbotAccountContext.pet_picker_items(
      current_account,
      url_helpers: Rails.application.routes.url_helpers
    )
  end

  def parsed_pet_ids
    raw = params[:pet_ids]
    raw = JSON.parse(raw) if raw.is_a?(String) && raw.present?
    Array(raw).map(&:to_i).select(&:positive?).uniq
  rescue JSON::ParserError
    []
  end

  # Attaches real pet photos/initials onto AI-generated meal_plan cards when pet_name matches.
  def enrich_ui_blocks(blocks, pets_payload)
    return [] if blocks.blank?

    pets_by_name = pets_payload.index_by { |pet| pet[:name].to_s.downcase }
    blocks.map do |block|
      next block unless block[:type] == "meal_plan" && block[:meals].is_a?(Array)

      enriched_meals = block[:meals].map do |meal|
        matched = pets_by_name[meal[:pet_name].to_s.downcase]
        next meal unless matched

        meal.merge(pet_photo_url: matched[:photo_url], pet_initials: matched[:initials])
      end
      block.merge(meals: enriched_meals)
    end
  end

  def ask_client(prompt, history:, attachments:, account_context: nil)
    if account_context.present?
      PetTipsClient.ask(prompt, history: history, attachments: attachments, account_context: account_context)
    elsif attachments.any?
      PetTipsClient.ask(prompt, history: history, attachments: attachments)
    elsif history.any?
      PetTipsClient.ask(prompt, history: history)
    else
      PetTipsClient.ask(prompt)
    end
  end

  # Validates uploaded photos and documents (PDF, TXT, CSV, MD) before encoding for Gemini.
  def extract_attachments
    raw = Array(params[:attachments]).compact_blank
    return [ [], nil ] if raw.empty?

    if raw.length > PetTipsClient::MAX_ATTACHMENTS
      return [ [], "You can attach up to #{PetTipsClient::MAX_ATTACHMENTS} files at a time" ]
    end

    extracted = []
    raw.each do |file|
      return [ [], "Invalid file upload" ] unless file.respond_to?(:read) && file.respond_to?(:content_type)

      content_type = normalized_content_type(file)
      unless PetTipsClient::ALLOWED_ATTACHMENT_TYPES.include?(content_type)
        return [ [], "Unsupported file type. Upload an image (JPG, PNG, WebP, GIF) or file (PDF, TXT, CSV, MD, RTF)." ]
      end

      data = file.read
      file.rewind if file.respond_to?(:rewind)
      if data.bytesize > PetTipsClient::MAX_ATTACHMENT_BYTES
        return [ [], "File is too large. Each file must be 5 MB or smaller." ]
      end

      extracted << {
        filename: File.basename(file.original_filename.to_s).presence || "attachment",
        content_type: content_type,
        byte_size: data.bytesize,
        data: data
      }
    end
    [ extracted, nil ]
  end

  def normalized_content_type(file)
    mime = file.content_type.to_s.split(";").first.to_s.strip.downcase
    return "image/jpeg" if mime == "image/jpg"
    return mime if PetTipsClient::ALLOWED_ATTACHMENT_TYPES.include?(mime)

    ext = File.extname(file.original_filename.to_s).downcase
    case ext
    when ".pdf" then "application/pdf"
    when ".txt" then "text/plain"
    when ".csv" then "text/csv"
    when ".md" then "text/markdown"
    when ".rtf" then "text/rtf"
    else mime
    end
  end

  def summarize_attachment(att)
    {
      filename: att[:filename],
      content_type: att[:content_type],
      byte_size: att[:byte_size],
      image: att[:content_type].start_with?("image/")
    }
  end

  def default_prompt_for(attachments)
    has_doc = attachments.any? { |a| !a[:content_type].start_with?("image/") }
    has_img = attachments.any? { |a| a[:content_type].start_with?("image/") }
    if has_doc && has_img
      "Review these pet photos and veterinary documents, summarize the key findings, and highlight what looks normal versus what needs veterinary attention."
    elsif has_doc
      "Summarize this veterinary document, highlight normal and abnormal results, and note any follow-up questions for the vet."
    else
      "Describe what you notice in this pet photo, possible causes to discuss with a vet, and any warning signs to watch for."
    end
  end

  def attachment_display_label(attachments)
    return attachments.first[:filename] if attachments.length == 1

    "Uploaded #{attachments.length} files"
  end

  # Keeps only valid prior { question, answer } turns capped to PetTipsClient limits.
  def sanitized_history
    raw = params[:history]
    raw = JSON.parse(raw) if raw.is_a?(String) && raw.present?
    return [] unless raw.is_a?(Array)

    raw.filter_map do |entry|
      next unless entry.is_a?(ActionController::Parameters) || entry.is_a?(Hash)

      q = (entry[:question] || entry["question"]).to_s.strip
      a = (entry[:answer] || entry["answer"]).to_s.strip
      next if q.blank? || a.blank?

      {
        question: q.first(MAX_QUESTION_LENGTH),
        answer: a.first(PetTipsClient::MAX_HISTORY_ANSWER_LENGTH)
      }
    end.last(PetTipsClient::MAX_HISTORY_TURNS)
  rescue JSON::ParserError
    []
  end

  # Issue #45: everyone's shared tips, shown in the Pet Tips Feed tab.
  def load_pet_tips
    @pet_tips = PetTip.includes(account: { avatar_attachment: :blob })
                      .with_attached_photos
                      .newest_first
                      .limit(SHARED_TIPS_LIMIT)
  end

  # Mirrors the form's maxlength (AGENTS.md rule 9).
  def question_error(attachments_present: false)
    return "Ask a question to get a tip" if @question.blank? && !attachments_present

    "Your question is too long (maximum is #{MAX_QUESTION_LENGTH} characters)" if @question.length > MAX_QUESTION_LENGTH
  end

  def too_many_questions
    @question = params[:question].to_s.strip
    @error = "You're asking too fast. Try again in a minute"
    respond_to do |format|
      format.json { render json: { error: @error }, status: :too_many_requests }
      format.html { render :show, status: :too_many_requests }
    end
  end
end
