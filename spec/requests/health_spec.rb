# frozen_string_literal: true

require "rails_helper"

# Health check used by Heroku and the CI post-deploy step (issue #25).
RSpec.describe "Health check", type: :request do
  it "GET /up returns 200" do
    get rails_health_check_path

    expect(response).to have_http_status(:ok)
  end
end
