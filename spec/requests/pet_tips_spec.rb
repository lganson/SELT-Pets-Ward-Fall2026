# frozen_string_literal: true

require "rails_helper"

# Issue #45: turning a chatbot answer into a pet tip post (GET /pet_tips/new, POST /pet_tips,
# GET /pet_tips/:id). Tips are listed on the Pet Tips page (GET /chatbot).
RSpec.describe "PetTips", type: :request do
  let(:author) { create(:account, first_name: "mowgli_mom") }
  let(:tip_params) { { pet_tip: { title: "Can cats eat chocolate?", body: "Keep chocolate out of reach" } } }

  it "redirects logged-out visitors to the login page" do
    get new_pet_tip_path
    expect(response).to redirect_to(login_path)

    expect { post pet_tips_path, params: tip_params }.not_to change(PetTip, :count)
    expect(response).to redirect_to(login_path)

    # Liam's review on !61: show needs a login too.
    get pet_tip_path(create(:pet_tip))
    expect(response).to redirect_to(login_path)
  end

  describe "when logged in" do
    before do
      ChatbotsController::RATE_LIMIT_STORE.clear
      log_in_as(author)
    end

    it "offers to make a chatbot answer into a tip post" do
      allow(PetTipsClient).to receive(:ask).and_return(PetTipsClient::Answer.new(text: "Keep chocolate out of reach", live: true))

      post chatbot_path, params: { question: "Can cats eat chocolate?" }

      expect(response.body).to include("Make this a pet tip post", %(action="#{new_pet_tip_path}"))
      expect(response.body).to include('value="Can cats eat chocolate?"', 'value="Keep chocolate out of reach"')
    end

    it "prefills the form from a chatbot answer" do
      get new_pet_tip_path, params: tip_params

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('value="Can cats eat chocolate?"', "Keep chocolate out of reach")
      expect(response.body).to include('maxlength="150"', 'maxlength="2000"')
    end

    # Liam's review on !61: a long chatbot answer is cut to the limits before the user edits it.
    it "cuts a long question and answer to the limits" do
      get new_pet_tip_path, params: { pet_tip: { title: "t" * 200, body: "b" * 2500 } }

      expect(response.body).to include(%(value="#{"t" * 147}..."))
      expect(response.body).to include("#{"b" * 1997}...</textarea>")
    end

    # Liam's review on !61: a hand-made URL like /pet_tips/new?pet_tip=foo shows an empty form.
    it "ignores a pet_tip parameter that isn't a title and body" do
      get new_pet_tip_path, params: { pet_tip: "foo" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Publish tip")
    end

    it "publishes a tip labeled Pet tip" do
      expect { post pet_tips_path, params: tip_params }.to change(PetTip, :count).by(1)

      tip = PetTip.last
      expect(tip.account).to eq(author)
      expect(response).to redirect_to(pet_tip_path(tip))
      follow_redirect!
      expect(response.body).to include("Pet tip published", "Can cats eat chocolate?", "Pet tip", "mowgli_mom")
    end

    it "keeps line breaks in the body" do
      post pet_tips_path, params: { pet_tip: { title: "Chocolate", body: "Keep it away.\nCall a vet." } }
      follow_redirect!

      expect(response.body).to include("Keep it away.\n<br />Call a vet.")
    end

    it "refuses a blank body" do
      expect {
        post pet_tips_path, params: { pet_tip: { title: "Can cats eat chocolate?", body: " " } }
      }.not_to change(PetTip, :count)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Body can&#39;t be blank")
    end

    it "lists other users' tips on the Pet Tips page, newest first" do
      other = create(:account, first_name: "sam_sits")
      create(:pet_tip, account: other, title: "Brush your dog every week", created_at: 2.days.ago)
      create(:pet_tip, account: other, title: "Fresh water every day", created_at: 1.day.ago)

      get chatbot_path

      expect(response.body).to include("sam_sits")
      expect(response.body.index("Fresh water every day")).to be < response.body.index("Brush your dog every week")
    end

    # Liam's review on !61: the Pet Tips page lists only the newest tips.
    it "lists at most the newest shared tips" do
      stub_const("ChatbotsController::SHARED_TIPS_LIMIT", 2)
      create(:pet_tip, title: "Oldest tip", created_at: 3.days.ago)
      create(:pet_tip, title: "Middle tip", created_at: 2.days.ago)
      create(:pet_tip, title: "Newest tip", created_at: 1.day.ago)

      get chatbot_path

      expect(response.body).to include("Newest tip", "Middle tip")
      expect(response.body).not_to include("Oldest tip")
    end

    it "goes back to Pet Tips for a tip that doesn't exist" do
      get pet_tip_path(0)

      expect(response).to redirect_to(chatbot_path)
      follow_redirect!
      expect(response.body).to include("Pet tip not found")
    end

    it "saves and displays an optional image_url on a published tip" do
      image_url = "https://cdn.pixabay.com/photo/siamese-1_640.jpg"
      post pet_tips_path, params: {
        pet_tip: { title: "Siamese care", body: "Keep indoors", image_url: image_url }
      }

      tip = PetTip.last
      expect(tip.image_url).to eq(image_url)
      follow_redirect!
      expect(response.body).to include(%(src="#{image_url}"))
    end

    it "preserves image_query when publishing fails validation" do
      allow(PetApiClient).to receive(:search).with("Ragdoll").and_call_original

      post pet_tips_path, params: {
        image_query: "Ragdoll",
        pet_tip: { title: "Ragdoll care", body: " " }
      }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include('value="Ragdoll"')
      expect(PetApiClient).to have_received(:search).with("Ragdoll")
    end
  end

  # Sharing from the chatbot in a browser posts the chat itself (PetTipDraft): the title sums up
  # the conversation and the chat's pet photos and AI visuals can go with the tip.
  describe "sharing a chat" do
    let(:profile) { author.pet_owner_profile }
    let(:milo) do
      create(:pet, name: "Milo", species: "Dog", pet_owner_profile: profile).tap do |pet|
        pet.photo.attach(io: file_fixture("mowgli.png").open, filename: "milo.png", content_type: "image/png")
      end
    end
    let(:meal_card) do
      { kind: "card", data: { type: "meal_plan", title: "Salmon night",
                              meals: [ { pet_name: "Milo", dish: "Salmon bowl", ingredients: [ { name: "Salmon" } ] } ] } }
    end
    let(:chart) do
      { kind: "chart", data: { type: "bar", title: "Sleep by life stage",
                               items: [ { label: "Adult dogs", value: 13, max: 24, display: "12–14 hrs" } ] } }
    end
    let(:chat_context) do
      { turns: [ { question: "What should I give my pets for dinner?", answer: "Try a salmon bowl." },
                 { question: "I wanna switch it up", answer: "Serve the kibble in a slow feeder." } ],
        pet_ids: [ milo.id ], visuals: [ meal_card, chart ] }.to_json
    end

    before do
      log_in_as(author)
      allow(PetTipsClient).to receive(:title_for).and_return("Dinner ideas for cats and dogs")
    end

    it "titles the tip from the whole chat and offers its pet photos and visuals" do
      post draft_pet_tips_path, params: {
        summarize: "1", chat_context: chat_context,
        pet_tip: { title: "I wanna switch it up", body: "Serve the kibble in a slow feeder." }
      }

      expect(response).to have_http_status(:ok)
      doc = Nokogiri::HTML(response.body)
      expect(doc.at_css("#pet_tip_title")["value"]).to eq("Dinner ideas for cats and dogs")
      expect(doc.at_css("#pet_photo_#{milo.id}")["checked"]).to eq("checked")
      expect(doc.css("input[name='visual_indexes[]']").map { |input| input["value"] }).to eq(%w[0 1])
      expect(doc.at_css(".tip-pick--visual").text).to include("Meal plan", "Salmon night")
      # Justen's breed photo search (issue #51) is still there.
      expect(doc.at_css("#image_query")).to be_present
    end

    it "keeps the user's edited title when Find images reloads the form" do
      post draft_pet_tips_path, params: { chat_context: chat_context, image_query: "Beagle",
                                          pet_photo_ids: [], visual_indexes: [ "1" ],
                                          pet_tip: { title: "My own title", body: "Edited" } }

      doc = Nokogiri::HTML(response.body)
      expect(doc.at_css("#pet_tip_title")["value"]).to eq("My own title")
      expect(doc.at_css("#pet_photo_#{milo.id}")["checked"]).to be_nil
      expect(doc.at_css("#tip_visual_1")["checked"]).to eq("checked")
      expect(PetTipsClient).not_to have_received(:title_for)
    end

    it "publishes the picked pet photos and visuals, never another account's pet" do
      stranger = create(:pet, name: "Rex", pet_owner_profile: create(:account).pet_owner_profile)
      stranger.photo.attach(io: file_fixture("mowgli.png").open, filename: "rex.png", content_type: "image/png")
      forged = JSON.parse(chat_context).merge("pet_ids" => [ milo.id, stranger.id ]).to_json

      post pet_tips_path, params: { chat_context: forged, pet_photo_ids: [ milo.id, stranger.id ], visual_indexes: [ "0" ],
                                    pet_tip: { title: "Dinner ideas for cats and dogs", body: "Try a salmon bowl." } }

      tip = PetTip.last
      expect(response).to redirect_to(pet_tip_path(tip))
      expect(tip.photos.map(&:blob)).to eq([ milo.photo.blob ])
      expect(tip.visuals).to eq([ PetTipVisuals.sanitize(JSON.parse(meal_card.to_json)) ])

      follow_redirect!
      expect(response.body).to include("Salmon night", "For Milo", "Salmon bowl")
      expect(Nokogiri::HTML(response.body).css("#pet-tip .post-gallery img").size).to eq(1)
    end

    it "keeps the pet's photo when the tip is deleted, and the tip's when the pet is" do
      post pet_tips_path, params: { chat_context: chat_context, pet_photo_ids: [ milo.id ],
                                    pet_tip: { title: "Dinner ideas", body: "Try a salmon bowl." } }
      tip = PetTip.last
      blob = milo.photo.blob

      perform_enqueued_jobs { milo.destroy! }

      expect(ActiveStorage::Blob.exists?(blob.id)).to be(true)
      expect(tip.reload.photos.first.blob).to eq(blob)
    end
  end

  describe "deleting a shared pet tip and linking its author" do
    let!(:tip) { create(:pet_tip, account: author, title: "Hydration reminder", body: "Refresh water daily.") }
    let(:other_user) { create(:account, first_name: "Other") }

    it "redirects logged-out visitors trying to delete a tip" do
      expect { delete pet_tip_path(tip) }.not_to change(PetTip, :count)
      expect(response).to redirect_to(login_path)
    end

    it "shows the options menu to the author, links to their profile, and lets them delete the tip" do
      log_in_as(author)
      get pet_tip_path(tip)

      doc = Nokogiri::HTML(response.body)
      expect(doc.at_css('button[aria-label="Pet tip options"]')).to be_present
      expect(doc.text).to include("Delete pet tip")
      expect(doc.css("a[href='#{public_profile_path(author)}']")).to be_present

      expect { delete pet_tip_path(tip) }.to change(PetTip, :count).by(-1)
      expect(response).to redirect_to(chatbot_path)
      follow_redirect!
      expect(response.body).to include("Pet tip deleted")
    end

    it "hides the options menu from other users, links the author's profile, and blocks deletion" do
      log_in_as(other_user)
      get pet_tip_path(tip)

      doc = Nokogiri::HTML(response.body)
      expect(doc.at_css('button[aria-label="Pet tip options"]')).to be_nil
      expect(doc.text).not_to include("Delete pet tip")
      expect(doc.css("a[href='#{public_profile_path(author)}']")).to be_present

      expect { delete pet_tip_path(tip) }.not_to change(PetTip, :count)
      expect(response).to redirect_to(pet_tip_path(tip))
      follow_redirect!
      expect(response.body).to include("You can only delete your own pet tips")
    end
  end
end
