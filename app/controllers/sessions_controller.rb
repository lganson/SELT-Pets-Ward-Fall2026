# frozen_string_literal: true

# SessionsController handles authentication lifecycle: log in, authentication verification, and log out.
class SessionsController < ApplicationController
  # GET /login
  # Renders the login credential form.
  def new
  end

  # POST /login
  # Authenticates email and password against the BCrypt password_digest.
  # On success, writes account_id to the signed session cookie and redirects.
  def create
    params_source = params[:session] || params
    email = params_source[:email].to_s.strip.downcase
    account = Account.find_by(email: email)

    if account&.authenticate(params_source[:password])
      log_in(account, remember: params_source[:remember_me] == "1")
      redirect_to (defined?(account_path) ? account_path : "/account"), notice: "Logged in as #{account.first_name}"
    else
      flash.now[:alert] = "Invalid email or password"
      render :new, status: :unprocessable_entity
    end
  end

  # DELETE /logout (or GET /logout)
  # Terminates the session and redirects to the landing page.
  def destroy
    log_out
    redirect_to root_path, notice: "Logged out successfully"
  end
end
