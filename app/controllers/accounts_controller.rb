# frozen_string_literal: true

# AccountsController manages user account creation (sign up), dashboard viewing,
# and account profile editing (managing user credentials, contact details, and privacy level).
class AccountsController < ApplicationController
  # Require authentication for viewing the dashboard and editing/updating account details
  before_action :require_login, only: [ :show, :edit, :update ]

  # GET /signup or GET /accounts/new
  # Initializes an empty Account object for the registration form.
  def new
    @account = Account.new
  end

  # POST /accounts
  # Processes registration: validates input, creates selected profile(s),
  # starts a session (logs user in), and redirects to the account page.
  def create
    @account = Account.new(account_params)
    if @account.save
      log_in(@account)
      redirect_to account_path, notice: "Welcome to Pets-Ward"
    else
      # 422 Unprocessable Entity required for Turbo Stream error re-rendering
      render :new, status: :unprocessable_entity
    end
  end

  # GET /account or GET /accounts/:id
  # Displays the authenticated user's account details and active profiles.
  # Enforces Requirement 1a: users can view only their own account dashboard (prevents IDOR).
  # Other users see the read-only public profile instead (PublicProfilesController).
  def show
    if params[:id].present? && params[:id].to_i != current_account.id
      redirect_to account_path, alert: "You are not authorized to view other accounts."
      return
    end

    @account = current_account
  end

  # GET /account/edit or GET /accounts/:id/edit
  # Displays the account edit form for the logged-in user.
  # Enforces Requirement 1a: users can edit only their own account.
  def edit
    if params[:id].present? && params[:id].to_i != current_account.id
      redirect_to account_path, alert: "You are not authorized to edit other accounts."
      return
    end

    @account = current_account
    @persisted_avatar = persisted_avatar_blob(@account)
  end

  # PATCH/PUT /account or PATCH/PUT /accounts/:id
  # Updates the authenticated user's details, enforcing current password verification.
  # Enforces Requirement 1a: users can update only their own account.
  def update
    if params[:id].present? && params[:id].to_i != current_account.id
      redirect_to account_path, alert: "You are not authorized to edit other accounts."
      return
    end

    @account = current_account
    # Keep a handle to the already-saved avatar so a failed update (invalid upload or wrong
    # password) still renders the saved photo and "Remove photo" control (Liam's review on !70).
    @persisted_avatar = persisted_avatar_blob(@account)
    update_params = account_update_params

    # If the user did not intend to change their password, remove blank password attributes
    if update_params[:password].blank? && update_params[:password_confirmation].blank?
      update_params = update_params.except(:password, :password_confirmation)
    end

    remove_requested = ActiveModel::Type::Boolean.new.cast(update_params[:remove_avatar]) && update_params[:avatar].blank?

    if @account.update(update_params)
      @account.avatar.purge if remove_requested && @account.avatar.attached?
      redirect_to account_path, notice: "Account updated successfully"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def persisted_avatar_blob(account)
    account.avatar.blob if account.avatar.attached? && account.avatar.blob&.persisted?
  end

  # Strong parameters for account creation
  def account_params
    p = params[:account] || params[:user] || ActionController::Parameters.new
    permitted = p.permit(
      :name,
      :first_name,
      :last_name,
      :email,
      :phone_number,
      :privacy_level,
      :password,
      :password_confirmation,
      :role_pet_owner,
      :role_caretaker,
      roles: []
    )

    # Normalize roles array into individual role booleans if passed as an array
    if permitted[:roles].present?
      permitted[:role_pet_owner] = "1" if permitted[:roles].include?("pet_owner")
      permitted[:role_caretaker] = "1" if permitted[:roles].include?("caretaker")
    end

    permitted
  end

  # Strong parameters for account update
  def account_update_params
    p = params[:account] || params[:user] || ActionController::Parameters.new
    p.permit(
      :name,
      :first_name,
      :last_name,
      :email,
      :phone_number,
      :privacy_level,
      :password,
      :password_confirmation,
      :current_password,
      :address,
      :phone_privacy,
      :address_privacy,
      :email_privacy,
      :avatar,
      :remove_avatar
    )
  end
end
