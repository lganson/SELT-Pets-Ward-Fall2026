# frozen_string_literal: true

require "net/http"
require "uri"

# Enriches Pet Tips chatbot responses with real breed photography (Pixabay via PetApiClient
# or Wikipedia REST summary fallback) and topic-matched veterinary/scientific chart data.
class ChatbotVisuals
  BREED_WIKI_SLUGS = {
    "golden retriever" => [ "Golden Retriever", "Golden_Retriever" ],
    "german shepherd" => [ "German Shepherd", "German_Shepherd" ],
    "french bulldog" => [ "French Bulldog", "French_Bulldog" ],
    "labrador retriever" => [ "Labrador Retriever", "Labrador_Retriever" ],
    "labrador" => [ "Labrador Retriever", "Labrador_Retriever" ],
    "poodle" => [ "Poodle", "Poodle" ],
    "bulldog" => [ "Bulldog", "Bulldog" ],
    "beagle" => [ "Beagle", "Beagle" ],
    "siberian husky" => [ "Siberian Husky", "Siberian_Husky" ],
    "husky" => [ "Siberian Husky", "Siberian_Husky" ],
    "corgi" => [ "Pembroke Welsh Corgi", "Pembroke_Welsh_Corgi" ],
    "pembroke welsh corgi" => [ "Pembroke Welsh Corgi", "Pembroke_Welsh_Corgi" ],
    "pug" => [ "Pug", "Pug" ],
    "chihuahua" => [ "Chihuahua", "Chihuahua_(dog_breed)" ],
    "dachshund" => [ "Dachshund", "Dachshund" ],
    "border collie" => [ "Border Collie", "Border_Collie" ],
    "rottweiler" => [ "Rottweiler", "Rottweiler" ],
    "australian shepherd" => [ "Australian Shepherd", "Australian_Shepherd" ],
    "shiba inu" => [ "Shiba Inu", "Shiba_Inu" ],
    "samoyed" => [ "Samoyed", "Samoyed_dog" ],
    "doberman" => [ "Dobermann", "Dobermann" ],
    "pomeranian" => [ "Pomeranian", "Pomeranian_dog" ],
    "great dane" => [ "Great Dane", "Great_Dane" ],
    "yorkshire terrier" => [ "Yorkshire Terrier", "Yorkshire_Terrier" ],
    "bernese mountain dog" => [ "Bernese Mountain Dog", "Bernese_Mountain_Dog" ],
    "dalmatian" => [ "Dalmatian", "Dalmatian_dog" ],
    "greyhound" => [ "Greyhound", "Greyhound" ],
    "shih tzu" => [ "Shih Tzu", "Shih_Tzu" ],
    "maltese" => [ "Maltese", "Maltese_dog" ],
    "boston terrier" => [ "Boston Terrier", "Boston_Terrier" ],
    "boxer" => [ "Boxer", "Boxer_(dog_breed)" ],
    "cocker spaniel" => [ "Cocker Spaniel", "Cocker_Spaniel" ],
    "cavalier king charles" => [ "Cavalier King Charles Spaniel", "Cavalier_King_Charles_Spaniel" ],
    "pit bull" => [ "American Pit Bull Terrier", "American_Pit_Bull_Terrier" ],
    "pitbull" => [ "American Pit Bull Terrier", "American_Pit_Bull_Terrier" ],
    "basset hound" => [ "Basset Hound", "Basset_Hound" ],
    "maine coon" => [ "Maine Coon", "Maine_Coon" ],
    "siamese" => [ "Siamese Cat", "Siamese_cat" ],
    "persian" => [ "Persian Cat", "Persian_cat" ],
    "ragdoll" => [ "Ragdoll", "Ragdoll" ],
    "bengal" => [ "Bengal Cat", "Bengal_cat" ],
    "sphynx" => [ "Sphynx Cat", "Sphynx_cat" ],
    "british shorthair" => [ "British Shorthair", "British_Shorthair" ],
    "scottish fold" => [ "Scottish Fold", "Scottish_Fold" ],
    "abyssinian" => [ "Abyssinian Cat", "Abyssinian_cat" ],
    "russian blue" => [ "Russian Blue", "Russian_Blue" ],
    "tabby" => [ "Tabby Cat", "Tabby_cat" ]
  }.freeze

  WIKI_TIMEOUT_SECONDS = 3

  def self.for(question, answer_text = nil)
    {
      media: build_breed_media(question),
      chart: build_scientific_chart(question, answer_text)
    }.compact
  end

  def self.detect_breed(question)
    q = question.to_s.downcase
    BREED_WIKI_SLUGS.keys.sort_by { |k| -k.length }.find do |keyword|
      q.match?(/\b#{Regexp.escape(keyword)}s?\b/)
    end
  end

  def self.build_breed_media(question)
    keyword = detect_breed(question)
    return unless keyword

    display_name, wiki_slug = BREED_WIKI_SLUGS[keyword]

    # Prefer the team's Pixabay integration when configured
    if ENV.fetch("PIXABAY_API_KEY", nil).present?
      result = PetApiClient.search(display_name)
      first_img = result.images.first
      if result.live? && first_img&.url.present?
        return {
          title: display_name,
          caption: first_img.alt,
          image_url: first_img.url,
          source_name: "Pixabay · #{first_img.photographer}",
          source_url: first_img.page_url || "https://pixabay.com"
        }
      end
    end

    # Never make unstubbed external calls in automated test suites
    return if Rails.env.test?

    fetch_wikipedia_breed_card(display_name, wiki_slug)
  end

  def self.fetch_wikipedia_breed_card(display_name, wiki_slug)
    # Liam's review on !71: skip_nil avoids caching transient Wikipedia timeouts/errors for 24h.
    Rails.cache.fetch("chatbot_visuals/wiki/v1/#{wiki_slug}", expires_in: 24.hours, skip_nil: true) do
      uri = URI("https://en.wikipedia.org/api/rest_v1/page/summary/#{wiki_slug}")
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true,
                                                     open_timeout: WIKI_TIMEOUT_SECONDS,
                                                     read_timeout: WIKI_TIMEOUT_SECONDS) do |http|
        request = Net::HTTP::Get.new(uri)
        request["User-Agent"] = "PetswardApp/1.0 (Educational pet care platform)"
        request["Accept"] = "application/json"
        http.request(request)
      end
      return unless response.is_a?(Net::HTTPSuccess)

      payload = JSON.parse(response.body)
      image_url = payload.dig("originalimage", "source").presence || payload.dig("thumbnail", "source").presence
      return unless image_url.present?

      {
        title: payload["title"].presence || display_name,
        caption: payload["description"].presence || "Breed overview",
        image_url: image_url,
        source_name: "Wikipedia",
        source_url: payload.dig("content_urls", "desktop", "page") || "https://en.wikipedia.org/wiki/#{wiki_slug}"
      }
    end
  rescue StandardError => e
    Rails.logger.warn("ChatbotVisuals wiki lookup failed: #{e.class}: #{e.message}")
    nil
  end

  def self.build_scientific_chart(question, answer_text = nil)
    q = question.to_s.downcase
    # A plan is about one pet's day (PetTipsClient's daily_plan card), not a generic reference chart.
    return if PetTipsClient.plan_request?(q)
    combined = "#{q} #{answer_text.to_s.downcase}"

    if q.match?(/chocolate|theobromine|caffeine|cocoa|toxic|poison/)
      chocolate_toxicity_chart
    elsif q.match?(/\b(age|aging|human years|lifespan|longevity|how old|senior)\b/)
      pet_aging_curve_chart
    elsif q.match?(/heart rate|pulse|temperature|fever|breath|respiratory|vital|biology|physiology|science|scientific|chart|graph|data|stat/)
      vital_signs_chart
    elsif q.match?(/\b(sleep|nap|hours|rest|night|tired)\b/)
      sleep_hours_chart
    elsif q.match?(/water|hydrat|drink|thirst|dehydrat|fluid/)
      hydration_chart
    elsif q.match?(/walk|exercise|energy|puppy|active|routine|minutes|how often|run/)
      exercise_chart
    elsif q.match?(/\b(protein|nutrition|diet|calories?|macros|aafco)\b/)
      nutrition_chart
    end
  end

  def self.chocolate_toxicity_chart
    {
      type: "bar",
      title: "Theobromine Levels by Chocolate Type",
      subtitle: "Toxic stimulant concentration (mg per ounce)",
      source: "Merck Veterinary Manual & ASPCA",
      items: [
        { label: "White chocolate", value: 1, max: 750, display: "~0.25 mg", tone: "muted" },
        { label: "Milk chocolate", value: 58, max: 750, display: "58 mg", tone: "warm" },
        { label: "Dark chocolate", value: 160, max: 750, display: "130–160 mg", tone: "warm" },
        { label: "Baking chocolate", value: 393, max: 750, display: "393 mg", tone: "danger" },
        { label: "Dry cocoa powder", value: 737, max: 750, display: "737 mg", tone: "danger" }
      ]
    }
  end

  def self.pet_aging_curve_chart
    {
      type: "line",
      title: "Dog & Cat Equivalent Human Age",
      subtitle: "Epigenetic & AVMA comparative aging curve",
      source: "AVMA & UC San Diego Comparative Aging Study",
      x_labels: %w[1yr 3yr 5yr 7yr 10yr 14yr],
      series: [
        { name: "Small Dog / Cat", color: "accent", points: [ 15, 28, 36, 44, 56, 72 ] },
        { name: "Large Dog", color: "warm", points: [ 15, 28, 40, 50, 66, 88 ] }
      ]
    }
  end

  def self.vital_signs_chart
    {
      type: "bar",
      title: "Normal Resting Vital Signs",
      subtitle: "Healthy adult canine vs. feline baseline ranges",
      source: "AAHA & Cornell Veterinary Guidelines",
      items: [
        { label: "Dog heart rate", value: 100, max: 230, display: "60–140 bpm", tone: "accent" },
        { label: "Cat heart rate", value: 180, max: 230, display: "140–220 bpm", tone: "lavender" },
        { label: "Dog breathing", value: 22, max: 45, display: "15–30 /min", tone: "accent" },
        { label: "Cat breathing", value: 25, max: 45, display: "20–30 /min", tone: "lavender" },
        { label: "Body temp (both)", value: 101.8, max: 106, display: "101–102.5 °F", tone: "warm" }
      ]
    }
  end

  def self.sleep_hours_chart
    {
      type: "bar",
      title: "Average Daily Sleep by Life Stage",
      subtitle: "Typical rest hours per 24-hour cycle",
      source: "AKC & Cornell Feline Health Center",
      items: [
        { label: "Adult dogs", value: 13, max: 24, display: "12–14 hrs", tone: "accent" },
        { label: "Adult cats", value: 15, max: 24, display: "12–16 hrs", tone: "lavender" },
        { label: "Senior pets", value: 17, max: 24, display: "16–18 hrs", tone: "warm" },
        { label: "Puppies & kittens", value: 19, max: 24, display: "18–20 hrs", tone: "warm" }
      ]
    }
  end

  def self.hydration_chart
    {
      type: "bar",
      title: "Daily Water Intake by Body Weight",
      subtitle: "Baseline guideline (~1 oz per lb of body weight)",
      source: "VCA Animal Hospitals",
      items: [
        { label: "10 lb pet", value: 10, max: 100, display: "10 oz (1.2 cups)", tone: "accent" },
        { label: "25 lb pet", value: 25, max: 100, display: "25 oz (3.1 cups)", tone: "accent" },
        { label: "50 lb pet", value: 50, max: 100, display: "50 oz (6.2 cups)", tone: "lavender" },
        { label: "75 lb pet", value: 75, max: 100, display: "75 oz (9.4 cups)", tone: "lavender" },
        { label: "100 lb pet", value: 100, max: 100, display: "100 oz (12.5 cups)", tone: "warm" }
      ]
    }
  end

  def self.exercise_chart
    {
      type: "bar",
      title: "Recommended Daily Activity",
      subtitle: "Structured walks, play & enrichment (minutes/day)",
      source: "AKC & AAHA Canine Life Stage Guidelines",
      items: [
        { label: "Indoor cats", value: 25, max: 120, display: "20–30 min", tone: "lavender" },
        { label: "Toy & small dogs", value: 35, max: 120, display: "30–40 min", tone: "accent" },
        { label: "Medium adult dogs", value: 60, max: 120, display: "45–60 min", tone: "accent" },
        { label: "Working / herding breeds", value: 105, max: 120, display: "90–120 min", tone: "warm" },
        { label: "Senior dogs", value: 30, max: 120, display: "20–30 min gentle", tone: "muted" }
      ]
    }
  end

  def self.nutrition_chart
    {
      type: "bar",
      title: "AAFCO Adult Minimum Nutrient Baselines",
      subtitle: "Required minimum % on a dry-matter basis",
      source: "AAFCO Nutrient Profiles",
      items: [
        { label: "Dog crude protein", value: 18, max: 40, display: "18% min", tone: "accent" },
        { label: "Cat crude protein", value: 26, max: 40, display: "26% min", tone: "lavender" },
        { label: "Dog crude fat", value: 5.5, max: 40, display: "5.5% min", tone: "accent" },
        { label: "Cat crude fat", value: 9, max: 40, display: "9% min", tone: "lavender" }
      ]
    }
  end

  private_class_method :detect_breed, :build_breed_media, :fetch_wikipedia_breed_card,
                       :build_scientific_chart, :chocolate_toxicity_chart, :pet_aging_curve_chart,
                       :vital_signs_chart, :sleep_hours_chart, :hydration_chart, :exercise_chart,
                       :nutrition_chart
end
