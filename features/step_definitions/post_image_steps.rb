# frozen_string_literal: true

# Issue #50: steps for adding an image to a post.
# The "I am editing {string}" step (manage_post_steps.rb) has already opened Edit Post.

# Small sample files live in spec/fixtures/files, the folder Rails uses for file_fixture:
# https://api.rubyonrails.org/classes/ActiveSupport/Testing/FileFixtures.html
def post_image_fixture(name)
  Rails.root.join("spec/fixtures/files", name).to_s
end

# attach_file picks a file input by its label, like a user choosing a file:
# https://rubydoc.info/github/teamcapybara/capybara/master/Capybara/Node/Actions#attach_file-instance_method
When("I attach the photo {string}") do |name|
  attach_file "Photo", post_image_fixture(name)
end

# A 12 MB file is too big to keep in the repo, so it is written to tmp/ during the test.
# It starts with the JPEG magic bytes (FF D8 FF) so it is still detected as a JPEG and only its size is wrong:
# https://en.wikipedia.org/wiki/List_of_file_signatures
When("I attach a 12 MB photo") do
  path = Rails.root.join("tmp/large_photo.jpg")
  File.binwrite(path, "\xFF\xD8\xFF\xE0".b + ("\0" * 12.megabytes))
  attach_file "Photo", path.to_s
end

When("I save the post") do
  click_button "Update Post"
end

# Active Storage URLs end with the file's name, e.g. /rails/active_storage/blobs/redirect/.../mowgli.jpg:
# https://guides.rubyonrails.org/active_storage_overview.html#serving-files
Then("I should see the photo {string} on the post") do |name|
  # Saving goes back to My Posts, so open the post like a user would.
  click_link @post.title
  expect(page).to have_css("img.post-photo[src$='#{name}']")
end
