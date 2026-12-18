# frozen_string_literal: true

# View helpers for the Pet Tips AI chatbot: starter prompt suggestions,
# transparent thinking steps, and authoritative veterinary source citations.
module ChatbotHelper
  STARTER_PROMPTS = [
    {
      label: "Food safety",
      icon: "shield",
      prompt: "Can cats eat chocolate?"
    },
    {
      label: "Breed guide",
      icon: "paw",
      prompt: "Tell me about Golden Retrievers"
    },
    {
      label: "Pet science",
      icon: "sparkles",
      prompt: "How do dog years compare to human age?"
    },
    {
      label: "Daily routine",
      icon: "walking",
      prompt: "How much daily exercise does a dog need?"
    }
  ].freeze

  SOURCE_LIBRARY = {
    toxic: [
      { title: "ASPCA Animal Poison Control", domain: "aspca.org", url: "https://www.aspca.org/pet-care/animal-poison-control" },
      { title: "Pet Poison Helpline", domain: "petpoisonhelpline.com", url: "https://www.petpoisonhelpline.com/poisons/" },
      { title: "AVMA Household Hazards", domain: "avma.org", url: "https://www.avma.org/resources/pet-owners/petcare/household-hazards" }
    ],
    cat: [
      { title: "Cornell Feline Health Center", domain: "vet.cornell.edu", url: "https://www.vet.cornell.edu/departments-centers-and-institutes/cornell-feline-health-center" },
      { title: "AAHA Cat Care Guidelines", domain: "aaha.org", url: "https://www.aaha.org/resources/life-stage-feline-2021/" },
      { title: "ASPCA General Cat Care", domain: "aspca.org", url: "https://www.aspca.org/pet-care/cat-care/general-cat-care" }
    ],
    dog: [
      { title: "AKC Expert Advice & Health", domain: "akc.org", url: "https://www.akc.org/expert-advice/health/" },
      { title: "ASPCA General Dog Care", domain: "aspca.org", url: "https://www.aspca.org/pet-care/dog-care/general-dog-care" },
      { title: "AVMA Pet Care Resources", domain: "avma.org", url: "https://www.avma.org/resources-tools/pet-owners/petcare" }
    ],
    behavior: [
      { title: "VCA Pet Behavior Library", domain: "vcahospitals.com", url: "https://vcahospitals.com/know-your-pet" },
      { title: "AVMA Pet Behavior & Care", domain: "avma.org", url: "https://www.avma.org/resources-tools/pet-owners/petcare" },
      { title: "ASPCA Pet Behavior Tips", domain: "aspca.org", url: "https://www.aspca.org/pet-care" }
    ],
    general: [
      { title: "AVMA Pet Owner Resources", domain: "avma.org", url: "https://www.avma.org/resources-tools/pet-owners/petcare" },
      { title: "ASPCA Pet Care Guides", domain: "aspca.org", url: "https://www.aspca.org/pet-care" },
      { title: "AAHA Pet Health Library", domain: "aaha.org", url: "https://www.aaha.org/resources/" }
    ]
  }.freeze

  def chatbot_starter_prompts
    STARTER_PROMPTS
  end

  def chatbot_thinking_steps(question, history: [], attachments: [], account_cards: [], attached_pets: [])
    if Array(account_cards).any? { |c| c[:type] == "offers_panel" }
      return [
        "Checking your Petsward care requests",
        "Loading incoming sitter offers & ratings",
        "Preparing offer summaries & profile links",
        "Drafting your update"
      ]
    elsif Array(account_cards).any?
      return [
        "Checking your Petsward account activity",
        "Loading your latest posts, pets & bookings",
        "Organizing details for quick review",
        "Drafting your update"
      ]
    elsif Array(attachments).any? { |att| !att[:image] }
      return [
        "Reading your uploaded pet document",
        "Reviewing lab values & veterinary notes",
        "Highlighting normal findings & concerns",
        "Drafting a plain-language summary"
      ]
    elsif Array(attachments).any?
      return [
        "Inspecting your uploaded pet photo",
        "Checking visible signs & common causes",
        "Verifying veterinary warning signs",
        "Drafting helpful care guidance"
      ]
    elsif Array(attached_pets).any?
      names = attached_pets.map { |p| p[:name] }.join(" & ")
      return [
        "Reviewing #{names}'s profile & care notes",
        "Checking #{names}'s daily routine & species needs",
        "Cross-checking veterinary guidance",
        "Personalizing a practical care tip"
      ]
    end

    recent_context = Array(history).last(2).map { |turn| "#{turn[:question]} #{turn[:answer]}" }.join(" ")
    q = "#{question} #{recent_context}".downcase
    if q.match?(/chocolate|grape|onion|garlic|toxic|poison|eat|ate|food|plant|lily|xylitol/)
      [
        "Analyzing pet food & toxicity safety",
        "Checking veterinary poison guidelines",
        "Verifying emergency warning signs",
        "Drafting a concise pet care tip"
      ]
    elsif q.match?(/anxious|anxiety|stress|storm|bark|meow|scared|bite|scratch|train/)
      [
        "Understanding pet behavior context",
        "Reviewing calming & comfort techniques",
        "Cross-checking veterinary guidance",
        "Drafting practical steps for owners"
      ]
    else
      [
        "Understanding your pet care question",
        "Checking veterinary care guidelines",
        "Gathering trusted care references",
        "Drafting a clear, practical tip"
      ]
    end
  end

  def chatbot_sources_for(question, answer)
    text = "#{question} #{answer&.text}".downcase
    if text.match?(/\b(chocolate|grape|grapes|raisin|raisins|onion|garlic|toxic|poison|lily|lilies|xylitol|ingested)\b/)
      SOURCE_LIBRARY[:toxic]
    elsif text.match?(/\b(cat|cats|kitten|feline|litter|purr)\b/)
      SOURCE_LIBRARY[:cat]
    elsif text.match?(/\b(dog|dogs|puppy|puppies|canine|walk|leash|bark)\b/)
      SOURCE_LIBRARY[:dog]
    elsif text.match?(/anxious|anxiety|stress|storm|thunder|fear|behavior|train/)
      SOURCE_LIBRARY[:behavior]
    else
      SOURCE_LIBRARY[:general]
    end
  end
end
