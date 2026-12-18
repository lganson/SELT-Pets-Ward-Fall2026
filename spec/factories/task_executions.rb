# frozen_string_literal: true

FactoryBot.define do
  # Issue #40: the booked sitter's record of a care task, on the first day of the booking.
  # #41's timeline uses it too; pass performed_at for another time.
  factory :task_execution do
    booking
    care_task do
      association(:care_task, pet: booking.post.pets.first).tap { |task| booking.post.care_tasks << task }
    end
    caretaker_profile { booking.offer.caretaker_profile }
    performed_at { Time.zone.parse("#{booking.post.start_date} 08:00") }
    note { "Ate everything" }
  end
end
