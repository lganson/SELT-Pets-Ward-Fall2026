# frozen_string_literal: true

require "rails_helper"

# A pet tagged in the Pet Tips input (@Luna) shows in green, in the input and in the sent message.
RSpec.describe "Pet mentions in the Pet Tips chat", type: :system, js: true do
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

  before do
    ChatbotsController::RATE_LIMIT_STORE.clear
    create(:pet, name: "Luna", species: "Cat", pet_owner_profile: user.pet_owner_profile)
    stub_request(:post, %r{generativelanguage\.googleapis\.com}).to_return(
      status: 200, headers: { "Content-Type" => "application/json" },
      body: { candidates: [ { content: { parts: [ { text: "Offer Luna wet food." } ] } } ] }.to_json
    )
    visit login_path
    fill_in "Email", with: user.email
    fill_in "Password", with: "SecurePassword123!"
    click_button "Log in"
    expect(page).to have_content("Logged in")
    click_link "Pet Tips"
  end

  it "colors a tagged pet like the pet icon, but not other @words" do
    fill_in "Your question", with: "What should @Luna and @Rex eat?"

    mirror = find(".chat-input-field__mirror", visible: :all)
    expect(mirror).to have_css(".chat-mention", text: "@Luna", count: 1)
    expect(mirror.text).to include("What should @Luna and @Rex eat?")
    green = page.evaluate_script(<<~JS)
      [getComputedStyle(document.querySelector(".chat-mention")).color,
       getComputedStyle(document.querySelector(".chat-attach-menu__icon--pet")).color]
    JS
    expect(green.first).to eq(green.last)
    # The textarea's own text is transparent; the mirror under it shows the words.
    expect(page.evaluate_script("getComputedStyle(document.querySelector('.chat-bar__input')).color")).to eq("rgba(0, 0, 0, 0)")

    click_button "Ask"
    expect(page).to have_css(".chat-user-pill .chat-mention", text: "@Luna")
  end
end
