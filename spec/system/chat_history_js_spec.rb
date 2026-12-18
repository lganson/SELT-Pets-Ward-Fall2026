# frozen_string_literal: true

require "rails_helper"

# The Pet Tips sidebar: ChatGPT-style titles that appear on their own, rename, and a
# confirmation dialog before a chat is deleted.
RSpec.describe "Pet Tips chat history", type: :system, js: true do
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

  around do |example|
    old_key = ENV.fetch("GEMINI_API_KEY", nil)
    old_adapter = ActiveJob::Base.queue_adapter
    ENV["GEMINI_API_KEY"] = "test-key"
    # Run the title job right away so the sidebar's polling sees it finish.
    ActiveJob::Base.queue_adapter = :inline
    example.run
  ensure
    ActiveJob::Base.queue_adapter = old_adapter
    old_key.nil? ? ENV.delete("GEMINI_API_KEY") : ENV["GEMINI_API_KEY"] = old_key
  end

  before do
    ChatbotsController::RATE_LIMIT_STORE.clear
    ChatThreadsController::RATE_LIMIT_STORE.clear
    stub_request(:post, %r{generativelanguage\.googleapis\.com}).to_return do |request|
      system = JSON.parse(request.body).dig("systemInstruction", "parts", 0, "text").to_s
      text = system.start_with?("Generate a short, natural") ? "Dinner Ideas for a Picky Cat" : "Try warm wet food."
      { status: 200, headers: { "Content-Type" => "application/json" },
        body: { candidates: [ { content: { parts: [ { text: text } ] } } ] }.to_json }
    end

    visit login_path
    fill_in "Email", with: user.email
    fill_in "Password", with: "SecurePassword123!"
    click_button "Log in"
    expect(page).to have_content("Logged in")
    click_link "Pet Tips"
  end

  def ask(question)
    fill_in "Your question", with: question
    click_button "Ask"
    expect(page).to have_content("Try warm wet food.")
  end

  it "names a new chat once the title is ready, without a reload, and keeps it" do
    ask("My cat is so picky, what can I make her for dinner?")

    within(".chat-rail") { expect(page).to have_css(".chat-rail__history-btn", text: "Dinner Ideas for a Picky Cat") }
    expect(user.chat_threads.first).to have_attributes(title: "Dinner Ideas for a Picky Cat", title_source: "generated")

    visit current_path
    within(".chat-rail") { expect(page).to have_css(".chat-rail__history-btn", text: "Dinner Ideas for a Picky Cat") }
  end

  it "renames a chat and never lets a generated title replace it" do
    ask("My cat is so picky, what can I make her for dinner?")
    within(".chat-rail") { expect(page).to have_css(".chat-rail__history-btn", text: "Dinner Ideas for a Picky Cat") }

    row = find(".chat-rail__history-row", text: "Dinner Ideas for a Picky Cat")
    row.hover
    row.find("button[aria-label='Rename chat: Dinner Ideas for a Picky Cat']").click
    field = find(".chat-rail__rename-input")
    expect(field.value).to eq("Dinner Ideas for a Picky Cat")
    field.fill_in(with: "Mochi's menu")
    field.send_keys(:enter)

    within(".chat-rail") { expect(page).to have_css(".chat-rail__history-btn", text: "Mochi's menu") }
    expect(user.chat_threads.first.reload).to have_attributes(title: "Mochi's menu", title_source: "manual")
  end

  it "asks before deleting a chat, in a dialog that names it" do
    ask("My cat is so picky, what can I make her for dinner?")
    row = find(".chat-rail__history-row", text: "Dinner Ideas for a Picky Cat")

    row.hover
    row.find("button[aria-label='Delete chat: Dinner Ideas for a Picky Cat']").click
    within("dialog[open]") do
      expect(page).to have_content("Delete chat?")
      expect(page).to have_content("This will permanently delete Dinner Ideas for a Picky Cat. This can't be undone.")
      click_button "Cancel"
    end
    expect(page).to have_no_css("dialog[open]")
    expect(page).to have_css(".chat-rail__history-row", text: "Dinner Ideas for a Picky Cat")

    row.hover
    row.find("button[aria-label='Delete chat: Dinner Ideas for a Picky Cat']").click
    within("dialog[open]") { click_button "Delete chat" }

    expect(page).to have_no_css(".chat-rail__history-row")
    expect(user.chat_threads.count).to eq(0)
  end
end
