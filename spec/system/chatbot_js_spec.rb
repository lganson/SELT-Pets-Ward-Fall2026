# frozen_string_literal: true

require "rails_helper"

# Liam's review on !58: the chatbot form goes through Turbo in a real browser, so the answer has to
# show there too. RSpec request specs and Cucumber (Rack::Test) don't run Turbo.
RSpec.describe "Pet Tips chatbot in a browser", type: :system, js: true do
  before do
    next if self.class.chrome_available?
    raise "Headless Chrome could not start" if ENV["REQUIRE_CHROME"]

    skip "Headless Chrome is not available on this machine"
  end

  def self.chrome_available?
    return @chrome_available if defined?(@chrome_available)

    options = Selenium::WebDriver::Chrome::Options.new(args: %w[--headless=new --no-sandbox --disable-dev-shm-usage])
    options.binary = ENV["CHROME_BIN"] if ENV["CHROME_BIN"]
    Selenium::WebDriver.for(:chrome, options: options).quit
    @chrome_available = true
  rescue Selenium::WebDriver::Error::WebDriverError
    @chrome_available = false
  end

  let(:user) { create(:account, first_name: "Jane") }

  # The chat's Stimulus controller marks the Chat/Feed tabs once it has connected. Clicking Ask
  # before that posts the form without JavaScript, and the answer may not show in time (failed on
  # main's pipeline for a13868f).
  def open_pet_tips
    click_link "Pet Tips"
    expect(page).to have_css(".chat-mode-tabs.has-indicator")
  end

  around do |example|
    old_key = ENV.fetch("GEMINI_API_KEY", nil)
    ENV["GEMINI_API_KEY"] = "test-key"
    example.run
  ensure
    old_key.nil? ? ENV.delete("GEMINI_API_KEY") : ENV["GEMINI_API_KEY"] = old_key
  end

  before do
    stub_request(:post, %r{generativelanguage\.googleapis\.com}).to_return(
      status: 200, headers: { "Content-Type" => "application/json" },
      body: { candidates: [ { content: { parts: [ { text: "Keep chocolate out of reach" } ] } } ] }.to_json
    )
    visit login_path
    fill_in "Email", with: user.email
    fill_in "Password", with: "SecurePassword123!"
    click_button "Log in"
    expect(page).to have_content("Logged in")
  end

  it "shows the answer after asking" do
    open_pet_tips
    fill_in "Your question", with: "Can cats eat chocolate?"
    click_button "Ask"

    expect(page).to have_content("Keep chocolate out of reach")
  end

  it "sends ongoing conversation history on follow-up questions and resets on New chat" do
    captured_contents = []
    WebMock.reset!
    stub_request(:post, %r{generativelanguage\.googleapis\.com}).to_return do |request|
      contents = JSON.parse(request.body)["contents"]
      captured_contents << contents
      last_text = contents.last.dig("parts", 0, "text")
      reply = if last_text == "Can cats eat chocolate?"
                "No, chocolate is toxic to cats."
      elsif last_text == "What about dogs?" && contents.length == 3
                "Chocolate is also toxic to dogs because of theobromine."
      elsif last_text == "How often should I brush a cat?" && contents.length == 1
                "Brush short-haired cats weekly and long-haired cats daily."
      else
                "Unexpected context."
      end
      {
        status: 200,
        headers: { "Content-Type" => "application/json" },
        body: { candidates: [ { content: { parts: [ { text: reply } ] } } ] }.to_json
      }
    end

    open_pet_tips
    fill_in "Your question", with: "Can cats eat chocolate?"
    click_button "Ask"
    expect(page).to have_content("No, chocolate is toxic to cats.")

    fill_in "Your question", with: "What about dogs?"
    click_button "Ask"
    expect(page).to have_content("Chocolate is also toxic to dogs because of theobromine.")

    expect(captured_contents.length).to eq(2)
    expect(captured_contents[1]).to eq([
      { "role" => "user", "parts" => [ { "text" => "Can cats eat chocolate?" } ] },
      { "role" => "model", "parts" => [ { "text" => "No, chocolate is toxic to cats." } ] },
      { "role" => "user", "parts" => [ { "text" => "What about dogs?" } ] }
    ])

    click_link "New chat"
    fill_in "Your question", with: "How often should I brush a cat?"
    click_button "Ask"
    expect(page).to have_content("Brush short-haired cats weekly and long-haired cats daily.")
    expect(captured_contents.last.length).to eq(1)
  end

  it "lets the user open the plus attach menu, upload a pet photo, and sends it to Gemini" do
    captured_parts = nil
    WebMock.reset!
    stub_request(:post, %r{generativelanguage\.googleapis\.com}).to_return do |request|
      captured_parts = JSON.parse(request.body).dig("contents", 0, "parts")
      {
        status: 200,
        headers: { "Content-Type" => "application/json" },
        body: { candidates: [ { content: { parts: [ { text: "That spot looks irritated. Have a vet examine it." } ] } } ] }.to_json
      }
    end

    open_pet_tips
    find('button[aria-label="Attach photos or files"]').click
    expect(page).to have_css(".chat-attach-menu__item", count: 3)
    expect(page).to have_content("Image")
    expect(page).to have_content(".jpg, .jpeg, .png, .webp, .gif")
    expect(page).to have_content("File")
    expect(page).to have_content(".pdf, .txt, .csv, .md, .rtf")
    expect(page).to have_content("Your pets")

    attach_file("chatbot-file-input", Rails.root.join("spec/fixtures/files/mowgli.png"), make_visible: true)
    expect(page).to have_css(".chat-attach-chip", text: "mowgli.png")

    fill_in "Your question", with: "What is this spot on his fur?"
    click_button "Ask"

    expect(page).to have_content("That spot looks irritated. Have a vet examine it.")
    expect(captured_parts.first.dig("inlineData", "mimeType")).to eq("image/png")
    expect(captured_parts.last["text"]).to eq("What is this spot on his fur?")
  end

  it "lets the user attach pets via + or @mention and renders rich offer cards" do
    milo = create(:pet, pet_owner_profile: user.pet_owner_profile, name: "Milo",
                        species: "Dog", breed: "Golden Retriever", age: 4,
                        care_notes: "Loves salmon kibble")
    post_record = create(:post, visibility: "public", pet_owner_profile: user.pet_owner_profile,
                                title: "Weekend sit for Milo", pets: [ milo ])
    sitter = create(:account, first_name: "Elena", last_name: "Reyes", role_caretaker: "1")
    create(:offer, post: post_record, caretaker_profile: sitter.caretaker_profile,
                   amount: "120", message: "I live nearby and love Goldens!")

    captured_system = nil
    WebMock.reset!
    stub_request(:post, %r{generativelanguage\.googleapis\.com}).to_return do |request|
      captured_system = JSON.parse(request.body).dig("systemInstruction", "parts").map { |p| p["text"] }.join("\n")
      {
        status: 200,
        headers: { "Content-Type" => "application/json" },
        body: { candidates: [ { content: { parts: [ { text: "You have 1 new offer from Elena Reyes for Weekend sit for Milo." } ] } } ] }.to_json
      }
    end

    open_pet_tips

    # Attach pet via + -> Your pets
    find('button[aria-label="Attach photos or files"]').click
    find(".chat-attach-menu__item", text: "Your pets").click
    find(".chat-pet-picker__row", text: "Milo").click
    expect(page).to have_css(".chat-attach-chip--pet", text: "Milo")

    # Test @mention popup
    input = find_field("Your question")
    input.send_keys("Check if I have any new offers for @")
    expect(page).to have_css(".chat-mention-menu__item", text: "Milo")
    find(".chat-mention-menu__item", text: "Milo").click
    expect(input.value).to include("@Milo")

    click_button "Ask"

    expect(page).to have_content("You have 1 new offer from Elena Reyes")
    expect(captured_system).to include("Milo", "Golden Retriever", "Loves salmon kibble", "Elena Reyes")
    expect(page).to have_css(".chat-account-card", text: "Weekend sit for Milo")
    expect(page).to have_link("Elena Reyes", href: public_profile_path(sitter))
    expect(page).to have_content("$120")
    expect(page).to have_content("I live nearby and love Goldens!")
  end

  it "renders generative visual meal cards from Gemini without showing raw JSON or AAFCO chart spam" do
    create(:pet, pet_owner_profile: user.pet_owner_profile, name: "Milo", species: "Dog", breed: "Golden Retriever")

    ui_json = {
      type: "meal_plan",
      title: "Tonight's Dinner Switch-Up",
      subtitle: "Fresh ideas for Milo",
      meals: [
        {
          pet_name: "Milo",
          dish: "Frozen Salmon Puzzle Bowl",
          tag: "Chicken-free",
          tone: "good",
          ingredients: [
            { name: "Salmon kibble", amount: "1.5 cups", note: "Base" },
            { name: "Blueberries", amount: "4 berries", note: "Topper" }
          ],
          prep: "Serve inside a chilled slow-feeder bowl."
        }
      ]
    }.to_json

    WebMock.reset!
    stub_request(:post, %r{generativelanguage\.googleapis\.com}).to_return(
      status: 200,
      headers: { "Content-Type" => "application/json" },
      body: {
        candidates: [ { content: { parts: [ { text: "Here is a fun dinner idea for Milo!\n\n<<<UI_JSON\n#{ui_json}\nUI_JSON>>>" } ] } } ]
      }.to_json
    )

    open_pet_tips
    fill_in "Your question", with: "Give me a new dinner idea for @Milo"
    click_button "Ask"

    expect(page).to have_content("Here is a fun dinner idea for Milo!")
    expect(page).not_to have_content("<<<UI_JSON")
    expect(page).not_to have_content("AAFCO")
    expect(page).to have_css(".chat-gen-card--meal", text: "Frozen Salmon Puzzle Bowl")
    expect(page).to have_content("Salmon kibble")
    expect(page).to have_content("1.5 cups")
    expect(page).to have_content("Chicken-free")
  end

  it "shows a dismissible popup error when uploading a file larger than 5 MB" do
    open_pet_tips

    Tempfile.create([ "huge_scan", ".pdf" ]) do |tmp|
      tmp.binmode
      tmp.write("0" * (5.megabytes + 1024))
      tmp.flush

      attach_file("chatbot-file-input", tmp.path, make_visible: true)

      expect(page).to have_css(".chat-toast", text: "File too large")
      expect(page).to have_css(".chat-toast", text: "5 MB limit")
      expect(page).not_to have_css(".chat-attach-chip")

      find(".chat-toast__close").click
      expect(page).not_to have_css(".chat-toast")
    end
  end

  it "toggles between Chat and a Twitter-style Feed of shared pet tips with clickable authors" do
    other = create(:account, first_name: "Liam", last_name: "Park")
    other_tip = create(:pet_tip, account: other, title: "Sidewalk heat test", body: "Hold your hand on pavement for 7 seconds.")
    own_tip = create(:pet_tip, account: user, title: "Frozen pumpkin lick mat", body: "Freeze plain pumpkin puree for calm evenings.")

    open_pet_tips

    expect(page).not_to have_css(".chat-rail", text: "Shared tips")
    expect(page).to have_css('.chat-mode-tab[data-mode="chat"][aria-selected="true"]')

    find('.chat-mode-tab[data-mode="feed"]').click

    expect(page).to have_css('.chat-mode-tab[data-mode="feed"][aria-selected="true"]')
    expect(page).to have_css(".tip-tweet", text: "Sidewalk heat test")
    expect(page).to have_css(".tip-tweet", text: "Frozen pumpkin lick mat")
    expect(page).to have_link("Liam Park", href: public_profile_path(other))
    expect(page).to have_link("Sidewalk heat test", href: pet_tip_path(other_tip))
    expect(page).to have_css("#tip-tweet-#{own_tip.id} button[aria-label='Pet tip options']")
    expect(page).not_to have_css("#tip-tweet-#{other_tip.id} button[aria-label='Pet tip options']")

    find('.chat-mode-tab[data-mode="chat"]').click
    expect(page).to have_css('.chat-mode-tab[data-mode="chat"][aria-selected="true"]')
    expect(page).to have_field("Your question")
  end

  it "renders interactive body condition and feeding calculator blocks that recalculate live on the client" do
    bcs_json = {
      type: "body_condition",
      title: "Understanding your dog's body condition",
      species: "dog",
      highlighted_score: 5,
      caveat: "Illustrative references only. Body condition should be assessed using both observation and palpation."
    }.to_json

    calc_json = {
      type: "feeding_calculator",
      title: "Interactive daily feeding estimator",
      species: "dog",
      default_weight_lb: 60,
      min_weight_lb: 5,
      max_weight_lb: 140,
      default_kcal_per_cup: 380,
      default_lifestyle: "neutered_adult",
      caveat: "General adult-dog energy estimate, not an individualized veterinary feeding prescription."
    }.to_json

    WebMock.reset!
    stub_request(:post, %r{generativelanguage\.googleapis\.com}).to_return(
      status: 200,
      headers: { "Content-Type" => "application/json" },
      body: {
        candidates: [ { content: { parts: [ {
          text: "Check rib feel and waist tuck along with daily calories.\n\n" \
                "<<<UI_JSON\n#{bcs_json}\nUI_JSON>>>\n\n<<<UI_JSON\n#{calc_json}\nUI_JSON>>>"
        } ] } } ]
      }.to_json
    )

    open_pet_tips
    fill_in "Your question", with: "Is my 60 lb dog overweight and how much should I feed him?"
    click_button "Ask"

    expect(page).to have_css(".chat-gen-card--bcs", text: "Understanding your dog's body condition")
    expect(page).to have_css(".chat-gen-card--calc", text: "Interactive daily feeding estimator")

    # Initial calculation at 60 lb neutered adult (factor 1.6): RER = 70*(27.2155^0.75) ≈ 834.5 -> MER ≈ 1,335 kcal, 3.5 cups
    expect(page).to have_css(".chat-calc-stat__val", text: "1,335")
    expect(page).to have_css(".chat-calc-stat__val", text: "3.5")

    # Switch lifestyle radio to Lower energy / weight loss (factor 1.0): updates immediately on client without a new request
    find(".chat-calc-radio", text: "Lower energy / weight loss").click
    expect(page).to have_css(".chat-calc-stat__val", text: "834")
    expect(page).to have_css(".chat-calc-stat__val", text: "2.2")

    # Click BCS score 7 and verify detail text updates
    find(".chat-bcs-score-btn", text: "7").click
    expect(page).to have_css(".chat-bcs-detail", text: "7/9")
    expect(page).to have_css(".chat-bcs-detail", text: "Heavy")
  end

  it "renders interactive declarative diagrams with clickable hotspots" do
    diagram_json = {
      type: "diagram",
      title: "Dog nail anatomy",
      subtitle: "Where to trim safely",
      elements: [
        { kind: "path", d: "M 80 210 Q 280 70 500 185", tone: "info", fill: false },
        { kind: "path", d: "M 80 210 Q 200 125 320 165", tone: "danger", fill: false }
      ],
      hotspots: [
        { x: 240, y: 155, label: "Quick", title: "Blood vessel inside nail", detail: "Contains blood vessels and nerves. Stop before this zone.", tone: "danger" },
        { x: 455, y: 175, label: "Safe tip", title: "Trim zone", detail: "Trim small slices here at a 45-degree angle.", tone: "good" }
      ]
    }.to_json

    WebMock.reset!
    stub_request(:post, %r{generativelanguage\.googleapis\.com}).to_return(
      status: 200,
      headers: { "Content-Type" => "application/json" },
      body: {
        candidates: [ { content: { parts: [ {
          text: "Always trim only the translucent tip past the quick.\n\n<<<UI_JSON\n#{diagram_json}\nUI_JSON>>>"
        } ] } } ]
      }.to_json
    )

    open_pet_tips
    fill_in "Your question", with: "Where is the quick on my dog's nail?"
    click_button "Ask"

    expect(page).to have_css(".chat-gen-card--diagram", text: "Dog nail anatomy")
    expect(page).to have_css(".chat-diagram-callout", text: "Blood vessel inside nail")
    find(".chat-diagram-pin", text: "2").click
    expect(page).to have_css(".chat-diagram-callout", text: "Trim zone")
    expect(page).to have_css(".chat-diagram-callout", text: "45-degree angle")
  end
end
