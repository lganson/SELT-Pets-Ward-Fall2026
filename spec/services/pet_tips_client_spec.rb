# frozen_string_literal: true

require "rails_helper"

# Issue #44: the seam around Gemini. WebMock stubs every call, so these tests never reach the
# real API, cost nothing and give the same answer every run.
# A string describe, so this file loads before PetTipsClient exists (test first).
RSpec.describe "PetTipsClient" do
  let(:question) { "Can cats eat chocolate?" }
  let(:endpoint) { "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent" }

  # Sets environment variables for one example and puts the old values back after.
  def with_env(vars)
    old = vars.keys.to_h { |key| [ key, ENV.fetch(key, nil) ] }
    vars.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
    yield
  ensure
    old.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
  end

  def gemini_returns(*texts)
    parts = texts.map { |text| { text: text } }
    stub_request(:post, endpoint).to_return(
      status: 200, headers: { "Content-Type" => "application/json" },
      body: { candidates: [ { content: { parts: parts } } ] }.to_json
    )
  end

  around { |example| with_env("GEMINI_API_KEY" => "test-key", "GEMINI_MODEL" => nil) { example.run } }

  it "sends the question to the AI service" do
    gemini_returns("Keep chocolate out of reach")

    answer = PetTipsClient.ask(question)

    expect(answer.text).to eq("Keep chocolate out of reach")
    expect(answer).to be_live
    expect(a_request(:post, endpoint).with { |request|
      body = JSON.parse(request.body)
      body.dig("contents", 0, "parts", 0, "text") == question &&
        body.dig("systemInstruction", "parts", 0, "text").present? &&
        body.dig("generationConfig", "maxOutputTokens").to_i.positive?
    }).to have_been_made.once
  end

  it "joins an answer that comes in several parts" do
    gemini_returns("Keep chocolate ", "out of reach")
    expect(PetTipsClient.ask(question).text).to eq("Keep chocolate out of reach")
  end

  it "returns a saved fallback tip when the service errors or times out" do
    failures = [
      -> { stub_request(:post, endpoint).to_return(status: 503) },
      -> { stub_request(:post, endpoint).to_return(status: 429) },
      -> { stub_request(:post, endpoint).to_timeout },
      -> { stub_request(:post, endpoint).to_return(status: 200, body: "not json") },
      -> { stub_request(:post, endpoint).to_return(status: 200, body: { candidates: [] }.to_json) },
      # Liam's review on !58: JSON that isn't an object, and connections that drop mid-reply.
      -> { stub_request(:post, endpoint).to_return(status: 200, body: "[]") },
      -> { stub_request(:post, endpoint).to_raise(EOFError) },
      -> { stub_request(:post, endpoint).to_raise(Net::WriteTimeout) }
    ]

    failures.each do |failure|
      WebMock.reset!
      failure.call
      answer = PetTipsClient.ask(question)

      expect(answer).not_to be_live
      expect(PetTipsClient.saved_tips).to include(answer.text)
    end
  end

  # Liam's review on !58: a thinking model can return its reasoning as parts marked "thought".
  it "leaves out the model's thinking parts" do
    stub_request(:post, endpoint).to_return(
      status: 200, headers: { "Content-Type" => "application/json" },
      body: { candidates: [ { content: { parts: [ { text: "Let me think about cats", thought: true },
                                                  { text: "Keep chocolate out of reach" } ] } } ] }.to_json
    )

    expect(PetTipsClient.ask(question).text).to eq("Keep chocolate out of reach")
  end

  # Liam's review on !58: so a quota or key problem shows up in the Heroku logs.
  it "logs when the service answers with an error status" do
    stub_request(:post, endpoint).to_return(status: 429)
    allow(Rails.logger).to receive(:warn)

    PetTipsClient.ask(question)

    expect(Rails.logger).to have_received(:warn).with("PetTipsClient: HTTP 429")
  end

  it "reads the API key from the environment" do
    gemini_returns("Keep chocolate out of reach")
    PetTipsClient.ask(question)
    expect(a_request(:post, endpoint).with(headers: { "x-goog-api-key" => "test-key" })).to have_been_made

    with_env("GEMINI_API_KEY" => nil) do
      WebMock.reset!
      answer = PetTipsClient.ask(question)

      expect(answer).not_to be_live
      expect(a_request(:post, /generativelanguage/)).not_to have_been_made
    end
  end

  it "uses the model named in GEMINI_MODEL" do
    other = "https://generativelanguage.googleapis.com/v1beta/models/gemini-4-hydrogen:generateContent"
    stub_request(:post, other).to_return(status: 200, body: { candidates: [ { content: { parts: [ { text: "Hi" } ] } } ] }.to_json)

    with_env("GEMINI_MODEL" => "gemini-4-hydrogen") { PetTipsClient.ask(question) }
    expect(a_request(:post, other)).to have_been_made
  end

  it "includes prior conversation turns as alternating user and model contents" do
    gemini_returns("Chocolate is also toxic to dogs because of theobromine.")
    history = [
      { question: "Can cats eat chocolate?", answer: "No, chocolate is toxic to cats." }
    ]

    answer = PetTipsClient.ask("What about dogs?", history: history)

    expect(answer.text).to eq("Chocolate is also toxic to dogs because of theobromine.")
    expect(a_request(:post, endpoint).with { |request|
      body = JSON.parse(request.body)
      body["contents"] == [
        { "role" => "user", "parts" => [ { "text" => "Can cats eat chocolate?" } ] },
        { "role" => "model", "parts" => [ { "text" => "No, chocolate is toxic to cats." } ] },
        { "role" => "user", "parts" => [ { "text" => "What about dogs?" } ] }
      ]
    }).to have_been_made.once
  end

  it "ignores incomplete history turns and keeps only the most recent turns" do
    gemini_returns("Follow-up answer.")
    history = (1..15).map { |i| { question: "Q#{i}", answer: "A#{i}" } }
    history << { question: "   ", answer: "Missing question" }
    history << { question: "Missing answer", answer: "" }

    PetTipsClient.ask("Final follow-up", history: history)

    expect(a_request(:post, endpoint).with { |request|
      contents = JSON.parse(request.body)["contents"]
      contents.length == (PetTipsClient::MAX_HISTORY_TURNS * 2) + 1 &&
        contents.first == { "role" => "user", "parts" => [ { "text" => "Q4" } ] } &&
        contents.last == { "role" => "user", "parts" => [ { "text" => "Final follow-up" } ] }
    }).to have_been_made.once
  end

  it "sends image and PDF attachments as base64 inlineData parts to Gemini" do
    gemini_returns("The skin spot looks slightly red. Have a vet check it if it spreads.")
    image_bytes = "\x89PNG\r\n\x1A\nfake-image".b
    pdf_bytes = "%PDF-1.4\nVet lab summary".b

    answer = PetTipsClient.ask(
      "What does this spot and vet report look like?",
      attachments: [
        { filename: "spot.png", content_type: "image/png", data: image_bytes },
        { filename: "vet_summary.pdf", content_type: "application/pdf", data: pdf_bytes }
      ]
    )

    expect(answer.text).to include("skin spot")
    expect(a_request(:post, endpoint).with { |request|
      parts = JSON.parse(request.body).dig("contents", 0, "parts")
      parts == [
        { "inlineData" => { "mimeType" => "image/png", "data" => Base64.strict_encode64(image_bytes) } },
        { "inlineData" => { "mimeType" => "application/pdf", "data" => Base64.strict_encode64(pdf_bytes) } },
        { "text" => "What does this spot and vet report look like?" }
      ]
    }).to have_been_made.once
  end

  it "includes account_context in systemInstruction when provided" do
    gemini_returns("Feed Milo his salmon kibble with warm water.")

    PetTipsClient.ask(
      "What should I feed @Milo for dinner?",
      account_context: "USER PETS: Milo (Dog, Golden Retriever, sensitive stomach, salmon kibble)"
    )

    expect(a_request(:post, endpoint).with { |request|
      sys_parts = JSON.parse(request.body).dig("systemInstruction", "parts")
      sys_parts.any? { |p| p["text"].to_s.include?("Milo (Dog, Golden Retriever") }
    }).to have_been_made.once
  end

  it "parses a generative UI JSON block into ui_blocks and strips it from answer text" do
    ui_payload = {
      type: "meal_plan",
      title: "Tonight's Dinner Ideas",
      subtitle: "Tailored for Milo & Luna",
      meals: [
        {
          pet_name: "Milo",
          dish: "Frozen Salmon Puzzle Bowl",
          tag: "Chicken-free",
          tone: "good",
          ingredients: [
            { name: "Salmon kibble", amount: "1.5 cups", note: "Base" },
            { name: "Warm water", amount: "2 tbsp", note: "Hydration" }
          ],
          prep: "Soak kibble briefly and freeze in a slow-feeder mat for 20 minutes."
        }
      ]
    }
    raw_reply = "Here is a fun, chicken-free dinner switch-up for Milo!\n\n<<<UI_JSON\n#{ui_payload.to_json}\nUI_JSON>>>"
    gemini_returns(raw_reply)

    answer = PetTipsClient.ask("What should I feed Milo?")

    expect(answer.text).to eq("Here is a fun, chicken-free dinner switch-up for Milo!")
    expect(answer.ui_blocks.length).to eq(1)
    expect(answer.ui_blocks.first[:type]).to eq("meal_plan")
    expect(answer.ui_blocks.first[:meals].first[:dish]).to eq("Frozen Salmon Puzzle Bowl")
  end

  it "ignores malformed or unsupported UI JSON blocks while keeping clean prose" do
    gemini_returns("Try a slow-feeder bowl tonight.\n\n<<<UI_JSON\n{not valid json\nUI_JSON>>>")

    answer = PetTipsClient.ask("Dinner idea?")

    expect(answer.text).to eq("Try a slow-feeder bowl tonight.")
    expect(answer.ui_blocks).to eq([])
  end

  describe ".title_for" do
    let(:turns) do
      [ { question: "What should I give my pets for dinner?", answer: "Try a salmon bowl." },
        { question: "I wanna switch it up", answer: "Serve it in a slow feeder." } ]
    end

    it "asks Gemini to title the whole chat and cleans up the reply" do
      gemini_returns("\"Dinner ideas for cats and dogs.\"")
      pets = [ build(:pet, name: "Milo", species: "Dog"), build(:pet, name: "Luna", species: "Cat", breed: "Siamese") ]

      expect(PetTipsClient.title_for(turns: turns, pets: pets)).to eq("Dinner ideas for cats and dogs")
      expect(a_request(:post, endpoint).with { |request|
        body = JSON.parse(request.body)
        prompt = body.dig("contents", 0, "parts", 0, "text")
        body.dig("systemInstruction", "parts", 0, "text").include?("never the pets' own names") &&
          prompt.include?("What should I give my pets for dinner?") && prompt.include?("I wanna switch it up") &&
          prompt.include?("Cat, Siamese") && !prompt.include?("Milo")
      }).to have_been_made.once
    end

    it "gives up without a key, on an error, or when the reply isn't title-sized" do
      expect(with_env("GEMINI_API_KEY" => nil) { PetTipsClient.title_for(turns: turns) }).to be_nil

      stub_request(:post, endpoint).to_return(status: 503)
      expect(PetTipsClient.title_for(turns: turns)).to be_nil

      gemini_returns("This is a very long reply that rambles on and on instead of giving a short title at all")
      expect(PetTipsClient.title_for(turns: turns)).to be_nil
    end
  end

  # A plan request gets a daily_plan card: a timeline of the pet's day, not a generic chart.
  describe "daily plans" do
    let(:plan_question) { "Draft me up a weight loss plan and diet for @Milo. Include diet, exercise, and times." }
    let(:plan_json) do
      { type: "daily_plan", title: "Milo's Weight Loss Day", subtitle: "Golden Retriever, chicken-free",
        targets: [ { label: "Daily food", value: "2 cups" }, { label: "Exercise", value: "60 min" } ],
        schedule: [
          { time: "7:00 AM", kind: "meal", title: "Breakfast", amount: "3/4 cup salmon kibble" },
          { time: "7:30 AM", kind: "exercise", title: "Brisk walk", amount: "30 min", detail: "Hills if he's up to it" },
          { time: "6:00 PM", kind: "Weigh In", title: "Weekly weigh-in" },
          { time: "9:00 PM", kind: "<script>", title: "Bedtime" }
        ],
        tips: [ "Swap treats for green beans" ] }
    end

    it "keeps a daily_plan card and cleans up each entry" do
      gemini_returns("Here's Milo's day.\n\n<<<UI_JSON\n#{plan_json.to_json}\nUI_JSON>>>")

      answer = PetTipsClient.ask(plan_question)

      plan = answer.ui_blocks.first
      expect(plan).to include(type: "daily_plan", title: "Milo's Weight Loss Day")
      expect(plan[:schedule].map { |entry| entry[:kind] }).to eq(%w[meal exercise weigh_in other])
      expect(plan[:targets].first).to eq(label: "Daily food", value: "2 cups")
      expect(a_request(:post, endpoint)).to have_been_made.once
    end

    it "asks once more, in JSON mode, when a plan answer comes back without its card" do
      stub_request(:post, endpoint).to_return(
        { status: 200, body: { candidates: [ { content: { parts: [ { text: "Check out his plan below." } ] } } ] }.to_json },
        { status: 200, body: { candidates: [ { content: { parts: [ { text: plan_json.to_json } ] } } ] }.to_json }
      )

      answer = PetTipsClient.ask(plan_question, account_context: "ATTACHED PETS:\n- Milo (Dog, Golden Retriever, 5 years old) | Care notes: chicken allergy")

      expect(answer.ui_blocks.map { |block| block[:type] }).to eq(%w[daily_plan])
      expect(a_request(:post, endpoint).with { |request|
        body = JSON.parse(request.body)
        body.dig("generationConfig", "responseMimeType") == "application/json" &&
          body.dig("contents", 0, "parts", 0, "text").include?("chicken allergy")
      }).to have_been_made.once
    end

    it "still answers when the repair fails, and never repairs a question that isn't asking for a plan" do
      stub_request(:post, endpoint).to_return(
        { status: 200, body: { candidates: [ { content: { parts: [ { text: "Walk him more." } ] } } ] }.to_json },
        { status: 503 }
      )
      expect(PetTipsClient.ask(plan_question)).to have_attributes(text: "Walk him more.", ui_blocks: [])

      WebMock.reset!
      gemini_returns("Keep chocolate out of reach")
      PetTipsClient.ask(question)
      expect(a_request(:post, endpoint)).to have_been_made.once
    end

    it "tells Gemini to tailor answers to the tagged pet and to plan the whole day" do
      gemini_returns("Ok")

      PetTipsClient.ask(plan_question)

      expect(a_request(:post, endpoint).with { |request|
        instruction = JSON.parse(request.body).dig("systemInstruction", "parts", 0, "text")
        instruction.include?("daily_plan (REQUIRED whenever the user asks for a plan") &&
          instruction.include?("Never give generic advice for other species or sizes") &&
          instruction.include?("unless you actually include its JSON block")
      }).to have_been_made.once
    end
  end
end
