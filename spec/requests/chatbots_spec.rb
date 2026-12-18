# frozen_string_literal: true

require "rails_helper"

# Issue #44: the Pet Tips page asks the chatbot (GET /chatbot, POST /chatbot).
# PetTipsClient is the seam, so these specs stub it instead of Gemini.
RSpec.describe "Chatbots", type: :request do
  let(:account) { create(:account) }

  def answer(text, live: true)
    PetTipsClient::Answer.new(text: text, live: live)
  end

  it "redirects logged-out visitors to the login page" do
    get chatbot_path
    expect(response).to redirect_to(login_path)

    post chatbot_path, params: { question: "Can cats eat chocolate?" }
    expect(response).to redirect_to(login_path)
  end

  describe "when logged in" do
    before do
      ChatbotsController::RATE_LIMIT_STORE.clear
      log_in_as(account)
    end

    it "links Pet Tips from the banner" do
      get account_path
      expect(response.body).to include(%(href="#{chatbot_path}"), "Pet Tips")
    end

    it "shows the question form" do
      get chatbot_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Your question", 'maxlength="500"')
    end

    it "shows a live answer with the vet disclaimer" do
      allow(PetTipsClient).to receive(:ask).with("Can cats eat chocolate?")
                                           .and_return(answer("Keep chocolate out of reach.\nCall a vet if eaten."))

      post chatbot_path, params: { question: "Can cats eat chocolate?" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Can cats eat chocolate?", "Tips aren't a substitute for a vet")
      expect(response.body).to include("Keep chocolate out of reach.\n<br />Call a vet if eaten.")
      expect(response.body).not_to include("Live tips are unavailable right now")
    end

    it "says when the tip is a saved one" do
      allow(PetTipsClient).to receive(:ask).and_return(answer("Keep chocolate out of reach", live: false))

      post chatbot_path, params: { question: "Can cats eat chocolate?" }

      expect(response.body).to include("Live tips are unavailable right now", "Keep chocolate out of reach")
    end

    it "refuses an empty question without calling the chatbot" do
      allow(PetTipsClient).to receive(:ask)

      post chatbot_path, params: { question: "   " }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Ask a question to get a tip")
      expect(PetTipsClient).not_to have_received(:ask)
    end

    # AGENTS.md rule 9: the form's maxlength is checked on the server too.
    it "refuses a question over 500 characters" do
      allow(PetTipsClient).to receive(:ask)

      post chatbot_path, params: { question: "a" * 501 }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Your question is too long (maximum is 500 characters)")
      expect(PetTipsClient).not_to have_received(:ask)
    end

    it "limits each user to 10 questions a minute" do
      allow(PetTipsClient).to receive(:ask).and_return(answer("Keep chocolate out of reach"))

      10.times { post chatbot_path, params: { question: "Can cats eat chocolate?" } }
      expect(response).to have_http_status(:ok)

      post chatbot_path, params: { question: "Can cats eat chocolate?" }
      expect(response).to have_http_status(:too_many_requests)
      expect(response.body).to include("You&#39;re asking too fast. Try again in a minute")
      expect(PetTipsClient).to have_received(:ask).exactly(10).times
    end

    it "returns JSON with steps, sources, and visuals for multi-turn chat requests" do
      allow(PetTipsClient).to receive(:ask).with("Can cats eat chocolate?")
                                           .and_return(answer("Keep chocolate out of reach."))

      post chatbot_path, params: { question: "Can cats eat chocolate?" }, as: :json

      expect(response).to have_http_status(:ok)
      body = response.parsed_body
      expect(body["question"]).to eq("Can cats eat chocolate?")
      expect(body["answer"]).to eq("Keep chocolate out of reach.")
      expect(body["live"]).to be(true)
      expect(body["steps"]).to be_an(Array).and be_present
      expect(body["sources"]).to be_an(Array).and be_present
      expect(body.dig("visuals", "chart", "type")).to eq("bar")
    end

    it "returns JSON errors for blank and rate-limited requests" do
      post chatbot_path, params: { question: "   " }, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body["error"]).to eq("Ask a question to get a tip")

      allow(PetTipsClient).to receive(:ask).and_return(answer("Keep chocolate out of reach."))
      10.times { post chatbot_path, params: { question: "Can cats eat chocolate?" }, as: :json }

      post chatbot_path, params: { question: "Can cats eat chocolate?" }, as: :json
      expect(response).to have_http_status(:too_many_requests)
      expect(response.parsed_body["error"]).to eq("You're asking too fast. Try again in a minute")
    end

    it "forwards sanitized conversation history to PetTipsClient for follow-up questions" do
      expected_history = [
        { question: "Can cats eat chocolate?", answer: "No, chocolate is toxic to cats." }
      ]
      allow(PetTipsClient).to receive(:ask)
        .with("What about dogs?", history: expected_history)
        .and_return(answer("Chocolate is toxic to dogs too because of theobromine."))

      post chatbot_path, params: {
        question: "What about dogs?",
        history: [
          { question: "Can cats eat chocolate?", answer: "No, chocolate is toxic to cats." },
          { question: "", answer: "Ignored blank turn" },
          "not-a-hash"
        ]
      }, as: :json

      expect(response).to have_http_status(:ok)
      body = response.parsed_body
      expect(body["answer"]).to eq("Chocolate is toxic to dogs too because of theobromine.")
      expect(body["steps"]).to include("Analyzing pet food & toxicity safety")
      expect(PetTipsClient).to have_received(:ask).with("What about dogs?", history: expected_history)
    end

    it "accepts photo and PDF uploads and forwards them to PetTipsClient" do
      photo = fixture_file_upload(Rails.root.join("spec/fixtures/files/mowgli.png"), "image/png")
      pdf = Rack::Test::UploadedFile.new(StringIO.new("%PDF-1.4\nBlood panel normal"), "application/pdf", true,
                                         original_filename: "vet_report.pdf")

      allow(PetTipsClient).to receive(:ask).and_return(answer("ALT and kidney values look normal. Mention the mild rash to your vet."))

      post chatbot_path,
           params: { question: "Summarize this vet report and photo", attachments: [ photo, pdf ] },
           headers: { "ACCEPT" => "application/json" }

      expect(response).to have_http_status(:ok)
      body = response.parsed_body
      expect(body["answer"]).to include("ALT and kidney values look normal")
      expect(body["attachments"].map { |a| a["filename"] }).to eq([ "mowgli.png", "vet_report.pdf" ])
      expect(body["steps"]).to include("Reading your uploaded pet document")
      expect(PetTipsClient).to have_received(:ask).with(
        "Summarize this vet report and photo",
        history: [],
        attachments: [
          hash_including(filename: "mowgli.png", content_type: "image/png"),
          hash_including(filename: "vet_report.pdf", content_type: "application/pdf")
        ]
      )
    end

    it "allows uploading a vet PDF with no typed question using a helpful default prompt" do
      pdf = Rack::Test::UploadedFile.new(StringIO.new("%PDF-1.4\nCheckup notes"), "application/pdf", true,
                                         original_filename: "discharge.pdf")
      allow(PetTipsClient).to receive(:ask).and_return(answer("Summary of your vet visit notes."))

      post chatbot_path,
           params: { question: "", attachments: [ pdf ] },
           headers: { "ACCEPT" => "application/json" }

      expect(response).to have_http_status(:ok)
      expect(PetTipsClient).to have_received(:ask).with(
        a_string_including("Summarize this veterinary document"),
        history: [],
        attachments: [ hash_including(filename: "discharge.pdf", content_type: "application/pdf") ]
      )
    end

    it "rejects unsupported attachment file types without calling PetTipsClient" do
      bad_file = Rack::Test::UploadedFile.new(StringIO.new("PK\x03\x04"), "application/zip", true,
                                              original_filename: "archive.zip")
      allow(PetTipsClient).to receive(:ask)

      post chatbot_path,
           params: { question: "Read this", attachments: [ bad_file ] },
           headers: { "ACCEPT" => "application/json" }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body["error"]).to include("Unsupported file type")
      expect(PetTipsClient).not_to have_received(:ask)
    end

    it "rejects attachments larger than 5 MB without calling PetTipsClient" do
      oversized = Rack::Test::UploadedFile.new(StringIO.new("a" * (5.megabytes + 1)), "application/pdf", true,
                                               original_filename: "huge_vet_scan.pdf")
      allow(PetTipsClient).to receive(:ask)

      post chatbot_path,
           params: { question: "Read this", attachments: [ oversized ] },
           headers: { "ACCEPT" => "application/json" }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body["error"]).to include("5 MB or smaller")
      expect(PetTipsClient).not_to have_received(:ask)
    end

    it "sends no account details to Gemini for a general question" do
      pet = create(:pet, pet_owner_profile: account.pet_owner_profile, name: "Milo", species: "Dog")
      post_record = create(:post, visibility: "public", pet_owner_profile: account.pet_owner_profile,
                                  title: "Afternoon walk for Milo", pets: [ pet ])
      sitter = create(:account, first_name: "Elena", last_name: "Reyes", role_caretaker: "1")
      create(:offer, post: post_record, caretaker_profile: sitter.caretaker_profile, amount: "45")
      allow(PetTipsClient).to receive(:ask).and_return(answer("No, chocolate is toxic to cats."))

      post chatbot_path, params: { question: "Can cats eat chocolate?" }, as: :json

      expect(response).to have_http_status(:ok)
      expect(PetTipsClient).to have_received(:ask).with("Can cats eat chocolate?")
    end

    it "passes attached pet context and returns rich offer cards when asking about account data" do
      pet = create(:pet, pet_owner_profile: account.pet_owner_profile, name: "Milo",
                         species: "Dog", breed: "Corgi", age: 3, care_notes: "Allergic to chicken")
      post_record = create(:post, visibility: "public", pet_owner_profile: account.pet_owner_profile,
                                  title: "Afternoon walk for Milo", pets: [ pet ])
      sitter = create(:account, first_name: "Elena", last_name: "Reyes", role_caretaker: "1")
      create(:offer, post: post_record, caretaker_profile: sitter.caretaker_profile,
                     amount: "45", message: "Happy to walk Milo!")

      allow(PetTipsClient).to receive(:ask).and_return(answer("You have 1 pending offer from Elena Reyes for $45."))

      post chatbot_path,
           params: { question: "Check if I have any new offers for @Milo", pet_ids: [ pet.id ] },
           as: :json

      expect(response).to have_http_status(:ok)
      body = response.parsed_body
      expect(body["attached_pets"].map { |p| p["name"] }).to eq([ "Milo" ])
      offers_card = body.dig("visuals", "account_cards")&.find { |c| c["type"] == "offers_panel" }
      expect(offers_card).to be_present
      expect(offers_card.dig("posts", 0, "offers", 0, "sitter_name")).to eq("Elena Reyes")
      expect(PetTipsClient).to have_received(:ask).with(
        "Check if I have any new offers for @Milo",
        history: [],
        attachments: [],
        account_context: a_string_including("Milo", "Corgi", "Allergic to chicken", "Elena Reyes")
      )
    end

    it "returns generative ui_blocks enriched with pet photos and suppresses redundant static charts" do
      pet = create(:pet, pet_owner_profile: account.pet_owner_profile, name: "Milo", species: "Dog", breed: "Golden Retriever")
      pet.photo.attach(io: Rails.root.join("spec/fixtures/files/mowgli.png").open,
                       filename: "milo.png", content_type: "image/png")

      ui_blocks = [
        {
          type: "meal_plan",
          title: "Dinner Switch-Up",
          meals: [
            {
              pet_name: "Milo",
              dish: "Salmon Enrichment Bowl",
              ingredients: [ { name: "Salmon kibble", amount: "1.5 cups" } ]
            }
          ]
        }
      ]
      allow(PetTipsClient).to receive(:ask).and_return(
        PetTipsClient::Answer.new(text: "Try this enrichment bowl using a slow-feeder.", live: true, ui_blocks: ui_blocks)
      )

      post chatbot_path, params: { question: "What should I feed @Milo for dinner?", pet_ids: [ pet.id ] }, as: :json

      expect(response).to have_http_status(:ok)
      body = response.parsed_body
      expect(body.dig("visuals", "chart")).to be_nil
      blocks = body.dig("visuals", "ui_blocks")
      expect(blocks.length).to eq(1)
      expect(blocks.first["type"]).to eq("meal_plan")
      expect(blocks.first.dig("meals", 0, "pet_photo_url")).to be_present
    end

    it "rejects more than the maximum number of attachments without calling PetTipsClient" do
      files = Array.new(PetTipsClient::MAX_ATTACHMENTS + 1) do |i|
        Rack::Test::UploadedFile.new(StringIO.new("note #{i}"), "text/plain", true, original_filename: "note#{i}.txt")
      end
      allow(PetTipsClient).to receive(:ask)

      post chatbot_path,
           params: { question: "Read these", attachments: files },
           headers: { "ACCEPT" => "application/json" }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body["error"]).to eq("You can attach up to #{PetTipsClient::MAX_ATTACHMENTS} files at a time")
      expect(PetTipsClient).not_to have_received(:ask)
    end

    it "ignores a history value that isn't valid JSON" do
      photo = fixture_file_upload(Rails.root.join("spec/fixtures/files/mowgli.png"), "image/png")
      allow(PetTipsClient).to receive(:ask).and_return(answer("The coat looks healthy."))

      post chatbot_path,
           params: { question: "How does her coat look?", history: "{not json", attachments: [ photo ] },
           headers: { "ACCEPT" => "application/json" }

      expect(response).to have_http_status(:ok)
      expect(PetTipsClient).to have_received(:ask).with(
        "How does her coat look?", history: [], attachments: [ hash_including(filename: "mowgli.png") ]
      )
    end
  end
end
