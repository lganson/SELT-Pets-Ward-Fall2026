# frozen_string_literal: true

require "rails_helper"

# Verifies the custom HIG calendar popover opens and picks dates inside the Browse search pill.
RSpec.describe "Browse date picker interactive JS", type: :system, js: true do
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
    fill_in "Email", with: user.email
    fill_in "Password", with: "SecurePassword123!"
    click_button "Log in"
    within(".app-banner") { click_link "Browse" }
    expect(page).to have_css(".browse-pill")
  end

  it "opens the custom calendar popover from the single date button, picks a date, and switches between From and To" do
    from_wrap = find(".browse-pill__date-wrap:first-of-type")
    to_wrap = find(".browse-pill__date-wrap:last-of-type")
    from_btn = from_wrap.find(".browse-pill__date-btn")
    to_btn = to_wrap.find(".browse-pill__date-btn")

    expect(from_btn.text).to eq("mm/dd/yyyy")

    from_btn.click
    expect(from_wrap[:class]).to include("is-open")
    expect(from_btn["aria-expanded"]).to eq("true")
    expect(from_wrap).to have_css(".hig-calendar", visible: true)

    from_wrap.find(".hig-calendar__action", text: "Today").click
    expect(from_wrap[:class]).not_to include("is-open")
    expect(from_btn["aria-expanded"]).to eq("false")
    expect(from_btn.text).to match(%r{\A\d{2}/\d{2}/\d{4}\z})
    expect(from_wrap.find("input[name='start_date']", visible: :all).value).to match(/\A\d{4}-\d{2}-\d{2}\z/)

    to_btn.click
    expect(to_wrap[:class]).to include("is-open")
    expect(to_wrap).to have_css(".hig-calendar", visible: true)
    expect(from_wrap[:class]).not_to include("is-open")
  end
end
