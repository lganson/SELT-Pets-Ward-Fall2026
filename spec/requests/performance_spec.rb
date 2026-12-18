# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Performance", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:viewer) { create(:account) }
  let(:owner) { create(:account) }
  let(:profile) { owner.pet_owner_profile }
  let(:pet) { create(:pet, pet_owner_profile: profile) }

  def count_queries(&block)
    count = 0
    counter = ->(*, payload) {
      count += 1 unless %w[SCHEMA CACHE].include?(payload[:name])
    }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
    count
  end

  before do
    log_in_as(viewer)
  end

  describe "GET /browse query count (N+1 check)" do
    it "Browse makes a fixed number of queries" do
      travel_to Date.parse("2026-12-15") do
        2.times do |i|
          create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                        title: "Post #{i + 1}", start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-22"))
        end

        queries_with_2 = count_queries { get "/browse" }
        expect(response).to have_http_status(:ok)

        10.times do |i|
          create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                        title: "Extra Post #{i + 1}", start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-22"))
        end

        queries_with_12 = count_queries { get "/browse" }
        expect(response).to have_http_status(:ok)

        expect(queries_with_12).to eq(queries_with_2)
      end
    end
  end

  describe "Response times with 25 posts" do
    before do
      travel_to Date.parse("2026-12-15") do
        25.times do |i|
          create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                        title: "Care Request #{i + 1}", start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-22"),
                        created_at: (25 - i).minutes.ago)
        end
      end
    end

    it "Browse responds in under 500 ms with 25 posts" do
      start_time = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      get "/browse"
      elapsed_ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - start_time) * 1000

      expect(response).to have_http_status(:ok)
      expect(elapsed_ms).to be < 500
    end

    it "My Posts responds in under 500 ms with 25 posts" do
      log_in_as(owner)
      start_time = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      get "/posts"
      elapsed_ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - start_time) * 1000

      expect(response).to have_http_status(:ok)
      expect(elapsed_ms).to be < 500
    end

    it "My Pets responds in under 500 ms with 25 posts" do
      log_in_as(owner)
      start_time = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      get "/pets"
      elapsed_ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - start_time) * 1000

      expect(response).to have_http_status(:ok)
      expect(elapsed_ms).to be < 500
    end

    it "My Bookings responds in under 500 ms" do
      log_in_as(owner)
      start_time = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      get "/bookings"
      elapsed_ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - start_time) * 1000

      expect(response).to have_http_status(:ok)
      expect(elapsed_ms).to be < 500
    end
  end
end
