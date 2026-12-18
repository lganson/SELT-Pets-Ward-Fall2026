# frozen_string_literal: true

# Titles for Pet Tips chats. The chats themselves live in the browser (localStorage); this keeps
# each chat's title on the server so it's generated once (ChatTitleGenerator), survives reloads
# and devices, and a manual rename is never overwritten. client_id is the browser's chat id.
class CreateChatThreads < ActiveRecord::Migration[7.2]
  def change
    create_table :chat_threads do |t|
      t.references :account, null: false, foreign_key: true
      t.string :client_id, null: false, limit: 64
      t.string :title, limit: 80
      t.string :title_source, null: false, default: "pending"
      t.timestamps
    end

    add_index :chat_threads, [ :account_id, :client_id ], unique: true
    add_check_constraint :chat_threads,
                         "title_source IN ('pending', 'needs_context', 'generating', 'generated', 'fallback', 'manual')",
                         name: "chat_threads_title_source_in_list"
    add_check_constraint :chat_threads, "title IS NULL OR btrim(title) <> ''", name: "chat_threads_title_not_blank"
    add_check_constraint :chat_threads, "title_source NOT IN ('generated', 'fallback', 'manual') OR title IS NOT NULL",
                         name: "chat_threads_finished_title_present"
  end
end
