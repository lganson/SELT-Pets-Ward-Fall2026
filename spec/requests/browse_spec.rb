# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Browse", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:viewer) { create(:account) }
  let(:owner) { create(:account) }
  let(:profile) { owner.pet_owner_profile }
  let(:pet) { create(:pet, pet_owner_profile: profile) }

  describe "GET /browse" do
    it "redirects unauthenticated users to login" do
      get "/browse"
      expect(response).to redirect_to(login_path)
    end

    context "when logged in" do
      before { log_in_as(viewer) }

      it "renders the browse page with open posts" do
        travel_to Date.parse("2026-12-15") do
          create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                        title: "Holiday care", start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-22"))

          get "/browse"
          expect(response).to have_http_status(:ok)
          expect(response.body).to include("Holiday care")
        end
      end

      it "paginates at 20 posts" do
        travel_to Date.parse("2026-12-15") do
          25.times do |i|
            create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                          title: "Care request #{i + 1}", start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-22"),
                          created_at: (25 - i).minutes.ago)
          end

          get "/browse"
          expect(response).to have_http_status(:ok)
          expect(response.body).to include("Care request 25")
          expect(response.body).to include("Care request 6")
          expect(response.body).not_to include("Care request 5")
        end
      end

      it "searches open posts by keyword and shows empty message when none match" do
        travel_to Date.parse("2026-12-15") do
          cat_pet = create(:pet, pet_owner_profile: profile, name: "Mowgli")
          create(:post, pet_owner_profile: profile, pets: [ cat_pet ], visibility: "public",
                        title: "Cat sitting for Mowgli", start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-22"))
          create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                        title: "Dog walking downtown", start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-22"))

          get "/browse", params: { q: "cat" }
          expect(response).to have_http_status(:ok)
          expect(response.body).to include("Cat sitting for Mowgli")
          expect(response.body).not_to include("Dog walking downtown")
          expect(response.body).to include(">Clear</a>")

          get "/browse", params: { q: "parrot" }
          expect(response).to have_http_status(:ok)
          expect(response.body).to include("No care requests match parrot")

          get browse_path
          expect(response).to have_http_status(:ok)
          expect(response.body).to include("Cat sitting for Mowgli", "Dog walking downtown")
          expect(response.body).not_to include(">Clear</a>")
        end
      end

      it "filters open posts by service, place, dates, and max price inside a turbo frame" do
        travel_to Date.parse("2026-12-15") do
          create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                        title: "Weekend walks", service_type: "walking", place: "owner_home",
                        start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-21"),
                        quoted_price: "60", price_unit: "total")
          create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                        title: "Holiday boarding", service_type: "boarding", place: "boarding_site",
                        place_name: "Happy Paws", place_address: "123 Main St",
                        start_date: Date.parse("2026-12-24"), end_date: Date.parse("2026-12-28"),
                        quoted_price: "300", price_unit: "total")
          create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                        title: "Cat sitting", service_type: "sitting", place: "sitter_home",
                        start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-22"),
                        quoted_price: "120", price_unit: "total")

          get "/browse", params: { service_type: "walking" }
          expect(response).to have_http_status(:ok)
          expect(response.body).to include('<turbo-frame id="browse_results"')
          expect(response.body).to include("Weekend walks")
          expect(response.body).not_to include("Holiday boarding")
          expect(response.body).not_to include("Cat sitting")

          get "/browse", params: { start_date: "2026-12-20", end_date: "2026-12-22", max_price: "150" }
          expect(response).to have_http_status(:ok)
          expect(response.body).to include("Weekend walks", "Cat sitting")
          expect(response.body).not_to include("Holiday boarding")

          get "/browse", params: { q: "Cat", place: "sitter_home" }
          expect(response).to have_http_status(:ok)
          expect(response.body).to include("Cat sitting")
          expect(response.body).not_to include("Weekend walks")

          get "/browse", params: { service_type: "grooming" }
          expect(response).to have_http_status(:ok)
          expect(response.body).to include("No care requests match these filters")
          expect(response.body).to include("Clear filters")
        end
      end

      it "doesn't break when a total or the max price is too big for an integer" do
        travel_to Date.parse("2026-12-15") do
          create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public", title: "Pricey stay",
                        start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-24"),
                        quoted_price: "5000000", price_unit: "per_day")

          get "/browse", params: { max_price: "100" }
          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include("Pricey stay")

          get "/browse", params: { max_price: "9" * 40 }
          expect(response).to have_http_status(:ok)
          expect(response.body).to include("Pricey stay")
        end
      end

      it "shows the true total count and loads remaining pages via Turbo Frame" do
        travel_to Date.parse("2026-12-15") do
          25.times do |i|
            create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                          title: "Care request #{i + 1}", start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-22"),
                          created_at: (25 - i).minutes.ago)
          end

          get "/browse"
          expect(response).to have_http_status(:ok)
          expect(response.body).to include("25 requests")
          expect(response.body).to include('id="browse_page_2"')

          get "/browse", params: { page: 2 }, headers: { "Turbo-Frame" => "browse_page_2" }
          expect(response).to have_http_status(:ok)
          expect(response.body).to include("Care request 5")
          expect(response.body).to include("Care request 1")
          expect(response.body).not_to include('id="browse_page_3"')
        end
      end
    end
  end
end
