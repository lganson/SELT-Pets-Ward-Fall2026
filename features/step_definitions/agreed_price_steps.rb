# frozen_string_literal: true

# Steps for issue #38, the agreed price recorded when an offer is accepted.

# Logs in as the sitter, opens the post from Browse and sends an offer, then logs out.
# With no amount the "Your price" field keeps the quoted total it was prefilled with.
def send_offer_as(name, amount = nil)
  log_in_as(account_named(name, owner: false, sitter: true))
  click_link "Browse"
  click_link @post.title
  fill_in "Your price", with: amount if amount
  click_button "Send offer"
  expect(page).to have_content("Offer sent")
  @offer_sitter = name
  Capybara.reset_session!
end

Given("{string} has a published post {string} quoted at {int} dollars total") do |name, title, amount|
  @post = published_post_for(account_named(name), title)
  @post.update!(quoted_price: amount.to_s, price_unit: "total")
end

Given("{string} offers to do it at the quoted price") do |name|
  send_offer_as(name)
end

Given("{string} offers to do it for {int} dollars") do |name, amount|
  send_offer_as(name, amount)
end

When("I accept their offer") do
  click_link "My Posts"
  click_link @post.title
  within(offer_item(@offer_sitter)) { click_button "Accept" }
end

Then("the booking should show {string}") do |text|
  expect(page).to have_content(text)
end
