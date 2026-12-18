# frozen_string_literal: true

require "rails_helper"

# Issue #193 / #195: Light and dark mode appearance switch on /account Preferences.
RSpec.describe "Light and dark mode toggle interactive JS", type: :system, js: true do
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

  let(:user) { create(:account, first_name: "Ava") }

  before do
    visit login_path
    page.execute_script("window.localStorage.removeItem('petsward-theme')")
    fill_in "Email", with: user.email
    fill_in "Password", with: "SecurePassword123!"
    click_button "Log in"
    expect(page).to have_content("Preferences")
  end

  it "switches between light and dark mode and persists the choice across reloads" do
    switch = find("button[role='switch'][data-theme-target='button']")
    initial_dark = switch["aria-checked"] == "true"
    first_theme = initial_dark ? "light" : "dark"
    first_label = first_theme == "dark" ? "Dark mode" : "Light mode"
    second_theme = first_theme == "dark" ? "light" : "dark"
    second_label = second_theme == "dark" ? "Dark mode" : "Light mode"

    switch.click
    expect(page).to have_content(first_label)
    expect(page.evaluate_script("document.documentElement.dataset.theme")).to eq(first_theme)
    expect(page.evaluate_script("window.localStorage.getItem('petsward-theme')")).to eq(first_theme)

    page.refresh
    expect(page).to have_content(first_label)
    expect(page.evaluate_script("document.documentElement.dataset.theme")).to eq(first_theme)

    find("button[role='switch'][data-theme-target='button']").click
    expect(page).to have_content(second_label)
    expect(page.evaluate_script("document.documentElement.dataset.theme")).to eq(second_theme)
    expect(page.evaluate_script("window.localStorage.getItem('petsward-theme')")).to eq(second_theme)
  end
end
