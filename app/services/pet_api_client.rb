# frozen_string_literal: true

require "net/http"

# Issue #51: the seam around the Pixabay pet image search API. Searches Pixabay
# by breed, caches live results for 24 hours per Pixabay terms, and falls back
# to saved sample images whenever the API is unavailable or unconfigured.
class PetApiClient
  class HttpError < StandardError; end

  Image = Data.define(:url, :alt, :photographer, :page_url)
  Result = Data.define(:images, :provider, :live, :query) do
    def live?
      live
    end
  end

  PROVIDER = "Pixabay"
  ENDPOINT = "https://pixabay.com/api/"
  CACHE_TTL = 24.hours
  TIMEOUT_SECONDS = 10
  PER_PAGE = 6

  FAILURES = [
    Net::OpenTimeout, Net::ReadTimeout, Net::WriteTimeout,
    SocketError, SystemCallError, IOError, OpenSSL::SSL::SSLError,
    JSON::ParserError, HttpError
  ].freeze

  SAMPLE_IMAGES = [
    Image.new(url: "/sample_pets/sample_cat.svg", alt: "Sample cat illustration", photographer: "Pets-Ward", page_url: nil),
    Image.new(url: "/sample_pets/sample_dog.svg", alt: "Sample dog illustration", photographer: "Pets-Ward", page_url: nil),
    Image.new(url: "/sample_pets/sample_pet.svg", alt: "Sample pet illustration", photographer: "Pets-Ward", page_url: nil)
  ].freeze

  def self.search(query)
    normalized = query.to_s.strip
    key = ENV.fetch("PIXABAY_API_KEY", nil)
    return fallback_result(normalized) if key.blank? || normalized.blank?

    cache_key = "pet_api/v1/#{normalized.downcase}"
    images = Rails.cache.fetch(cache_key, expires_in: CACHE_TTL) do
      fetch_images(normalized, key)
    end
    Result.new(images: images, provider: PROVIDER, live: true, query: normalized)
  rescue *FAILURES => e
    Rails.logger.warn("PetApiClient: #{e.class}: #{e.message}")
    fallback_result(normalized)
  end

  PET_KEYWORDS = [
    "golden retriever", "german shepherd", "french bulldog", "maine coon",
    "siamese", "labrador", "poodle", "bulldog", "beagle", "husky", "persian",
    "pug", "corgi", "chihuahua", "dachshund", "ragdoll", "tabby",
    "kitten", "puppy", "cats", "dogs", "cat", "dog", "rabbit", "bunny",
    "bird", "parrot", "hamster", "guinea pig", "turtle", "ferret", "fish"
  ].freeze

  def self.extract_pet_query(text)
    downcased = text.to_s.downcase
    match = PET_KEYWORDS.find { |keyword| downcased.match?(/\b#{Regexp.escape(keyword)}\b/) }
    return "pet" unless match

    match.delete_suffix("s")
  end

  def self.sample_images
    SAMPLE_IMAGES
  end

  def self.fetch_images(query, key)
    uri = build_uri(query, key)
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true,
                                                   open_timeout: TIMEOUT_SECONDS,
                                                   read_timeout: TIMEOUT_SECONDS) do |http|
      http.get(uri.request_uri)
    end

    raise HttpError, "HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    parse_hits(JSON.parse(response.body))
  end

  def self.build_uri(query, key)
    uri = URI(ENDPOINT)
    uri.query = URI.encode_www_form(
      key: key,
      q: query,
      category: "animals",
      image_type: "photo",
      safesearch: "true",
      per_page: PER_PAGE
    )
    uri
  end

  def self.parse_hits(payload)
    raise HttpError, "Unexpected payload" unless payload.is_a?(Hash)

    hits = payload["hits"]
    raise HttpError, "Missing hits array" unless hits.is_a?(Array)

    hits.filter_map do |hit|
      next unless hit.is_a?(Hash) && hit["webformatURL"].present?

      Image.new(
        url: hit["webformatURL"],
        alt: hit["tags"].presence || "Pet image",
        photographer: hit["user"].presence || "Pixabay contributor",
        page_url: hit["pageURL"]
      )
    end
  end

  def self.fallback_result(query)
    Result.new(images: SAMPLE_IMAGES, provider: PROVIDER, live: false, query: query)
  end

  private_class_method :fetch_images, :build_uri, :parse_hits, :fallback_result
end
