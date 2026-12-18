# frozen_string_literal: true

# Steps for issue #51, browsing pet images from Pixabay. WebMock stands in for Pixabay,
# so no scenario hits the real API.

def pixabay_endpoint
  %r{\Ahttps://pixabay\.com/api/\?}
end

Given("the pet API returns 3 images for {string}") do |_breed|
  ENV["PIXABAY_API_KEY"] = "test-pixabay-key"
  stub_request(:get, pixabay_endpoint).to_return(
    status: 200,
    headers: { "Content-Type" => "application/json" },
    body: Rails.root.join("spec/fixtures/pixabay_siamese.json").read
  )
end

Given("the pet API is down") do
  ENV["PIXABAY_API_KEY"] = "test-pixabay-key"
  stub_request(:get, pixabay_endpoint).to_return(status: 503)
end

Given("the pet API returns no images for {string}") do |_breed|
  ENV["PIXABAY_API_KEY"] = "test-pixabay-key"
  stub_request(:get, pixabay_endpoint).to_return(
    status: 200,
    headers: { "Content-Type" => "application/json" },
    body: Rails.root.join("spec/fixtures/pixabay_empty.json").read
  )
end

Given("{string} owns a {string} cat named {string}") do |handle, breed, pet_name|
  email = "#{handle.downcase}@example.com"
  account = Account.find_by(email: email) || FactoryBot.create(
    :account,
    first_name: handle,
    email: email,
    password: "SecurePassword123!",
    password_confirmation: "SecurePassword123!"
  )
  owner = account.pet_owner_profile || account.create_pet_owner_profile!
  owner.pets.find_or_create_by!(name: pet_name, species: "Cat") { |pet| pet.breed = breed }
end

# Navigate via My Pets -> Pet -> "See breed photos" like a real user (AGENTS.md rule 4).
When("I search pet images for {string}") do |breed|
  within(".app-banner") { click_link "My Pets" }
  click_link "Mowgli"
  click_link "See breed photos"
  fill_in "Search breed", with: breed
  click_button "Search"
end

When("I start a pet tip from the chatbot about {string}") do |question|
  within(".app-banner") { click_link "Pet Tips" }
  fill_in "Your question", with: question
  click_button "Ask"
  click_button "Make this a pet tip post"
end

When("I select the first pet image and publish the tip") do
  choose "pet_image_choice_0"
  click_button "Publish tip"
end

Then("I should see {int} images") do |count|
  expect(page).to have_css(".pet-image-card img", count: count)
end

Then("I should see saved sample images") do
  expect(page).to have_css(".pet-image-card img", minimum: 1)
  expect(PetApiClient.sample_images.any? { |img| page.has_css?(%(img[src="#{img.url}"])) }).to be(true)
end

Then("I should see the selected pet image on the tip page") do
  expect(page).to have_css(%(#pet-tip img[src="https://cdn.pixabay.com/photo/siamese-1_640.jpg"]))
end

Before do
  PetImagesController::RATE_LIMIT_STORE.clear if defined?(PetImagesController::RATE_LIMIT_STORE)
end

After do
  ENV.delete("PIXABAY_API_KEY")
end
