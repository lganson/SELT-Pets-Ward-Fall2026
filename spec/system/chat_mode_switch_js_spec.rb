# frozen_string_literal: true

require "rails_helper"

# The Chat / Feed switcher: the selection bubble slides to the picked tab and the content swipes over.
RSpec.describe "Pet Tips Chat / Feed switcher", type: :system, js: true do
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
    create(:pet_tip, title: "Brush your dog every week")
    visit login_path
    fill_in "Email", with: user.email
    fill_in "Password", with: "SecurePassword123!"
    click_button "Log in"
    expect(page).to have_content("Logged in")
    click_link "Pet Tips"
  end

  # Where the bubble sits and how wide it is, next to the tab it should be under.
  def bubble_under(mode)
    page.evaluate_script(<<~JS)
      (() => {
        const bubble = document.querySelector(".chat-mode-tabs__indicator").getBoundingClientRect()
        const tab = document.querySelector('.chat-mode-tab[data-mode="#{mode}"]').getBoundingClientRect()
        return Math.abs(bubble.left - tab.left) < 1.5 && Math.abs(bubble.width - tab.width) < 1.5
      })()
    JS
  end

  it "slides the bubble to the picked tab and swipes the content over" do
    expect(page).to have_css(".chat-mode-tabs.has-indicator")
    expect(bubble_under("chat")).to be(true)

    find('.chat-mode-tab[data-mode="feed"]').click
    expect(page).to have_css(".chat-feed", text: "Brush your dog every week", visible: true)
    expect(page).to have_no_css(".chat-stage-col", visible: true)
    sleep 0.5
    expect(bubble_under("feed")).to be(true)

    find('.chat-mode-tab[data-mode="chat"]').click
    expect(page).to have_css(".chat-stage-col", visible: true)
    sleep 0.5
    expect(bubble_under("chat")).to be(true)
  end

  it "ends on the last tab clicked when switching quickly" do
    expect(page).to have_css(".chat-mode-tabs.has-indicator")
    page.execute_script(<<~JS)
      document.querySelector('.chat-mode-tab[data-mode="feed"]').click()
      setTimeout(() => document.querySelector('.chat-mode-tab[data-mode="chat"]').click(), 60)
    JS

    sleep 0.8
    expect(page).to have_css(".chat-stage-col", visible: true)
    expect(page).to have_no_css(".chat-page--feed")
    expect(bubble_under("chat")).to be(true)
  end
end
