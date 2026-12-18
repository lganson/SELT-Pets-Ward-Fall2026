# frozen_string_literal: true

require "rails_helper"

# Sharing a Pet Tips chat as a tip in a real browser: the title sums up the whole chat, and the
# pets attached in it and the assistant's visuals are offered as pictures for the tip.
RSpec.describe "Sharing a chat as a pet tip", type: :system, js: true do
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

  let(:owner) { create(:account, first_name: "John") }

  def pet_with_photo(name, species)
    create(:pet, name: name, species: species, pet_owner_profile: owner.pet_owner_profile).tap do |pet|
      pet.photo.attach(io: file_fixture("mowgli.png").open, filename: "#{name}.png", content_type: "image/png")
    end
  end

  def gemini_text(text)
    { status: 200, headers: { "Content-Type" => "application/json" },
      body: { candidates: [ { content: { parts: [ { text: text } ] } } ] }.to_json }
  end

  around do |example|
    old_key = ENV.fetch("GEMINI_API_KEY", nil)
    ENV["GEMINI_API_KEY"] = "test-key"
    example.run
  ensure
    old_key.nil? ? ENV.delete("GEMINI_API_KEY") : ENV["GEMINI_API_KEY"] = old_key
  end

  before do
    ChatbotsController::RATE_LIMIT_STORE.clear
    pet_with_photo("Milo", "Dog")
    pet_with_photo("Luna", "Cat")

    meal_plan = { type: "meal_plan", title: "Salmon night", subtitle: "Chicken-free for Milo",
                  meals: [ { pet_name: "Milo", dish: "Salmon puzzle bowl", tag: "Chicken-free", tone: "good",
                             ingredients: [ { name: "Salmon kibble", amount: "1.5 cups" } ] } ] }.to_json
    stub_request(:post, %r{generativelanguage\.googleapis\.com}).to_return do |request|
      body = JSON.parse(request.body)
      if body.dig("systemInstruction", "parts", 0, "text").include?("You write the title")
        gemini_text("Dinner ideas for cats and dogs")
      elsif body["contents"].size == 1
        gemini_text("Here are dinner ideas for both!\n\n<<<UI_JSON\n#{meal_plan}\nUI_JSON>>>")
      else
        gemini_text("Serve Milo's kibble in a slow feeder and give Luna plain cooked salmon.")
      end
    end

    visit login_path
    fill_in "Email", with: owner.email
    fill_in "Password", with: "SecurePassword123!"
    click_button "Log in"
    expect(page).to have_content("Logged in")
  end

  it "titles the tip from the whole chat and attaches the chat's pet photos and visuals" do
    click_link "Pet Tips"
    fill_in "Your question", with: "What should I give @Milo and @Luna for dinner?"
    click_button "Ask"
    expect(page).to have_css(".chat-gen-card--meal", text: "Salmon puzzle bowl")

    fill_in "Your question", with: "I wanna switch it up, give me a new idea"
    click_button "Ask"
    expect(page).to have_content("Serve Milo's kibble in a slow feeder")

    # Each answer's share button appears once its reply has finished revealing.
    expect(page).to have_button("Make this a pet tip post", count: 2)
    all("button", text: "Make this a pet tip post").last.click

    expect(page).to have_field("Title", with: "Dinner ideas for cats and dogs")
    expect(find_field("Body").value).to include("Serve Milo's kibble in a slow feeder")
    expect(page).to have_css(".tip-pick--photo", count: 2)
    expect(page).to have_css(".tip-pick--visual", text: "Meal plan")
    expect(page).to have_field("Find images for a different pet or breed")

    find(".tip-pick--photo", text: "Luna").click
    find(".tip-pick--visual", text: "Meal plan").click
    click_button "Publish tip"

    expect(page).to have_content("Pet tip published")
    within("#pet-tip") do
      expect(page).to have_css("h1", text: "Dinner ideas for cats and dogs")
      expect(page).to have_css(".post-gallery img", count: 1)
      expect(page).to have_css(".chat-gen-card--meal", text: "Salmon puzzle bowl")
    end
    tip = PetTip.last
    expect(tip.photos.map { |photo| photo.blob.filename.to_s }).to eq([ "Milo.png" ])
  end
end
