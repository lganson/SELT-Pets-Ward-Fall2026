# frozen_string_literal: true

require "rails_helper"

RSpec.describe ChatThread do
  include ActiveJob::TestHelper

  let(:chat) { create(:chat_thread) }
  let(:good_turns) { [ { "question" => "What should my cat eat for dinner?", "answer" => "Wet food." } ] }

  it "belongs to an account and needs a simple, per-account unique client id" do
    expect(build(:chat_thread, client_id: "bad id!")).not_to be_valid
    duplicate = build(:chat_thread, account: chat.account, client_id: chat.client_id)
    expect(duplicate).not_to be_valid
    expect(build(:chat_thread, client_id: chat.client_id)).to be_valid
    expect(chat.account.chat_threads).to include(chat)
  end

  it "shows New Chat until it has a title" do
    expect(chat.display_title).to eq("New Chat")
    expect(chat.as_json).to include(id: chat.client_id, title: "New Chat", titled: false)
  end

  describe "#request_title!" do
    it "starts a background title job for a chat with enough context" do
      expect { chat.request_title!(good_turns) }.to have_enqueued_job(GenerateChatTitleJob).with(chat.id, good_turns)
      expect(chat.reload.title_source).to eq("generating")
    end

    it "waits for more context after a thin first message, then falls back after three turns" do
      thin = [ { "question" => "hi", "answer" => "Hello!" } ]

      expect { chat.request_title!(thin) }.not_to have_enqueued_job
      expect(chat.title_source).to eq("needs_context")

      chat.request_title!(thin * 3)
      expect(chat).to have_attributes(title_source: "fallback", title: "New Chat")
    end

    it "titles a chat only once, and doesn't start a second job while one is running" do
      chat.request_title!(good_turns)

      expect { chat.request_title!(good_turns) }.not_to have_enqueued_job
      chat.update!(title: "Cat Dinner Ideas", title_source: "generated")
      expect { chat.request_title!(good_turns) }.not_to have_enqueued_job
    end

    it "asks again when a job seems lost (e.g. the server restarted)" do
      chat.update!(title_source: "generating", updated_at: 5.minutes.ago)

      expect { chat.request_title!(good_turns) }.to have_enqueued_job(GenerateChatTitleJob)
    end
  end

  it "never overwrites a manual rename with a generated title" do
    chat.update!(title: "My Cat Plan", title_source: "manual")

    described_class.finish_title(chat.id, "Cat Dinner Ideas", "generated")

    expect(chat.reload).to have_attributes(title: "My Cat Plan", title_source: "manual")
  end

  it "requires a title once it's finished, and backs that with a database check" do
    expect(build(:chat_thread, title_source: "manual", title: nil)).not_to be_valid
    expect { create(:chat_thread).update_columns(title_source: "generated", title: nil) }
      .to raise_error(ActiveRecord::StatementInvalid, /chat_threads_finished_title_present/)
  end
end
