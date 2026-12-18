# frozen_string_literal: true

When("I comment {string} on {string}") do |comment_text, post_title|
  @comment_text = comment_text
  within(".app-banner") { click_link "Browse" }
  click_link post_title

  within("#comments-section") do
    fill_in "Comment", with: comment_text
    click_button "Comment"
  end
end

When("I submit an empty comment on {string}") do |post_title|
  step %(I comment "" on "#{post_title}")
end

Then("I should see my comment with my name and the time") do
  within("#comments-section") do
    expect(page).to have_content(@comment_text)
    expect(page).to have_content(@logged_in_account.name)
    comment = Comment.find_by!(body: @comment_text)
    expect(page).to have_content(comment.created_at.strftime("%b %-d, %Y"))
  end
end

Given("I commented {string} on {string}") do |comment_text, post_title|
  step %(I comment "#{comment_text}" on "#{post_title}")
end

When("I delete my comment") do
  within("#post-comments") do
    click_button "Delete"
  end
end

# Issue #36: Comment restriction steps
Given("{string} allows comments from friends only") do |post_title|
  @post = Post.find_by!(title: post_title)
  @post.update!(comment_permission: "friends_only")
end

Given("{string} has comments turned off") do |post_title|
  @post = Post.find_by!(title: post_title)
  @post.update!(comment_permission: "off")
end

Given("I am logged in as {string}, their friend") do |name|
  step %(I am logged in as "#{name}")
  owner = (@post || Post.order(:id).last).pet_owner_profile.account
  FactoryBot.create(:friendship, :accepted, requester: owner, addressee: @logged_in_account)
end

Given("I am logged in as {string}, not their friend") do |name|
  step %(I am logged in as "#{name}")
end

When("I view {string}") do |post_title|
  within(".app-banner") { click_link "Browse" }
  click_link post_title
end

Then("I should see the comment box") do
  within("#comments-section") do
    expect(page).to have_field("Comment")
    expect(page).to have_button("Comment")
  end
end
