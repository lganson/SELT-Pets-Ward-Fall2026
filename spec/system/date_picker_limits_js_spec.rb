# frozen_string_literal: true

require "rails_helper"

# The Browse calendar greys out days you can't pick: anything before today, and for the To date,
# anything before the From date.
RSpec.describe "Browse date picker limits", type: :system, js: true do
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
  let(:from_wrap) { find(".browse-pill__date-wrap", match: :first) }
  let(:to_wrap) { all(".browse-pill__date-wrap").last }

  before do
    visit login_path
    fill_in "Email", with: user.email
    fill_in "Password", with: "SecurePassword123!"
    click_button "Log in"
    within(".app-banner") { click_link "Browse" }
    expect(page).to have_css(".browse-pill")
  end

  # "Today" is the browser's own date, which is what the calendar uses.
  def browser_today
    Date.parse(page.evaluate_script(
      "(() => { const d = new Date(); return `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}` })()"
    ))
  end

  # Pages forward until the day is in the open calendar, then returns its button.
  def day_button(wrap, date)
    selector = ".hig-calendar__day[data-iso='#{date.iso8601}']"
    wrap.find(".hig-calendar", visible: true)
    4.times do
      return wrap.find(selector) if wrap.has_css?(selector, wait: 0)

      wrap.find("button[aria-label='Next month']").click
    end
    wrap.find(selector)
  end

  # Every day shown before the limit is disabled; the limit and every day after it can be picked.
  def expect_only_days_before_disabled(wrap, limit)
    wrap.find(".hig-calendar", visible: true)
    days = wrap.all(".hig-calendar__day").map { |button| [ Date.parse(button["data-iso"]), button.disabled? ] }
    expect(days.select { |date, _| date < limit }.map(&:last)).to all(be true)
    expect(days.select { |date, _| date >= limit }.map(&:last)).to all(be false)
  end

  it "greys out days before today and won't page back to earlier months" do
    today = browser_today
    from_wrap.find(".browse-pill__date-btn").click

    expect(from_wrap.find("button[aria-label='Previous month']")).to be_disabled
    expect_only_days_before_disabled(from_wrap, today)
  end

  it "won't let the To date go before the From date, and clears it if From moves past it" do
    today = browser_today
    from_wrap.find(".browse-pill__date-btn").click
    day_button(from_wrap, today + 6).click

    to_wrap.find(".browse-pill__date-btn").click
    expect_only_days_before_disabled(to_wrap, today + 6)
    expect(to_wrap.find(".hig-calendar__action", text: "Today")).to be_disabled
    day_button(to_wrap, today + 8).click
    expect(to_wrap.find("input[name='end_date']", visible: :all).value).to eq((today + 8).iso8601)

    from_wrap.find(".browse-pill__date-btn").click
    day_button(from_wrap, today + 10).click
    expect(to_wrap.find("input[name='end_date']", visible: :all).value).to eq("")
    expect(to_wrap.find(".browse-pill__date-btn").text).to eq("mm/dd/yyyy")
  end
end
