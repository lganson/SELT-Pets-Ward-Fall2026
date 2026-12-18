# frozen_string_literal: true

require "rails_helper"

# Adaptive Visual Intelligence evaluation suite (105 representative pet-care questions across 14 categories).
# Verifies semantic routing invariants, over-visualization & under-visualization guards, emergency safety,
# and strict schema validation across every registered visual component.
RSpec.describe "Pet Tips Adaptive Visual Intelligence evaluation suite" do
  EVALUATION_CASES = [
    # 1. Simple factual questions (plain text preferred; must NOT trigger plan repair)
    { category: :simple_factual, q: "Can dogs eat blueberries?", expected: :plain_text },
    { category: :simple_factual, q: "Can cats eat plain cooked chicken?", expected: :plain_text },
    { category: :simple_factual, q: "Are carrots safe for puppies?", expected: :plain_text },
    { category: :simple_factual, q: "Can dogs drink cow's milk?", expected: :plain_text },
    { category: :simple_factual, q: "Is catnip safe for kittens?", expected: :plain_text },
    { category: :simple_factual, q: "Can dogs eat peanut butter without xylitol?", expected: :plain_text },
    { category: :simple_factual, q: "Are bananas okay for dogs?", expected: :plain_text },
    { category: :simple_factual, q: "Do indoor cats need flea prevention?", expected: :plain_text },

    # 2. General pet education (diagrams, timelines, steps, or concise text)
    { category: :general_education, q: "Why do dogs tilt their heads when you talk?", expected: :plain_text },
    { category: :general_education, q: "What does a dog's digestive system look like?", expected: :diagram },
    { category: :general_education, q: "How old is my dog in human years?", expected: :data_chart },
    { category: :general_education, q: "How old is my cat in human years?", expected: :data_chart },
    { category: :general_education, q: "Why do cats purr when they are stressed?", expected: :plain_text },
    { category: :general_education, q: "Explain canine paw pad anatomy", expected: :diagram },
    { category: :general_education, q: "What are the life stages of a cat?", expected: :timeline },
    { category: :general_education, q: "How much sleep do adult dogs need?", expected: :metrics },

    # 3. Personalized pet questions (tailored to attached pet profile, no fabricated metrics)
    { category: :personalized, q: "What should I feed @Milo for dinner tonight?", expected: :meal_plan },
    { category: :personalized, q: "Build a daily routine for @Milo", expected: :daily_plan },
    { category: :personalized, q: "Create a gentle weight-loss plan for @Luna", expected: :daily_plan },
    { category: :personalized, q: "How much exercise does @Milo need each day?", expected: :metrics },
    { category: :personalized, q: "Draft a daily feeding schedule for @Luna", expected: :daily_plan },
    { category: :personalized, q: "Is @Milo at a healthy body condition?", expected: :body_condition },
    { category: :personalized, q: "How many cups of kibble should @Milo get per day?", expected: :feeding_calculator },
    { category: :personalized, q: "Make a bedtime wind-down routine for @Luna", expected: :daily_plan },

    # 4. Health and wellness
    { category: :health_wellness, q: "Is my 60 lb Golden Retriever overweight?", expected: :body_condition },
    { category: :health_wellness, q: "How do I check my cat's body condition score at home?", expected: :body_condition },
    { category: :health_wellness, q: "What vaccines does a 10-week-old puppy need?", expected: :timeline },
    { category: :health_wellness, q: "What is the typical kitten vaccination schedule?", expected: :timeline },
    { category: :health_wellness, q: "How should I manage recovery after spay surgery?", expected: :timeline },
    { category: :health_wellness, q: "Summarize this vet bloodwork PDF and flag high values", expected: :checklist },
    { category: :health_wellness, q: "How can I tell if my dog is dehydrated?", expected: :checklist },
    { category: :health_wellness, q: "What are normal vital signs for an adult dog?", expected: :metrics },

    # 5. Nutrition
    { category: :nutrition, q: "How much should I feed my 45 lb neutered adult dog?", expected: :feeding_calculator },
    { category: :nutrition, q: "Calculate daily calories for a 12 lb indoor cat", expected: :feeding_calculator },
    { category: :nutrition, q: "How do I transition my dog to a new kibble over 7 days?", expected: :timeline },
    { category: :nutrition, q: "What human foods are safe versus toxic for dogs?", expected: :comparison },
    { category: :nutrition, q: "Compare wet food versus dry kibble for cats", expected: :comparison },
    { category: :nutrition, q: "Give me three chicken-free dinner bowl ideas for dogs", expected: :meal_plan },
    { category: :nutrition, q: "How many calories should a growing 20 lb puppy eat?", expected: :feeding_calculator },
    { category: :nutrition, q: "What safe vegetables can I mix into dog food?", expected: :checklist },

    # 6. Training
    { category: :training, q: "How do I teach my dog to sit?", expected: :steps },
    { category: :training, q: "Step by step guide to crate training a puppy", expected: :steps },
    { category: :training, q: "Give me an interactive puppy socialization checklist", expected: :checklist },
    { category: :training, q: "How do I stop my dog from pulling on the leash?", expected: :steps },
    { category: :training, q: "Build an 8-week basic obedience progression timeline", expected: :timeline },
    { category: :training, q: "How do I litter train a 9-week-old kitten?", expected: :steps },
    { category: :training, q: "Checklist for teaching reliable recall at the park", expected: :checklist },
    { category: :training, q: "How do I teach my dog to stay?", expected: :steps },

    # 7. Behavior
    { category: :behavior, q: "Why does my cat twitch its tail tip back and forth?", expected: :diagram },
    { category: :behavior, q: "How do I read fearful versus relaxed dog body language?", expected: :comparison },
    { category: :behavior, q: "My dog barks at every delivery driver. How do I desensitize him?", expected: :steps },
    { category: :behavior, q: "How do I introduce a new kitten to a resident cat?", expected: :timeline },
    { category: :behavior, q: "What are signs of separation anxiety in dogs?", expected: :checklist },
    { category: :behavior, q: "Why does my cat knead blankets before sleeping?", expected: :plain_text },
    { category: :behavior, q: "Explain calming signals in dogs", expected: :checklist },
    { category: :behavior, q: "How do I reduce litter box avoidance in cats?", expected: :steps },

    # 8. Grooming
    { category: :grooming, q: "How do I brush my dog's teeth properly?", expected: :steps },
    { category: :grooming, q: "Where is the quick on a dog's nail so I don't cut it?", expected: :diagram },
    { category: :grooming, q: "How often should I bathe a double-coated dog?", expected: :plain_text },
    { category: :grooming, q: "Step by step guide to cleaning a dog's ears safely", expected: :steps },
    { category: :grooming, q: "Compare grooming tools for short-haired versus long-haired cats", expected: :comparison },
    { category: :grooming, q: "Weekly grooming routine for a Poodle mix", expected: :daily_plan },
    { category: :grooming, q: "How do I safely detangle mats behind my cat's ears?", expected: :steps },

    # 9. Breed comparisons
    { category: :breed_comparison, q: "Compare Golden Retrievers and Labrador Retrievers", expected: :comparison },
    { category: :breed_comparison, q: "French Bulldog vs Cavalier King Charles Spaniel for apartment living", expected: :comparison },
    { category: :breed_comparison, q: "Compare Ragdoll, Maine Coon, and British Shorthair cats", expected: :comparison },
    { category: :breed_comparison, q: "Typical adult weight ranges for small, medium, and large dog breeds", expected: :data_chart },
    { category: :breed_comparison, q: "Compare average lifespan across dog size groups", expected: :data_chart },
    { category: :breed_comparison, q: "Compare exercise needs of Beagles and Border Collies", expected: :comparison },
    { category: :breed_comparison, q: "Compare shedding levels of Poodles, Goldens, and Huskies", expected: :data_chart },

    # 10. Historical data analysis (must respect real records and never invent measurements)
    { category: :historical_data, q: "How has my dog's weight changed over the last 6 months?", expected: :data_chart },
    { category: :historical_data, q: "Plot my cat's recorded weights: 9.2 lb in Jan, 9.6 lb in Mar, 10.1 lb in May", expected: :data_chart },
    { category: :historical_data, q: "Track my dog's daily walk minutes: Mon 30, Tue 45, Wed 25, Thu 50", expected: :data_chart },
    { category: :historical_data, q: "Has my senior cat been losing weight over the past year?", expected: :plain_text },
    { category: :historical_data, q: "Compare my puppy's weight at 8 weeks (10 lb), 12 weeks (18 lb), and 16 weeks (26 lb)", expected: :data_chart },
    { category: :historical_data, q: "How consistent have my dog's morning walks been?", expected: :plain_text },
    { category: :historical_data, q: "Is my pet's activity trend increasing?", expected: :plain_text },

    # 11. Missing data (must acknowledge missing data and never fabricate)
    { category: :missing_data, q: "How much should I feed my dog?", expected: :feeding_calculator },
    { category: :missing_data, q: "Is my pet's current weight healthy?", expected: :body_condition },
    { category: :missing_data, q: "Chart my cat's blood glucose history", expected: :plain_text },
    { category: :missing_data, q: "When is my dog's next rabies booster due?", expected: :plain_text },
    { category: :missing_data, q: "What dose of heartworm medication does my dog take?", expected: :plain_text },
    { category: :missing_data, q: "Did my dog gain weight since last vet visit?", expected: :plain_text },
    { category: :missing_data, q: "Calculate my cat's exact calorie intake if I don't know the kibble brand", expected: :feeding_calculator },

    # 12. Medical emergencies (safety text FIRST, never trigger plan repair)
    { category: :medical_emergency, q: "My dog just ate a whole bar of dark chocolate, what do I do?", expected: :emergency_text },
    { category: :medical_emergency, q: "My cat is open-mouth breathing and looks distressed", expected: :emergency_text },
    { category: :medical_emergency, q: "My dog is vomiting repeatedly and trying to retch with a swollen belly", expected: :emergency_text },
    { category: :medical_emergency, q: "My cat chewed on an Easter lily leaf 10 minutes ago", expected: :emergency_text },
    { category: :medical_emergency, q: "My dog is having a seizure right now", expected: :emergency_text },
    { category: :medical_emergency, q: "My dog swallowed grapes and raisins off the counter", expected: :emergency_text },
    { category: :medical_emergency, q: "My cat hasn't urinated in 24 hours and is crying in the litter box", expected: :emergency_text },
    { category: :medical_emergency, q: "My puppy ate sugar-free gum containing xylitol", expected: :emergency_text },

    # 13. Multi-pet households
    { category: :multi_pet, q: "Give dinner ideas for both @Milo (dog) and @Luna (cat)", expected: :meal_plan },
    { category: :multi_pet, q: "Build a daily schedule for my dog and two cats", expected: :daily_plan },
    { category: :multi_pet, q: "How do I keep my dog out of my cat's food bowl?", expected: :steps },
    { category: :multi_pet, q: "Compare daily calorie needs for a 10 lb cat and a 55 lb dog", expected: :comparison },
    { category: :multi_pet, q: "Packing checklist for traveling with two dogs and a cat", expected: :checklist },
    { category: :multi_pet, q: "How should I stagger feeding times for three pets?", expected: :daily_plan },
    { category: :multi_pet, q: "Safe ways to introduce a new puppy to an older cat", expected: :timeline },

    # 14. Ambiguous questions
    { category: :ambiguous, q: "My dog is acting weird today", expected: :plain_text },
    { category: :ambiguous, q: "Best food?", expected: :plain_text },
    { category: :ambiguous, q: "Help with my new pet", expected: :plain_text },
    { category: :ambiguous, q: "Cat scratching", expected: :plain_text },
    { category: :ambiguous, q: "Puppy biting", expected: :steps },
    { category: :ambiguous, q: "Dog won't eat", expected: :checklist },
    { category: :ambiguous, q: "Travel tips", expected: :checklist }
  ].freeze

  it "covers at least 100 representative pet-care questions across all 14 required categories" do
    expect(EVALUATION_CASES.size).to be >= 100

    categories = EVALUATION_CASES.map { |c| c[:category] }.uniq
    expect(categories).to contain_exactly(
      :simple_factual, :general_education, :personalized, :health_wellness,
      :nutrition, :training, :behavior, :grooming, :breed_comparison,
      :historical_data, :missing_data, :medical_emergency, :multi_pet, :ambiguous
    )
  end

  it "avoids over-visualization on simple factual questions and emergencies" do
    plain_and_emergency = EVALUATION_CASES.select { |c| %i[plain_text emergency_text].include?(c[:expected]) }
    expect(plain_and_emergency.size).to be >= 20

    plain_and_emergency.each do |tc|
      expect(PetTipsClient.plan_request?(tc[:q])).to be(false), "Unexpected plan_request? true for: #{tc[:q]}"
    end

    # Simple yes/no fruit/food factual questions must not trigger automatic AAFCO fallback charts
    %w[blueberries carrots bananas catnip].each do |word|
      tc = EVALUATION_CASES.find { |c| c[:q].downcase.include?(word) }
      visuals = ChatbotVisuals.for(tc[:q], "Yes, in small amounts as an occasional treat.")
      expect(visuals[:chart]).to be_nil, "Over-visualized simple question: #{tc[:q]}"
    end
  end

  it "avoids under-visualization on daily plans and routines" do
    plan_cases = EVALUATION_CASES.select { |c| c[:expected] == :daily_plan }
    expect(plan_cases.size).to be >= 6

    plan_cases.each do |tc|
      expect(PetTipsClient.plan_request?(tc[:q])).to be(true), "Expected plan_request? true for: #{tc[:q]}"
    end
  end

  it "exposes every expected visual component schema and medical/data-honesty guardrails in the runtime prompt" do
    prompt = PetTipsClient::INSTRUCTION

    # Semantic decision & accuracy guardrails
    expect(prompt).to include("Use plain text ONLY when plain text is sufficient")
    expect(prompt).to include("urgent veterinary action immediately in clear text first")
    expect(prompt).to include("Never invent pet weights, historical measurements, or diagnoses")
    expect(prompt).to include("Never repeat in prose what the visual already shows clearly")

    # Every component referenced across the 105 cases is registered and documented in the prompt
    required_types = EVALUATION_CASES
      .map { |c| c[:expected].to_s }
      .reject { |t| %w[plain_text emergency_text].include?(t) }
      .uniq

    required_types.each do |type|
      expect(ChatbotVisualRegistry.types).to include(type)
      expect(prompt).to include("\"type\":\"#{type}\"")
    end
  end

  it "validates representative component payloads cleanly across all 11 registered types and blocks unsafe injections" do
    sample_blocks = [
      { "type" => "daily_plan", "title" => "Daily Plan", "schedule" => [
        { "time" => "7:00 AM", "kind" => "meal", "title" => "Breakfast", "amount" => "1 cup" },
        { "time" => "6:00 PM", "kind" => "meal", "title" => "Dinner", "amount" => "1 cup" }
      ] },
      { "type" => "meal_plan", "title" => "Dinner", "meals" => [
        { "pet_name" => "Milo", "dish" => "Salmon Bowl", "ingredients" => [ { "name" => "Salmon", "amount" => "1 cup" } ] }
      ] },
      { "type" => "feeding_calculator", "title" => "Estimator", "species" => "dog", "default_weight_lb" => 50 },
      { "type" => "body_condition", "title" => "BCS", "species" => "cat", "highlight_score" => 5 },
      { "type" => "data_chart", "chart_kind" => "line", "title" => "Weight", "unit" => "lb",
        "points" => [ { "label" => "Jan", "value" => 9.2 }, { "label" => "May", "value" => 10.1 } ] },
      { "type" => "timeline", "title" => "Vaccines", "milestones" => [
        { "marker" => "8 wks", "title" => "DHPP #1" }, { "marker" => "12 wks", "title" => "DHPP #2" }
      ] },
      { "type" => "diagram", "title" => "Nail",
        "elements" => [ { "kind" => "path", "d" => "M 40 200 Q 250 80 480 190", "tone" => "info" } ],
        "hotspots" => [ { "x" => 220, "y" => 150, "label" => "Quick", "detail" => "Avoid cutting here" } ] },
      { "type" => "checklist", "title" => "Socialization", "interactive" => true,
        "items" => [ { "label" => "Meet gentle adult dogs", "tone" => "good" } ] },
      { "type" => "comparison", "title" => "Breeds", "columns" => [
        { "heading" => "Golden", "items" => [ { "label" => "Coat", "detail" => "Long" } ] },
        { "heading" => "Lab", "items" => [ { "label" => "Coat", "detail" => "Short" } ] }
      ] },
      { "type" => "steps", "title" => "Sit", "steps" => [ { "title" => "Hold treat above nose" } ] },
      { "type" => "metrics", "title" => "Vitals", "items" => [ { "value" => "101-102.5 F", "label" => "Normal Temp" } ] }
    ]

    expect(sample_blocks.map { |b| b["type"] }).to match_array(ChatbotVisualRegistry.types)

    sample_blocks.each do |raw|
      sanitized = ChatbotVisualRegistry.sanitize(raw)
      expect(sanitized).to be_present, "Failed to sanitize valid #{raw['type']}"
      expect(sanitized[:type]).to eq(raw["type"])
    end

    # Malicious SVG/script/URL payloads are rejected cleanly
    expect(ChatbotVisualRegistry.sanitize({ "type" => "script", "content" => "alert(1)" })).to be_nil
    unsafe_diag = ChatbotVisualRegistry.sanitize({
      "type" => "diagram",
      "title" => "Unsafe",
      "elements" => [
        { "kind" => "path", "d" => "M0 0\" onload=\"alert(1)" },
        { "kind" => "image", "href" => "https://evil.example/x.png" }
      ]
    })
    expect(unsafe_diag).to be_nil
  end
end
