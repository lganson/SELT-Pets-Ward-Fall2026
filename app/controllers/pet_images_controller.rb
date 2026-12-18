# frozen_string_literal: true

# Issue #51: search pet images by breed via PetApiClient (Pixabay).
class PetImagesController < ApplicationController
  # Each app process counts its own requests; at scale this would move to a shared cache.
  RATE_LIMIT_STORE = ActiveSupport::Cache::MemoryStore.new

  before_action :require_login

  # Rails 7.2 rate limiting protects the free-tier Pixabay quota (100 req/min).
  rate_limit to: 10, within: 1.minute, only: :index, store: RATE_LIMIT_STORE,
             if: -> { params[:q].present? },
             by: -> { current_account.id },
             with: -> { too_many_searches }

  # GET /pet_images
  def index
    @query = params[:q].to_s.strip
    return if @query.blank?

    @result = PetApiClient.search(@query)
  end

  private

  def too_many_searches
    @query = params[:q].to_s.strip
    @error = "Too many image searches. Please try again in a minute."
    render :index, status: :too_many_requests
  end
end
