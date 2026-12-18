# frozen_string_literal: true

# The AI visuals a pet tip can carry from the chat it was shared from: generative cards
# (meal plans, checklists, ...), charts, and breed photos. They arrive from the browser, so
# every field is re-checked here the same way PetTipsClient checks Gemini's output, and only
# known shapes survive. Stored on PetTip#visuals as [{ "kind" => ..., "data" => {...} }].
#
# The chat's private account cards (your offers, bookings, posts) are never accepted.
class PetTipVisuals
  KINDS = %w[card chart media].freeze
  # The most visuals a tip can carry. Keep in sync with the pet_tips_visuals_max_count check.
  MAX_PER_TIP = 4
  # The most options offered from one chat.
  MAX_OPTIONS = 8
  CHART_TONES = %w[accent warm danger muted lavender good].freeze
  MAX_IMAGE_URL_LENGTH = 500
  HTTPS_URL = %r{\Ahttps://\S+\z}i

  LABELS = ChatbotVisualRegistry.labels.freeze

  def self.sanitize_list(raw, limit: MAX_OPTIONS)
    return [] unless raw.is_a?(Array)

    raw.filter_map { |visual| sanitize(visual) }.uniq.first(limit)
  end

  def self.sanitize(raw)
    return unless raw.is_a?(Hash)

    data = case raw["kind"]
    when "card" then PetTipsClient.sanitize_ui_block(raw["data"])
    when "chart" then sanitize_chart(raw["data"])
    when "media" then sanitize_media(raw["data"])
    end
    { "kind" => raw["kind"], "data" => data.deep_stringify_keys } if data
  end

  # A short name for a visual, e.g. "Meal plan" or "Chart".
  def self.label(visual)
    case visual["kind"]
    when "card" then LABELS.fetch(visual.dig("data", "type"), "Card")
    when "chart" then "Chart"
    when "media" then "Breed photo"
    end
  end

  def self.sanitize_chart(raw)
    return unless raw.is_a?(Hash)

    base = {
      title: text(raw["title"], 100),
      subtitle: text(raw["subtitle"], 140),
      source: text(raw["source"], 120)
    }.compact
    return if base[:title].blank?

    case raw["type"]
    when "bar" then bar_chart(base, raw["items"])
    when "line" then line_chart(base, raw["x_labels"], raw["series"])
    end
  end

  def self.bar_chart(base, raw_items)
    items = Array(raw_items).first(8).filter_map do |item|
      next unless item.is_a?(Hash)

      label = text(item["label"], 60)
      value = number(item["value"])
      max = number(item["max"])
      next if label.blank? || value.nil? || max.nil? || !max.positive?

      { label: label, value: value, max: max, display: text(item["display"], 40) || value.to_s,
        tone: tone(item["tone"]) }
    end
    base.merge(type: "bar", items: items) if items.any?
  end

  def self.line_chart(base, raw_labels, raw_series)
    labels = Array(raw_labels).first(10).filter_map { |label| text(label, 12) }
    return if labels.size < 2

    series = Array(raw_series).first(3).filter_map do |line|
      next unless line.is_a?(Hash)

      name = text(line["name"], 40)
      points = Array(line["points"]).first(labels.size).filter_map { |point| number(point)&.clamp(0, 100) }
      next if name.blank? || points.size != labels.size

      { name: name, color: tone(line["color"]), points: points }
    end
    base.merge(type: "line", x_labels: labels, series: series) if series.any?
  end

  def self.sanitize_media(raw)
    return unless raw.is_a?(Hash)

    image_url = https_url(raw["image_url"])
    title = text(raw["title"], 100)
    return if image_url.nil? || title.blank?

    {
      title: title,
      caption: text(raw["caption"], 140),
      image_url: image_url,
      source_name: text(raw["source_name"], 60),
      source_url: https_url(raw["source_url"])
    }.compact
  end

  def self.text(value, max)
    value.to_s.squish.presence&.truncate(max)
  end

  def self.number(value)
    num = Float(value, exception: false)
    return if num.nil? || !num.finite?

    num == num.to_i ? num.to_i : num.round(2)
  end

  def self.tone(value)
    CHART_TONES.include?(value.to_s) ? value.to_s : "accent"
  end

  def self.https_url(value)
    url = value.to_s.strip
    url if url.length <= MAX_IMAGE_URL_LENGTH && url.match?(HTTPS_URL)
  end

  private_class_method :sanitize_chart, :bar_chart, :line_chart, :sanitize_media, :text, :number, :tone, :https_url
end
