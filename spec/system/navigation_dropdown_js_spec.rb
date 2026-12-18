# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Navigation dropdown interactive JS", type: :system, js: true do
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

  let(:user) { create(:account, first_name: "Jane", role_pet_owner: "1", role_caretaker: "1") }

  before do
    visit login_path
    fill_in "Email", with: user.email
    fill_in "Password", with: "SecurePassword123!"
    click_button "Log in"
    expect(page).to have_content("Logged in")
  end

  it "reveals owner menu items on hover" do
    owner_toggle = find("button", text: "Owner Hub")
    owner_toggle.hover

    expect(page).to have_link("My Pets", visible: true)
    expect(page).to have_link("My Posts", visible: true)
  end

  it "closes the current dropdown when hovering over a different dropdown" do
    find("button", text: "Owner Hub").hover
    expect(page).to have_link("My Pets", visible: true)

    find("button", text: "Sitter Hub").hover
    expect(page).to have_link("My Offers", visible: true)
    expect(page).to have_link("My Schedule", visible: true)

    # Owner Hub items should close
    expect(page).not_to have_link("My Pets", visible: true)
  end

  it "toggles open state on click and closes on click outside" do
    owner_toggle = find("button", text: "Owner Hub")
    owner_toggle.click

    dropdown = owner_toggle.ancestor(".nav-dropdown")
    expect(dropdown[:class]).to include("is-open")
    expect(owner_toggle["aria-expanded"]).to eq("true")
    expect(page).to have_link("My Pets", visible: true)

    # Clicking outside closes it
    find(".banner-brand a").click
    expect(dropdown[:class]).not_to include("is-open")
  end

  it "navigates to the selected destination when clicking an item inside the dropdown" do
    find("button", text: "Owner Hub").hover
    click_link "My Pets"

    expect(page).to have_current_path(pets_path)
    expect(page).to have_content("My Pets")
  end

  it "closes a clicked dropdown when hovering a different dropdown" do
    find("button", text: "Owner Hub").click
    expect(page).to have_link("My Pets", visible: true)

    find("button", text: "Sitter Hub").hover
    expect(page).to have_link("My Offers", visible: true)
    expect(page).not_to have_link("My Pets", visible: true)
  end

  it "hides a clicked dropdown when Escape is pressed" do
    owner_toggle = find("button", text: "Owner Hub")
    owner_toggle.click
    expect(page).to have_link("My Pets", visible: true)

    find(".banner-brand a").hover
    owner_toggle.send_keys(:escape)
    expect(page).not_to have_link("My Pets", visible: true)
  end
end
