# frozen_string_literal: true

# Base controller providing shared authentication helpers across the entire application.
class ApplicationController < ActionController::Base
  # Issue #35: adds policy(record) and policy_scope(scope) to every controller and view.
  # Pundit passes current_user (an alias of current_account below) to each policy:
  # https://github.com/varvet/pundit#customize-pundit-user
  include Pundit::Authorization
  # Rails 7.2 browser compatibility check (skipped in test env to support headless testing)
  allow_browser versions: :modern, unless: -> { Rails.env.test? }

  # Expose authentication helpers to ERB view templates
  helper_method :current_account, :current_user, :logged_in?

  # Retrieves the currently authenticated Account from the session, or, after the browser
  # was closed, from a valid remember_me cookie. Expired logins are cleared here.
  def current_account
    @current_account ||= account_from_session || account_from_remember_cookie
  end
  # Alias for compatibility with views or gems referencing current_user
  alias_method :current_user, :current_account

  # Returns true if an account is currently authenticated.
  def logged_in?
    current_account.present?
  end

  # How long "Remember me" keeps someone logged in (issue #14).
  REMEMBER_FOR = 14.days

  # Starts a session by rotating the session ID and storing the account ID.
  # With remember: true, also sets the remember_me cookie (see #remember).
  def log_in(account, remember: false)
    reset_session # Prevents session fixation attacks by generating a new session token
    session[:account_id] = account.id
    remember(account) if remember
    @current_account = account
  end

  # Terminates the session, forgets any remembered login and deletes the remember cookie.
  def log_out
    current_account&.forget!
    cookies.delete(:remember_me)
    session.delete(:account_id)
    session.delete(:expires_at)
    @current_account = nil
  end

  # Filter to protect authenticated routes
  def require_login
    unless logged_in?
      flash[:alert] = @session_expired ? "Your session has expired" : "Please log in first"
      redirect_to login_path
    end
  end

  private

  # Sets a signed, HTTP-only remember_me cookie holding the account id, a fresh token
  # and the time the remembered login ends. The cookie itself lives a little longer than
  # REMEMBER_FOR so the server can still read it and say the session expired.
  # The session gets the same end time, so an open browser expires too.
  def remember(account)
    expires_at = REMEMBER_FOR.from_now
    cookies.signed[:remember_me] = {
      value: { "account_id" => account.id, "token" => account.remember!, "expires_at" => expires_at.iso8601 },
      expires: expires_at + 7.days,
      httponly: true
    }
    session[:expires_at] = expires_at.iso8601
  end

  def account_from_session
    return unless session[:account_id]
    return expire_login! if expired?(session[:expires_at])

    Account.find_by(id: session[:account_id])
  end

  # Logs a returning user back in when their remember cookie is still valid.
  def account_from_remember_cookie
    data = cookies.signed[:remember_me]
    return unless data.is_a?(Hash)
    return expire_login!(data["account_id"]) if expired?(data["expires_at"])

    account = Account.find_by(id: data["account_id"])
    return unless account&.remembered?(data["token"])

    session[:account_id] = account.id
    session[:expires_at] = data["expires_at"]
    account
  end

  def expired?(expires_at)
    expires_at.present? && Time.zone.parse(expires_at) <= Time.current
  end

  # Ends an expired remembered login everywhere and flags it so require_login can say so.
  # Returns nil so callers can `return expire_login!`.
  def expire_login!(account_id = session[:account_id])
    Account.find_by(id: account_id)&.forget!
    cookies.delete(:remember_me)
    reset_session
    @session_expired = true
    nil
  end
end
