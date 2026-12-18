# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Sessions", type: :request do
  let(:account) do
    create(
      :account,
      first_name: "mowgli_mom",
      email: "mowgli_mom@example.com",
      password: "SecurePassword123!",
      password_confirmation: "SecurePassword123!"
    )
  end

  describe "POST /login" do
    it "creates a session with valid credentials" do
      post login_path, params: { email: account.email, password: "SecurePassword123!" }

      expect(session[:account_id]).to eq(account.id)
      expect(response).to redirect_to(account_path)
      follow_redirect!
      expect(response.body).to include("Logged in as mowgli_mom")
    end

    it "rejects invalid credentials" do
      post login_path, params: { email: account.email, password: "wrong" }

      expect(session[:account_id]).to be_nil
      expect(response).to have_http_status(422)
      expect(response.body).to include("Invalid email or password")
    end
  end

  describe "DELETE /logout" do
    it "destroys the session on logout" do
      log_in_as(account)
      expect(session[:account_id]).to eq(account.id)

      delete logout_path

      expect(session[:account_id]).to be_nil
      expect(response).to redirect_to(root_path)
      follow_redirect!
      expect(response.body).to include("Log in")
    end
  end

  describe "GET /account (dashboard access control)" do
    it "redirects a logged-out visitor from the dashboard to login" do
      get account_path

      expect(response).to redirect_to(login_path)
      follow_redirect!
      expect(response.body).to include("Please log in first")
    end
  end

  # --- Remember me (issue #14) ---

  describe "remember me" do
    let(:password) { "SecurePassword123!" }

    # Reads the signed remember_me cookie the way the app does.
    def remember_cookie
      ActionDispatch::Cookies::CookieJar.build(request, cookies.to_hash).signed[:remember_me]
    end

    # Closing the browser drops session cookies but keeps persistent ones.
    def close_browser
      cookies.to_hash.each_key { |name| cookies.delete(name) unless name == "remember_me" }
    end

    def log_in(remember:)
      post login_path, params: { email: account.email, password: password, remember_me: remember ? "1" : "0" }
    end

    it "shows a Remember me checkbox on the login page" do
      get login_path

      expect(response.body).to include("Remember me")
    end

    it "sets a 14-day remember cookie when checked" do
      log_in(remember: true)

      expect(remember_cookie).to be_present
      expect(Time.zone.parse(remember_cookie["expires_at"])).to be_within(1.minute).of(14.days.from_now)
      expect(account.reload.remember_token_digest).to be_present
    end

    it "sets no persistent cookie when unchecked" do
      log_in(remember: false)

      expect(cookies[:remember_me]).to be_blank
      expect(account.reload.remember_token_digest).to be_nil
    end

    it "keeps a remembered user logged in after the browser closes" do
      log_in(remember: true)
      close_browser

      travel_to 7.days.from_now do
        get account_path
      end

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Logged in as mowgli_mom")
    end

    it "does not keep a user logged in after the browser closes without Remember me" do
      log_in(remember: false)
      close_browser

      get account_path

      expect(response).to redirect_to(login_path)
    end

    it "rejects an expired remember cookie" do
      log_in(remember: true)
      close_browser

      travel_to 15.days.from_now do
        get account_path
        expect(response).to redirect_to(login_path)
        follow_redirect!
      end

      expect(response.body).to include("Your session has expired")
      expect(cookies[:remember_me]).to be_blank
      expect(account.reload.remember_token_digest).to be_nil
    end

    it "expires a remembered login after 14 days even if the browser stayed open" do
      log_in(remember: true)

      travel_to 15.days.from_now do
        get account_path
        expect(response).to redirect_to(login_path)
        follow_redirect!
      end

      expect(response.body).to include("Your session has expired")
    end

    it "forgets the remembered login on logout" do
      log_in(remember: true)

      delete logout_path
      close_browser
      get account_path

      expect(response).to redirect_to(login_path)
      expect(cookies[:remember_me]).to be_blank
      expect(account.reload.remember_token_digest).to be_nil
    end

    it "ignores a remember cookie once the account has forgotten it" do
      log_in(remember: true)
      close_browser
      account.reload.forget!

      get account_path

      expect(response).to redirect_to(login_path)
    end
  end
end
