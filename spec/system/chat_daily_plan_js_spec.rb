# frozen_string_literal: true

require "rails_helper"

# Asking for a plan for a tagged pet shows that pet's day as a timeline, not a generic chart.
RSpec.describe "A daily plan in the Pet Tips chat", type: :system, js: true do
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

  let(:user) { create(:account, first_name: "John") }
  let(:plan) do
    { type: "daily_plan", title: "Milo's Weight Loss Day", subtitle: "Golden Retriever · 5 yrs · chicken-free",
      targets: [ { label: "Daily food", value: "2 cups" }, { label: "Exercise", value: "60 min" },
                 { label: "Goal", value: "1–2 lb / month" } ],
      schedule: [
        { time: "6:45 AM", kind: "water", title: "Fresh water", detail: "Refill the bowl before the walk." },
        { time: "7:00 AM", kind: "exercise", title: "Brisk morning walk", amount: "30 min", detail: "Steady pace, add a hill." },
        { time: "7:45 AM", kind: "meal", title: "Breakfast", amount: "1 cup salmon kibble", detail: "Slow-feeder bowl." },
        { time: "12:30 PM", kind: "play", title: "Fetch in the yard", amount: "15 min" },
        { time: "3:00 PM", kind: "treat", title: "Low-cal snack", amount: "4 green beans" },
        { time: "6:00 PM", kind: "exercise", title: "Evening walk", amount: "15 min" },
        { time: "6:30 PM", kind: "meal", title: "Dinner", amount: "1 cup salmon kibble" },
        { time: "Sunday", kind: "weigh_in", title: "Weekly weigh-in", detail: "Aim for 1–2% a week." }
      ],
      tips: [ "Measure every meal with a cup, not a scoop.", "No chicken treats: he's allergic." ] }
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
    create(:pet, name: "Milo", species: "Dog", breed: "Golden Retriever", age: 5, care_notes: "Chicken allergy",
                 pet_owner_profile: user.pet_owner_profile)
    reply = "Here's a gentle plan to help Milo trim down.\n\n<<<UI_JSON\n#{plan.to_json}\nUI_JSON>>>"
    stub_request(:post, %r{generativelanguage\.googleapis\.com}).to_return(
      status: 200, headers: { "Content-Type" => "application/json" },
      body: { candidates: [ { content: { parts: [ { text: reply } ] } } ] }.to_json
    )
    visit login_path
    fill_in "Email", with: user.email
    fill_in "Password", with: "SecurePassword123!"
    click_button "Log in"
    expect(page).to have_content("Logged in")
    click_link "Pet Tips"
  end

  it "draws the tagged pet's day as a timeline with portions, and no generic activity chart" do
    fill_in "Your question", with: "Draft me up a weight loss plan and diet for @Milo, include exercise and times."
    click_button "Ask"

    within(".chat-gen-card--plan") do
      expect(page).to have_content("Milo's Weight Loss Day")
      expect(page).to have_css(".chat-plan-target", count: 3)
      expect(page).to have_css(".chat-plan-entry", count: 8)
      expect(page).to have_css(".chat-plan-entry--meal", text: "7:45 AM")
      expect(page).to have_css(".chat-plan-entry--meal .chat-plan-entry__amount", text: "1 cup salmon kibble")
      expect(page).to have_content("No chicken treats")
    end
    expect(page).to have_no_content("Recommended Daily Activity")
    expect(page).to have_no_css(".chat-gen-card--bookings, .chat-account-card")

    # Revealed after the text, then scrolled so the card's top is in view, not past the answer.
    in_view = page.evaluate_script(<<~JS)
      (() => {
        const box = document.querySelector("[data-chatbot-target='messages']").getBoundingClientRect()
        const card = document.querySelector(".chat-gen-card--plan").getBoundingClientRect()
        const text = document.querySelector(".chat-prose").getBoundingClientRect()
        return card.top >= box.top && card.top < box.bottom && text.bottom > box.top
      })()
    JS
    expect(in_view).to be(true)
  end

  it "keeps the card out of the layout while the answer is still streaming" do
    fill_in "Your question", with: "Draft me up a weight loss plan and diet for @Milo, include exercise and times."
    click_button "Ask"

    expect(page).to have_css(".chat-visuals[hidden]", visible: :all)
    expect(page).to have_css(".chat-gen-card--plan", visible: true)
    expect(page).to have_no_css(".chat-visuals[hidden]", visible: :all)
  end
end
