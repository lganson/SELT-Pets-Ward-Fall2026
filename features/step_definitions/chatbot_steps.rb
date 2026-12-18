# frozen_string_literal: true

# Steps for issue #44, asking the Pet Tips chatbot. WebMock stands in for Gemini, so no
# scenario reaches the real API: https://github.com/bblimke/webmock#stubbing
# Reuses "I am logged in as" (login_steps.rb) and "I should see {string}" (sign_up_steps.rb).

def gemini_endpoint
  %r{\Ahttps://generativelanguage\.googleapis\.com/v1beta/models/[^/]+:generateContent\z}
end

Given("the chatbot will answer {string}") do |answer|
  ENV["GEMINI_API_KEY"] = "test-key"
  stub_request(:post, gemini_endpoint).to_return(
    status: 200, headers: { "Content-Type" => "application/json" },
    body: { candidates: [ { content: { parts: [ { text: answer } ] } } ] }.to_json
  )
end

Given("the chatbot service is down") do
  ENV["GEMINI_API_KEY"] = "test-key"
  stub_request(:post, gemini_endpoint).to_return(status: 503)
end

# The user opens Pet Tips from the banner, like a real user (AGENTS.md rule 4).
When("I ask the chatbot {string}") do |question|
  within(".app-banner") { click_link "Pet Tips" }
  fill_in "Your question", with: question
  click_button "Ask"
end

When("I ask the chatbot an empty question") do
  step 'I ask the chatbot ""'
end

Then("I should see a saved tip instead") do
  saved = YAML.load_file(Rails.root.join("config/pet_tips.yml"))
  expect(saved.any? { |tip| page.has_content?(tip, wait: 0) }).to be(true)
end

# Liam's review on !58: each scenario starts with a fresh rate limit count.
Before do
  ChatbotsController::RATE_LIMIT_STORE.clear
end

After do
  ENV.delete("GEMINI_API_KEY")
end
