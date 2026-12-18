# frozen_string_literal: true

FactoryBot.define do
  factory :chat_thread do
    account
    sequence(:client_id) { |n| "1765500000000-chat#{n}" }
  end
end
