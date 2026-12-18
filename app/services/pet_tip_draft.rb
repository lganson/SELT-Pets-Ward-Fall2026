# frozen_string_literal: true

# The chat a pet tip is being shared from: its questions and answers, the pets attached in it,
# and the AI visuals it showed. The chatbot's share button sends this as JSON (chat_context);
# the New pet tip form keeps it in a hidden field so it survives a failed publish.
#
# Pets are limited to ones this account owns or shares that have a photo, so a hand-edited
# context can't pull in anyone else's pet.
class PetTipDraft
  MAX_CONTEXT_BYTES = 200.kilobytes
  MAX_TURNS = 12
  MAX_PETS = 8
  # The most pet photos a tip can carry. Keep in sync with PetTip::MAX_PHOTOS.
  MAX_PHOTOS = 4

  # Topics for the fallback title, checked in order.
  TOPICS = [
    [ /\b(toxic|poison|chocolate|grapes?|raisins?|xylitol|lil(y|ies)|onions?|garlic)\b/, "Food safety tips" ],
    [ /\b(dinners?|suppers?)\b/, "Dinner ideas" ],
    [ /\b(meals?|food|feed(ing)?|eat(s|ing)?|kibble|treats?|diet|recipes?|snacks?|breakfast|lunch)\b/, "Meal ideas" ],
    [ /\b(groom(ing)?|brush(ing)?|bath(s|ing)?|nails?|shed(ding)?|fur)\b/, "Grooming tips" ],
    [ /\b(walks?|walking|exercise|play(ing)?|energy|active|run(ning)?)\b/, "Exercise ideas" ],
    [ /\b(train(ing)?|behaviou?r|bark(ing)?|bit(e|ing)|scratch(ing)?|anxi(ous|ety)|stress|litter)\b/, "Behavior tips" ],
    [ /\b(sleep(ing)?|naps?|rest)\b/, "Sleep tips" ],
    [ /\b(water|hydrat\w*|drink(ing)?)\b/, "Hydration tips" ],
    [ /\b(vets?|sick|vomit\w*|symptoms?|health|lab|medic\w*)\b/, "Health tips" ]
  ].freeze
  SPECIES_WORDS = {
    "cats" => /\b(cats?|kittens?)\b/, "dogs" => /\b(dogs?|pupp(y|ies)|pups?)\b/,
    "rabbits" => /\b(rabbits?|bunn(y|ies))\b/, "birds" => /\b(birds?|parrots?)\b/
  }.freeze

  attr_reader :turns, :visuals

  def initialize(raw_json, account)
    @account = account
    data = parse(raw_json)
    @turns = sanitize_turns(data["turns"])
    @pet_ids = Array(data["pet_ids"]).map(&:to_i).select(&:positive?).uniq.first(MAX_PETS)
    @visuals = PetTipVisuals.sanitize_list(data["visuals"])
  end

  def any?
    pets.any? || visuals.any?
  end

  # Re-serialized from the sanitized data, so the hidden field never echoes raw input back.
  def to_json(*)
    { turns: turns, pet_ids: pets.map(&:id), visuals: visuals }.to_json
  end

  # The chat's attached pets that have a photo, in the order they were attached.
  def pets
    @pets ||= begin
      allowed = accessible_pet_ids & @pet_ids
      by_id = Pet.where(id: allowed).with_attached_photo.index_by(&:id)
      allowed.filter_map { |id| by_id[id] }.select { |pet| pet.photo.attached? && pet.photo.blob&.persisted? }
    end
  end

  def pets_with_ids(ids)
    wanted = Array(ids).map(&:to_i)
    pets.select { |pet| wanted.include?(pet.id) }.first(MAX_PHOTOS)
  end

  def visuals_at(indexes)
    Array(indexes).map(&:to_i).uniq.filter_map { |idx| visuals[idx] if idx >= 0 }.first(PetTipVisuals::MAX_PER_TIP)
  end

  # A title for the whole conversation: Gemini's summary, else a topic-and-species guess.
  def suggested_title
    return if turns.empty?

    PetTipsClient.title_for(turns: turns, pets: pets_in_context) || fallback_title
  end

  def fallback_title
    text = turns.flat_map { |turn| [ turn[:question], turn[:answer] ] }.join(" ").downcase
    topic = TOPICS.find { |pattern, _| text.match?(pattern) }&.last
    species = species_names(text)

    if topic && species.any?
      "#{topic} for #{species.to_sentence}"
    elsif topic
      topic
    else
      turns.first[:question]
    end
  end

  private

  def parse(raw_json)
    return {} if raw_json.blank? || raw_json.to_s.bytesize > MAX_CONTEXT_BYTES

    parsed = JSON.parse(raw_json.to_s)
    parsed.is_a?(Hash) ? parsed : {}
  rescue JSON::ParserError
    {}
  end

  def sanitize_turns(raw)
    return [] unless raw.is_a?(Array)

    raw.filter_map do |turn|
      next unless turn.is_a?(Hash)

      question = turn["question"].to_s.squish.first(PetTipsClient::MAX_HISTORY_QUESTION_LENGTH)
      answer = turn["answer"].to_s.strip.first(PetTipsClient::MAX_HISTORY_ANSWER_LENGTH)
      { question: question, answer: answer } if question.present? && answer.present?
    end.last(MAX_TURNS)
  end

  # Every attached pet (with or without a photo) tells the title which species were discussed.
  def pets_in_context
    allowed = accessible_pet_ids & @pet_ids
    Pet.where(id: allowed).to_a
  end

  def species_names(text)
    from_pets = pets_in_context.map { |pet| pet.species.to_s.downcase.strip.pluralize }.compact_blank
    names = from_pets.presence || SPECIES_WORDS.select { |_, pattern| text.match?(pattern) }.keys
    names.uniq.sort
  end

  def accessible_pet_ids
    @accessible_pet_ids ||= begin
      owned = @account&.pet_owner_profile ? @account.pet_owner_profile.pets.pluck(:id) : []
      shared = @account ? @account.shared_pets.pluck(:id) : []
      owned | shared
    end
  end
end
