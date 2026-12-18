# frozen_string_literal: true

# A Pet Tips chat's title. The chat's messages stay in the browser (chatbot_controller.js keeps
# them in localStorage); its title lives here so it's generated once, follows the user, and a
# manual rename is never overwritten. client_id is the browser's id for the chat.
#
# title_source walks: pending -> needs_context (first message too thin to title)
#                     -> generating -> generated, or fallback if generation fails.
#                     manual (a rename) wins from any state and is final.
class ChatThread < ApplicationRecord
  # Keep in sync with the chat_threads_title_source_in_list check.
  TITLE_SOURCES = %w[pending needs_context generating generated fallback manual].freeze
  FINISHED_SOURCES = %w[generated fallback manual].freeze
  DEFAULT_TITLE = "New Chat"
  # Keep in sync with the chat_threads columns' limits.
  MAX_TITLE_LENGTH = 80
  MAX_CLIENT_ID_LENGTH = 64
  CLIENT_ID_FORMAT = /\A[\w-]+\z/
  # A job that hasn't finished by then (e.g. the server restarted) may be asked for again.
  STALE_GENERATION_AFTER = 2.minutes

  belongs_to :account

  validates :client_id, presence: true, length: { maximum: MAX_CLIENT_ID_LENGTH },
                        format: { with: CLIENT_ID_FORMAT }, uniqueness: { scope: :account_id }
  validates :title, length: { maximum: MAX_TITLE_LENGTH }, allow_nil: true
  validates :title, presence: true, if: -> { FINISHED_SOURCES.include?(title_source) }
  validates :title_source, inclusion: { in: TITLE_SOURCES }

  scope :recent_first, -> { order(updated_at: :desc, id: :desc) }

  def manual?
    title_source == "manual"
  end

  def finished?
    FINISHED_SOURCES.include?(title_source)
  end

  def display_title
    title.presence || DEFAULT_TITLE
  end

  # Starts titling the chat from its first turns, unless it's already titled (once only) or a
  # job is already on it. Thin first messages ("hi") wait for more turns, then fall back.
  def request_title!(turns)
    return self if finished?
    return self if title_source == "generating" && updated_at > STALE_GENERATION_AFTER.ago

    turns = ChatTitleGenerator.normalize_turns(turns)
    if ChatTitleGenerator.sufficient_context?(turns)
      update!(title_source: "generating")
      GenerateChatTitleJob.perform_later(id, turns)
    elsif turns.size >= ChatTitleGenerator::MAX_CONTEXT_TURNS
      update!(title: ChatTitleGenerator.fallback_title(turns), title_source: "fallback")
    else
      update!(title_source: "needs_context")
    end
    self
  end

  # Saves a generated or fallback title unless the user renamed the chat in the meantime.
  def self.finish_title(id, title, source)
    where(id: id).where.not(title_source: "manual").update_all(title: title, title_source: source, updated_at: Time.current)
  end

  def as_json(*)
    { id: client_id, title: display_title, title_source: title_source, titled: finished? }
  end
end
