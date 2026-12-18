# frozen_string_literal: true

require 'rails_helper'

# Request specs for AccountsController: verifies the HTTP endpoints for accounts:
# - POST /accounts (sign up)
# - GET /accounts/:id and GET /account (view dashboard)
# - GET /account/edit and GET /accounts/:id/edit (view edit form)
# - PATCH /account and PATCH /accounts/:id (update account credentials and profile)
RSpec.describe "Accounts", type: :request do
  describe "POST /accounts" do
    context "with valid parameters" do
      let(:valid_pet_owner_params) do
        {
          account: {
            first_name: "Ava",
            last_name: "Example",
            email: "ava@example.com",
            password: "SecurePassword123!",
            password_confirmation: "SecurePassword123!",
            role_pet_owner: "1",
            role_caretaker: "0",
            roles: [ "pet_owner" ]
          }
        }
      end

      let(:valid_dual_role_params) do
        {
          account: {
            first_name: "Ava",
            last_name: "Example",
            email: "ava_dual@example.com",
            password: "SecurePassword123!",
            password_confirmation: "SecurePassword123!",
            role_pet_owner: "1",
            role_caretaker: "1",
            roles: [ "pet_owner", "caretaker" ]
          }
        }
      end

      # Scenario: Sign up as a pet owner
      it "creates an account, the chosen pet owner profile, and starts a session" do
        expect {
          post "/accounts", params: valid_pet_owner_params
        }.to change(Account, :count).by(1)

        account = Account.find_by(email: "ava@example.com")
        expect(account).not_to be_nil
        expect(account.pet_owner_profile).to be_present
        expect(account.caretaker_profile).to be_nil
        expect(session[:account_id]).to eq(account.id)
      end

      # Scenario: Sign up as both owner and caretaker
      it "creates an account and both profiles for dual role sign up" do
        expect {
          post "/accounts", params: valid_dual_role_params
        }.to change(Account, :count).by(1)

        account = Account.find_by(email: "ava_dual@example.com")
        expect(account).not_to be_nil
        expect(account.pet_owner_profile).to be_present
        expect(account.caretaker_profile).to be_present
        expect(session[:account_id]).to eq(account.id)
      end
    end

    context "with invalid parameters" do
      let(:no_role_params) do
        {
          account: {
            first_name: "Ava",
            last_name: "Example",
            email: "ava_norole@example.com",
            password: "SecurePassword123!",
            password_confirmation: "SecurePassword123!",
            role_pet_owner: "0",
            role_caretaker: "0",
            roles: []
          }
        }
      end

      let(:mismatched_password_params) do
        {
          account: {
            first_name: "Ava",
            last_name: "Example",
            email: "ava_mismatch@example.com",
            password: "SecurePassword123!",
            password_confirmation: "MismatchPass123!",
            role_pet_owner: "1",
            roles: [ "pet_owner" ]
          }
        }
      end

      # Scenario: No role chosen
      it "creates nothing when no role is chosen" do
        expect {
          post "/accounts", params: no_role_params
        }.not_to change(Account, :count)

        expect(response.body).to include("Choose at least one: pet owner or pet caretaker")
      end

      # Scenario: Email already in use
      it "creates nothing when email is already in use" do
        create(:account, email: "ava@example.com")

        duplicate_params = {
          account: {
            first_name: "Ava",
            last_name: "Example",
            email: "ava@example.com",
            password: "SecurePassword123!",
            password_confirmation: "SecurePassword123!",
            role_pet_owner: "1",
            roles: [ "pet_owner" ]
          }
        }

        expect {
          post "/accounts", params: duplicate_params
        }.not_to change(Account, :count)

        expect(response.body).to include("Email has already been taken")
      end

      # Scenario: Password confirmation does not match
      it "creates nothing when password confirmation does not match" do
        expect {
          post "/accounts", params: mismatched_password_params
        }.not_to change(Account, :count)

        expect(CGI.unescapeHTML(response.body)).to include("Password confirmation doesn't match Password")
      end
    end
  end

  describe "GET /accounts/:id" do
    let(:account) { create(:account) }
    let(:other_account) { create(:account, email: "other@example.com") }

    context "when not logged in" do
      it "redirects to the login page" do
        get "/accounts/#{account.id}"
        expect(response).to redirect_to(login_path)
      end
    end

    context "when logged in" do
      before do
        post "/login", params: { email: account.email, password: "SecurePassword123!" }
      end

      it "allows viewing one's own account" do
        get "/accounts/#{account.id}"
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(account.first_name)
      end

      # Issue #193 / #195: Account Preferences light/dark appearance switch.
      it "renders the light and dark mode appearance switch under Preferences" do
        get account_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Preferences")
        expect(response.body).to include("Appearance")
        expect(response.body).to include('data-controller="theme"')
        expect(response.body).to include('role="switch"')
      end

      it "prevents IDOR by redirecting when attempting to access another user's account" do
        get "/accounts/#{other_account.id}"
        expect(response).to redirect_to(account_path)
        follow_redirect!
        expect(response.body).to include("You are not authorized to view other accounts.")
      end
    end
  end

  describe "GET /account/edit and GET /accounts/:id/edit" do
    let(:account) { create(:account) }
    let(:other_account) { create(:account, email: "other@example.com") }

    context "when not logged in" do
      it "redirects to the login page from /account/edit" do
        get "/account/edit"
        expect(response).to redirect_to(login_path)
      end

      it "redirects to the login page from /accounts/:id/edit" do
        get "/accounts/#{account.id}/edit"
        expect(response).to redirect_to(login_path)
      end
    end

    context "when logged in" do
      before do
        post "/login", params: { email: account.email, password: "SecurePassword123!" }
      end

      it "renders the edit page for own account" do
        get "/account/edit"
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Edit Profile")
        expect(response.body).to include(account.first_name)
      end

      # Liam's review on !70: avoid empty src="" on the hidden avatar preview image.
      it "omits src on the avatar preview img when no profile photo is attached" do
        get "/account/edit"
        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include('src=""')
      end

      it "renders the edit page when accessing via /accounts/:id/edit" do
        get "/accounts/#{account.id}/edit"
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(account.first_name)
      end

      it "prevents IDOR when attempting to edit another user's account" do
        get "/accounts/#{other_account.id}/edit"
        expect(response).to redirect_to(account_path)
        follow_redirect!
        expect(response.body).to include("You are not authorized to edit other accounts.")
      end
    end
  end

  describe "PATCH /account and PATCH /accounts/:id" do
    let(:account) { create(:account, password: "CurrentPass123!", password_confirmation: "CurrentPass123!", phone_number: "555-0100") }
    let(:other_account) { create(:account, email: "other@example.com", password: "OtherPass123!", password_confirmation: "OtherPass123!") }

    context "when not logged in" do
      it "redirects to login" do
        patch "/account", params: { account: { first_name: "NewName", current_password: "CurrentPass123!" } }
        expect(response).to redirect_to(login_path)
      end
    end

    context "when logged in" do
      before do
        post "/login", params: { email: account.email, password: "CurrentPass123!" }
      end

      it "successfully updates profile details with valid current password" do
        patch "/account", params: {
          account: {
            first_name: "Alexander",
            last_name: "Hamilton",
            phone_number: "555-0199",
            privacy_level: "strict",
            email: "alexander@example.com",
            current_password: "CurrentPass123!"
          }
        }
        expect(response).to redirect_to(account_path)
        follow_redirect!
        expect(response.body).to include("Account updated successfully")

        account.reload
        expect(account.first_name).to eq("Alexander")
        expect(account.last_name).to eq("Hamilton")
        expect(account.phone_number).to eq("555-0199")
        expect(account.privacy_level).to eq("strict")
        expect(account.email).to eq("alexander@example.com")
      end

      it "successfully changes password when current password and new password confirmation match" do
        patch "/accounts/#{account.id}", params: {
          account: {
            password: "NewSecurePass456!",
            password_confirmation: "NewSecurePass456!",
            current_password: "CurrentPass123!"
          }
        }
        expect(response).to redirect_to(account_path)

        account.reload
        expect(account.authenticate("NewSecurePass456!")).to be_truthy
      end

      it "does not change password when password fields are left blank" do
        patch "/account", params: {
          account: {
            first_name: "AlexUpdated",
            password: "",
            password_confirmation: "",
            current_password: "CurrentPass123!"
          }
        }
        expect(response).to redirect_to(account_path)

        account.reload
        expect(account.first_name).to eq("AlexUpdated")
        expect(account.authenticate("CurrentPass123!")).to be_truthy
      end

      it "fails when current password is blank" do
        patch "/account", params: {
          account: {
            first_name: "ShouldNotChange",
            current_password: ""
          }
        }
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Current password can&#39;t be blank").or include("Current password can't be blank")
        expect(account.reload.first_name).not_to eq("ShouldNotChange")
      end

      it "fails when current password is incorrect" do
        patch "/account", params: {
          account: {
            first_name: "ShouldNotChange",
            current_password: "IncorrectPassword123!"
          }
        }
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Current password is incorrect")
        expect(account.reload.first_name).not_to eq("ShouldNotChange")
      end

      it "fails when email is already taken by another account" do
        patch "/account", params: {
          account: {
            email: other_account.email,
            current_password: "CurrentPass123!"
          }
        }
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Email has already been taken")
      end

      it "fails when new password confirmation does not match" do
        patch "/account", params: {
          account: {
            password: "NewPass123!",
            password_confirmation: "MismatchedPass123!",
            current_password: "CurrentPass123!"
          }
        }
        expect(response).to have_http_status(:unprocessable_content)
        expect(CGI.unescapeHTML(response.body)).to include("Password confirmation doesn't match Password")
      end

      it "prevents IDOR by blocking updates to other users' accounts" do
        patch "/accounts/#{other_account.id}", params: {
          account: {
            first_name: "HackedName",
            current_password: "CurrentPass123!"
          }
        }
        expect(response).to redirect_to(account_path)
        follow_redirect!
        expect(response.body).to include("You are not authorized to edit other accounts.")
        expect(other_account.reload.first_name).not_to eq("HackedName")
      end

      it "uploads a profile photo and displays it on the account page" do
        photo = fixture_file_upload(Rails.root.join("spec/fixtures/files/mowgli.jpg"), "image/jpeg")

        patch "/account", params: {
          account: {
            avatar: photo,
            current_password: "CurrentPass123!"
          }
        }

        expect(response).to redirect_to(account_path)
        expect(account.reload.avatar).to be_attached
        follow_redirect!
        expect(response.body).to include("mowgli.jpg")
      end

      it "rejects non-image profile photos" do
        text_file = fixture_file_upload(Rails.root.join("spec/fixtures/files/notes.txt"), "text/plain")

        patch "/account", params: {
          account: {
            avatar: text_file,
            current_password: "CurrentPass123!"
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Avatar must be a JPG, PNG or WebP")
      end

      it "removes an uploaded profile photo when remove_avatar is checked" do
        account.avatar.attach(
          io: File.open(Rails.root.join("spec/fixtures/files/mowgli.jpg")),
          filename: "mowgli.jpg",
          content_type: "image/jpeg"
        )

        patch "/account", params: {
          account: {
            remove_avatar: "1",
            current_password: "CurrentPass123!"
          }
        }

        expect(response).to redirect_to(account_path)
        expect(account.reload.avatar).not_to be_attached
      end

      # Liam's review on !70: keep showing the existing saved avatar & Remove photo checkbox on 422.
      it "keeps the existing saved avatar visible when an invalid replacement upload fails" do
        account.skip_current_password_check = true
        account.avatar.attach(
          io: File.open(Rails.root.join("spec/fixtures/files/mowgli.jpg")),
          filename: "mowgli.jpg",
          content_type: "image/jpeg"
        )
        account.save!

        text_file = fixture_file_upload(Rails.root.join("spec/fixtures/files/notes.txt"), "text/plain")
        patch "/account", params: {
          account: {
            avatar: text_file,
            current_password: "CurrentPass123!"
          }
        }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Avatar must be a JPG, PNG or WebP")
        expect(response.body).to include("mowgli.jpg")
        expect(response.body).to include("Remove photo")
      end
    end
  end
end
