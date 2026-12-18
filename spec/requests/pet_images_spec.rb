# frozen_string_literal: true

require "rails_helper"

# Issue #51: Pet image search (GET /pet_images).
# PetApiClient is the seam, so these specs stub it instead of hitting Pixabay.
RSpec.describe "PetImages", type: :request do
  let(:account) { create(:account) }

  def build_image(url:, alt: "siamese, cat", photographer: "cat_photographer", page_url: "https://pixabay.com/photos/1/")
    PetApiClient::Image.new(url: url, alt: alt, photographer: photographer, page_url: page_url)
  end

  def build_result(images:, live: true, provider: "Pixabay", query: "Siamese")
    PetApiClient::Result.new(images: images, live: live, provider: provider, query: query)
  end

  it "redirects logged-out visitors to the login page" do
    get pet_images_path
    expect(response).to redirect_to(login_path)
  end

  describe "when logged in" do
    before do
      PetImagesController::RATE_LIMIT_STORE.clear
      log_in_as(account)
    end

    it "renders the search form without calling the API when no query is given" do
      allow(PetApiClient).to receive(:search)

      get pet_images_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Search pet images by breed")
      expect(PetApiClient).not_to have_received(:search)
    end

    it "renders live breed images with provider attribution" do
      images = [ build_image(url: "https://cdn.pixabay.com/photo/siamese-1_640.jpg") ]
      allow(PetApiClient).to receive(:search).with("Siamese").and_return(build_result(images: images))

      get pet_images_path, params: { q: "Siamese" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Images from Pixabay")
      expect(response.body).to include("https://cdn.pixabay.com/photo/siamese-1_640.jpg")
    end

    it "renders fallback sample images when the API is unavailable" do
      images = [ build_image(url: "/sample_pets/sample_cat.svg", alt: "Sample cat") ]
      allow(PetApiClient).to receive(:search).with("Siamese").and_return(build_result(images: images, live: false))

      get pet_images_path, params: { q: "Siamese" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Live images are unavailable right now")
      expect(response.body).to include("/sample_pets/sample_cat.svg")
    end

    it "renders an empty state when no images are found for a breed" do
      allow(PetApiClient).to receive(:search).with("Dragon")
                                             .and_return(build_result(images: [], live: true, query: "Dragon"))

      get pet_images_path, params: { q: "Dragon" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("No images found for Dragon")
    end

    it "limits each user to 10 searches a minute" do
      images = [ build_image(url: "https://cdn.pixabay.com/photo/siamese-1_640.jpg") ]
      allow(PetApiClient).to receive(:search).and_return(build_result(images: images))

      10.times { get pet_images_path, params: { q: "Siamese" } }
      expect(response).to have_http_status(:ok)

      get pet_images_path, params: { q: "Siamese" }
      expect(response).to have_http_status(:too_many_requests)
      expect(response.body).to include("Too many image searches. Please try again in a minute.")
      expect(PetApiClient).to have_received(:search).exactly(10).times
    end
  end
end
