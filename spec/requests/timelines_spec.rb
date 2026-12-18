# frozen_string_literal: true

require "rails_helper"

# Issue #41: the owner (and the booked sitter) read what the sitter recorded and when
# (GET /posts/:post_id/timeline).
RSpec.describe "Care timeline", type: :request do
  let(:owner) { create(:account, first_name: "Mowgli") }
  let(:sitter) { create(:account, first_name: "Sam", role_pet_owner: "0", role_caretaker: "1") }
  let(:stranger) { create(:account, first_name: "Lee", role_pet_owner: "0", role_caretaker: "1") }
  let(:pet) { create(:pet, pet_owner_profile: owner.pet_owner_profile) }
  let(:booked_post) do
    create(:post, title: "Weekend care", visibility: "public", pet_owner_profile: owner.pet_owner_profile, pets: [ pet ])
  end
  let(:feed) { create(:care_task, name: "Feed", times_per_day: 2, pet: pet) }
  let!(:booking) do
    booked_post.care_tasks << feed
    create(:booking, offer: create(:offer, post: booked_post, caretaker_profile: sitter.caretaker_profile))
  end
  let(:first_day) { Time.zone.parse("#{booked_post.start_date} 08:00") }

  def record_feed(at:, note: nil)
    create(:task_execution, booking: booking, care_task: feed, performed_at: at, note: note)
  end

  def count_queries(&block)
    count = 0
    counter = ->(*, payload) { count += 1 unless %w[SCHEMA CACHE].include?(payload[:name]) }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
    count
  end

  it "redirects logged-out visitors to the login page" do
    get post_timeline_path(booked_post)

    expect(response).to redirect_to(login_path)
  end

  it "lets the owner and the booked sitter view the timeline" do
    record_feed(at: first_day, note: "Ate everything")

    [ owner, sitter ].each do |account|
      log_in_as(account)
      get post_timeline_path(booked_post)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Care timeline", "Weekend care", "Feed by Sam", "Ate everything")
    end
  end

  it "doesn't let other users view it" do
    record_feed(at: first_day, note: "Ate everything")
    log_in_as(stranger)

    get post_timeline_path(booked_post)

    expect(response).to have_http_status(:not_found)
    expect(response.body).to include("Post not found")
    expect(response.body).not_to include("Ate everything")
  end

  it "hides it from someone who can't see the post either" do
    booked_post.update!(visibility: "friends_only")
    log_in_as(stranger)

    get post_timeline_path(booked_post)

    expect(response).to have_http_status(:not_found)
    expect(response.body).to include("Post not found")
  end

  it "says Post not found when the post has no booking" do
    open_post = create(:post, visibility: "public", pet_owner_profile: owner.pet_owner_profile, pets: [ pet ])
    log_in_as(owner)

    get post_timeline_path(open_post)

    expect(response).to have_http_status(:not_found)
    expect(response.body).to include("Post not found")
  end

  it "lists records newest first, with each day's progress" do
    record_feed(at: first_day, note: "Breakfast")
    record_feed(at: first_day + 10.hours, note: "Dinner")
    record_feed(at: first_day + 1.day, note: "Next morning")
    log_in_as(owner)

    get post_timeline_path(booked_post)

    body = response.body
    expect(body.index("Next morning")).to be < body.index("Dinner")
    expect(body.index("Dinner")).to be < body.index("Breakfast")
    expect(body).to include("Feed 2 of 2 done on #{first_day.strftime('%b %-d')}",
                            "Feed 1 of 2 done on #{(first_day + 1.day).strftime('%b %-d')}")
  end

  it "says so when nothing has been recorded yet" do
    log_in_as(owner)

    get post_timeline_path(booked_post)

    expect(response.body).to include("No care has been recorded yet")
  end

  it "makes the same number of queries for one record or many" do
    log_in_as(owner)
    record_feed(at: first_day)
    queries_with_one = count_queries { get post_timeline_path(booked_post) }

    record_feed(at: first_day + 1.hour)
    [ 1.day, 2.days ].each { |later| 2.times { |i| record_feed(at: first_day + later + i.hours) } }
    queries_with_many = count_queries { get post_timeline_path(booked_post) }

    expect(queries_with_many).to eq(queries_with_one)
  end

  it "is linked from the booked post for the owner and the sitter, but not for others" do
    [ owner, sitter ].each do |account|
      log_in_as(account)
      get post_path(booked_post)

      expect(response.body).to include("View timeline", post_timeline_path(booked_post))
    end

    log_in_as(stranger)
    get post_path(booked_post)

    expect(response.body).not_to include("View timeline")
  end
end
