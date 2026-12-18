# frozen_string_literal: true

# Titles a Pet Tips chat in the background (ChatTitleGenerator), so the answer is never held up.
# Gemini hiccups are retried; if it still can't, the chat gets a fallback title from its first
# question. A title the user typed in the meantime is never overwritten (ChatThread.finish_title).
class GenerateChatTitleJob < ApplicationJob
  queue_as :default

  retry_on ChatTitleGenerator::Unavailable, wait: 2.seconds, attempts: 3 do |job, _error|
    chat_thread_id, turns = job.arguments
    ChatThread.finish_title(chat_thread_id, ChatTitleGenerator.fallback_title(turns), "fallback")
  end

  def perform(chat_thread_id, turns)
    title = ChatTitleGenerator.generate(turns)
    if title
      ChatThread.finish_title(chat_thread_id, title, "generated")
    else
      ChatThread.finish_title(chat_thread_id, ChatTitleGenerator.fallback_title(turns), "fallback")
    end
  end
end
