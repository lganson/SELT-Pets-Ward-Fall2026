# frozen_string_literal: true

# JSON endpoints behind the Pet Tips chat sidebar's titles (ChatThread). :client_id is the
# browser's id for a chat. Only ever the signed-in account's own chats.
#   GET    /chat_threads/:client_id  the title, polled while it's generating
#   POST   /chat_threads             { client_id, turns } create the chat and ask for a title
#   PATCH  /chat_threads/:client_id  { title } rename (final: never overwritten)
#   DELETE /chat_threads/:client_id  forget the chat
class ChatThreadsController < ApplicationController
  RATE_LIMIT_STORE = ActiveSupport::Cache::MemoryStore.new

  before_action :require_login
  rate_limit to: 30, within: 1.minute, only: %i[create update], store: RATE_LIMIT_STORE,
             by: -> { current_account.id }, with: -> { head :too_many_requests }

  def show
    chat_thread = current_account.chat_threads.find_by(client_id: params[:client_id])
    chat_thread ? render(json: chat_thread) : head(:not_found)
  end

  def create
    chat_thread = current_account.chat_threads.find_or_create_by!(client_id: params[:client_id].to_s)
    render json: chat_thread.request_title!(turn_params)
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.record.errors.full_messages.to_sentence }, status: :unprocessable_entity
  rescue ActiveRecord::RecordNotUnique
    render json: current_account.chat_threads.find_by!(client_id: params[:client_id].to_s)
  end

  def update
    chat_thread = current_account.chat_threads.find_or_initialize_by(client_id: params[:client_id].to_s)
    title = params[:title].to_s.squish
    if chat_thread.update(title: title.presence, title_source: "manual")
      render json: chat_thread
    else
      render json: { error: chat_thread.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
  end

  def destroy
    current_account.chat_threads.where(client_id: params[:client_id]).destroy_all
    head :no_content
  end

  private

  def turn_params
    raw = params[:turns]
    return [] unless raw.is_a?(Array)

    raw.filter_map { |turn| turn.permit(:question, :answer).to_h if turn.is_a?(ActionController::Parameters) }
  end
end
