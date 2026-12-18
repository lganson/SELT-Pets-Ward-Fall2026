# frozen_string_literal: true

require "rails_helper"

# The Pet Tips sidebar's chat titles (ChatThreadsController), JSON only.
RSpec.describe "Chat threads", type: :request do
  include ActiveJob::TestHelper

  let(:account) { create(:account) }
  let(:turns) { [ { question: "What should my dog eat before a hike?", answer: "A light meal." } ] }

  before { ChatThreadsController::RATE_LIMIT_STORE.clear }

  it "needs a login" do
    post chat_threads_path, params: { client_id: "abc", turns: turns }, as: :json

    expect(response).to redirect_to(login_path)
    expect(ChatThread.count).to eq(0)
  end

  describe "when logged in" do
    before { log_in_as(account) }

    it "creates the chat, shows New Chat, and titles it in the background" do
      allow(ChatTitleGenerator).to receive(:generate).and_return("Pre-Hike Dog Meal")

      expect { post chat_threads_path, params: { client_id: "1765-abc", turns: turns }, as: :json }
        .to have_enqueued_job(GenerateChatTitleJob)
      expect(response.parsed_body).to include("id" => "1765-abc", "title" => "New Chat", "title_source" => "generating")

      perform_enqueued_jobs
      get chat_thread_path("1765-abc"), as: :json
      expect(response.parsed_body).to include("title" => "Pre-Hike Dog Meal", "titled" => true)
    end

    it "keeps a rename, even when a title job finishes later" do
      post chat_threads_path, params: { client_id: "1765-abc", turns: turns }, as: :json
      patch chat_thread_path("1765-abc"), params: { title: "  Trail   snacks  " }, as: :json

      expect(response.parsed_body).to include("title" => "Trail snacks", "title_source" => "manual")
      allow(ChatTitleGenerator).to receive(:generate).and_return("Pre-Hike Dog Meal")
      perform_enqueued_jobs
      expect(account.chat_threads.first.title).to eq("Trail snacks")
    end

    it "refuses a blank or too-long rename and a bad client id" do
      patch chat_thread_path("1765-abc"), params: { title: " " }, as: :json
      expect(response).to have_http_status(:unprocessable_entity)

      patch chat_thread_path("1765-abc"), params: { title: "x" * 81 }, as: :json
      expect(response).to have_http_status(:unprocessable_entity)

      post chat_threads_path, params: { client_id: "../etc", turns: turns }, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "deletes only the signed-in account's chat" do
      mine = create(:chat_thread, account: account, client_id: "shared-id")
      theirs = create(:chat_thread, client_id: "shared-id")

      delete chat_thread_path("shared-id"), as: :json

      expect(response).to have_http_status(:no_content)
      expect(ChatThread.exists?(mine.id)).to be(false)
      expect(ChatThread.exists?(theirs.id)).to be(true)
    end

    it "never shows another account's chat" do
      create(:chat_thread, client_id: "someone-else", title: "Secret", title_source: "manual")

      get chat_thread_path("someone-else"), as: :json

      expect(response).to have_http_status(:not_found)
    end

    it "hands the page the account's saved titles" do
      create(:chat_thread, account: account, client_id: "c1", title: "Puppy Crate Training", title_source: "generated")

      get chatbot_path

      threads = JSON.parse(Nokogiri::HTML(response.body).at_css("[data-controller='chatbot']")["data-chatbot-chat-threads-value"])
      expect(threads).to eq([ { "id" => "c1", "title" => "Puppy Crate Training", "title_source" => "generated", "titled" => true } ])
    end
  end
end
