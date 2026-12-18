# frozen_string_literal: true

require "rails_helper"

# Issue #40: the booked sitter marks a care task as done (POST /bookings/:booking_id/task_executions)
# from the booked post's Care Routine.
RSpec.describe "Task executions", type: :request do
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

  def mark_feed_done(note: "Ate everything")
    post booking_task_executions_path(booking), params: { task_execution: { care_task_id: feed.id, note: note } }
  end

  it "redirects logged-out visitors to the login page" do
    mark_feed_done

    expect(response).to redirect_to(login_path)
    expect(TaskExecution.count).to eq(0)
  end

  describe "as the booked sitter" do
    before { log_in_as(sitter) }

    it "shows a Mark done button for each care task" do
      get post_path(booked_post)

      expect(response.body).to include("Mark done")
    end

    it "records the task and shows today's progress and record" do
      travel_to first_day do
        mark_feed_done

        expect(response).to redirect_to(post_path(booked_post))
        follow_redirect!
        expect(response.body).to include("Feed 1 of 2 done today", "8:00 AM", "Ate everything")
        expect(TaskExecution.last).to have_attributes(care_task: feed, caretaker_profile: sitter.caretaker_profile,
                                                      performed_at: first_day)
      end
    end

    it "explains why a task can't be recorded" do
      travel_to first_day + 1.week do
        mark_feed_done

        expect(response).to redirect_to(post_path(booked_post))
        follow_redirect!
        expect(response.body).to include("This booking isn&#39;t active today")
        expect(TaskExecution.count).to eq(0)
      end
    end
  end

  # The owner sees the post, but recording care is the sitter's job.
  it "doesn't let the post's owner record tasks" do
    log_in_as(owner)
    get post_path(booked_post)
    expect(response.body).not_to include("Mark done")

    travel_to first_day do
      mark_feed_done
    end
    expect(response).to have_http_status(:not_found)
    expect(TaskExecution.count).to eq(0)
  end

  it "doesn't let other users record tasks" do
    log_in_as(stranger)

    travel_to first_day do
      mark_feed_done
    end
    expect(response).to have_http_status(:not_found)
    expect(response.body).to include("Booking not found")
    expect(TaskExecution.count).to eq(0)
  end
end
