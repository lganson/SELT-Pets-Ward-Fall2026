# frozen_string_literal: true

# Steps for issue #30, a sitter making an offer on a published post.

def account_named(name, owner: true, sitter: false)
  email = "#{name.downcase}@example.com"
  Account.find_by(email: email) ||
    FactoryBot.create(:account, first_name: name, email: email,
                                role_pet_owner: owner ? "1" : "0", role_caretaker: sitter ? "1" : "0")
end

def published_post_for(account, title)
  Post.find_by(title: title) || create_post_for(account, title).tap { |post| post.update!(visibility: "public") }
end

Given("I am logged in as {string} with a sitter profile") do |name|
  log_in_as(account_named(name, owner: false, sitter: true))
end

Given("I am logged in as {string} with both profiles") do |name|
  log_in_as(account_named(name, owner: true, sitter: true))
end

Given("{string} has a published post {string}") do |name, title|
  @post = published_post_for(account_named(name), title)
end

Given("I have a published post {string}") do |title|
  @post = published_post_for(@logged_in_account, title)
end

Given("I have a pending offer on {string}") do |title|
  @post = published_post_for(account_named("mowgli_mom"), title)
  FactoryBot.create(:offer, post: @post, caretaker_profile: @logged_in_account.caretaker_profile)
end

# Browse (#27) will link to published posts. Until then the sitter opens the post from its URL.
When("I send an offer with the message {string}") do |message|
  visit post_path(@post)
  fill_in "Message", with: message
  fill_in "Your price", with: "100" # issue #38: a post with no quoted price needs the sitter's price
  click_button "Send offer"
end

Then("I should see the offer under My Offers as {string}") do |status|
  click_link "My Offers"
  within("#my-offers") do
    expect(page).to have_css("li", text: /#{Regexp.escape(@post.title)}.*#{status}/m)
  end
end

When("I withdraw it") do
  click_link "My Offers"
  within("#my-offers li", text: @post.title) do
    click_button "Withdraw"
  end
end

When("I withdraw it from the post") do
  visit post_path(@post)
  within("#offer-section") do
    click_button "Withdraw"
  end
end

Then("I should not see it under My Offers") do
  click_link "My Offers"
  expect(page).to have_content("My Offers")
  expect(page).to have_no_content(@post.title)
end

When("I view my post {string}") do |title|
  click_link "My Posts"
  click_link title
end
