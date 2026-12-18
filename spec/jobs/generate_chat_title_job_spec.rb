# frozen_string_literal: true

require "rails_helper"

RSpec.describe GenerateChatTitleJob do
  include ActiveJob::TestHelper

  let(:chat) { create(:chat_thread, title_source: "generating") }
  let(:turns) { [ { "question" => "How often should I brush a husky?", "answer" => "Daily in spring." } ] }

  it "saves the generated title" do
    allow(ChatTitleGenerator).to receive(:generate).and_return("Husky Brushing Schedule")

    described_class.perform_now(chat.id, turns)

    expect(chat.reload).to have_attributes(title: "Husky Brushing Schedule", title_source: "generated")
  end

  it "retries when Gemini can't title it, then falls back to the first question" do
    allow(ChatTitleGenerator).to receive(:generate).and_raise(ChatTitleGenerator::Unavailable)

    perform_enqueued_jobs { described_class.perform_later(chat.id, turns) }

    expect(ChatTitleGenerator).to have_received(:generate).exactly(3).times
    expect(chat.reload).to have_attributes(title: "How Often Should I Brush a", title_source: "fallback")
  end

  it "falls back right away when titles can't be generated here (no API key)" do
    allow(ChatTitleGenerator).to receive(:generate).and_return(nil)

    described_class.perform_now(chat.id, turns)

    expect(chat.reload.title_source).to eq("fallback")
  end

  it "leaves a chat the user renamed in the meantime alone" do
    chat.update!(title: "Bruno's Coat", title_source: "manual")
    allow(ChatTitleGenerator).to receive(:generate).and_return("Husky Brushing Schedule")

    described_class.perform_now(chat.id, turns)

    expect(chat.reload.title).to eq("Bruno's Coat")
  end
end
