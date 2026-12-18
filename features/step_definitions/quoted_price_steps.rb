# frozen_string_literal: true

# Steps for issue #37, a quoted price on a post.

Given("I have a post {string} from {string} to {string}") do |title, start_date, end_date|
  @post = create_post_for(@logged_in_account, title)
  @post.update!(start_date: Date.parse(start_date), end_date: Date.parse(end_date))
end

def set_quoted_price(title, amount, unit = nil)
  click_link "My Posts"
  click_link title
  click_link "Edit post"
  fill_in "Quoted price", with: amount
  select unit, from: "Price is" if unit
  click_button "Update Post"
end

When("I set the quoted price of {string} to {int} dollars total") do |title, amount|
  set_quoted_price(title, amount, "Total")
end

When("I set the quoted price of {string} to {int} dollars per day") do |title, amount|
  set_quoted_price(title, amount, "Per day")
end

When("I create a post {string} from {string} to {string} quoting {int} dollars per day") do |title, start_date, end_date, amount|
  click_link "My Posts"
  click_link "New post"
  fill_in "Title", with: title
  check "Mowgli"
  fill_in "Start date", with: start_date
  fill_in "End date", with: end_date
  select "Sitting", from: "Service type"
  select "Owner's home", from: "Place"
  fill_in "Quoted price", with: amount
  select "Per day", from: "Price is"
  click_button "Create Post"
  @post = Post.find_by!(title: title)
end

When("I set the quoted price of {string} to {int} dollars") do |title, amount|
  set_quoted_price(title, amount)
end
