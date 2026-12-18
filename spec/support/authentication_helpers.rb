# frozen_string_literal: true

# Reusable authentication test helpers for RSpec request specs.
module AuthenticationHelpers
  # Authenticates an account via POST /login.
  # Accepts an Account instance or an email string.
  def log_in_as(user, password: "SecurePassword123!")
    email = if user.respond_to?(:email)
              user.email
    else
              user.to_s
    end

    post login_path, params: { email: email, password: password }
  end
end

RSpec.configure do |config|
  config.include AuthenticationHelpers, type: :request
end
