# frozen_string_literal: true

class SitterProfilesController < ApplicationController
  before_action :require_login
  # Issue #97: edit/update/leave/destroy all need the current sitter profile.
  before_action :set_caretaker_profile, only: %i[edit update leave destroy]

  def new
    if current_account.caretaker_profile.present?
      redirect_to profile_path, notice: "You already have a sitter profile"
      return
    end
    @caretaker_profile = current_account.build_caretaker_profile
  end

  def create
    if current_account.caretaker_profile.present?
      redirect_to profile_path, notice: "You already have a sitter profile"
      return
    end
    @caretaker_profile = current_account.create_caretaker_profile!(sitter_params)
    redirect_to profile_path, notice: "Sitter profile created"
  rescue ActiveRecord::RecordInvalid
    flash.now[:alert] = "Could not create sitter profile"
    render :new, status: :unprocessable_entity
  end

  # GET /sitter_profile/edit
  def edit; end

  # PATCH /sitter_profile
  # update returns false instead of raising, so we re-render with 422 like create does.
  def update
    if @caretaker_profile.update(sitter_params)
      redirect_to profile_path, notice: "Sitter profile updated"
    else
      flash.now[:alert] = "Could not update sitter profile"
      render :edit, status: :unprocessable_entity
    end
  end

  # GET /sitter_profile/leave: confirm page
  def leave; end

  # DELETE /sitter_profile
  # dependent: :destroy on offers withdraws this sitter's offers too.
  # 303 See Other so the browser follows with a GET: https://api.rubyonrails.org/v7.2/classes/ActionController/Redirecting.html
  def destroy
    if @caretaker_profile.offers.where(status: "accepted").exists?
      return redirect_to profile_path, alert: "You have a booked post, so you can't leave your sitter profile yet", status: :see_other
    end

    @caretaker_profile.destroy!
    redirect_to profile_path, notice: "Sitter profile removed", status: :see_other
  end

  private

  # permit is the allow list: only these sitter fields are saved.
  def sitter_params
    params.require(:caretaker_profile).permit(:business_name, :bio, :services_offered, :area)
  end

  def set_caretaker_profile
    @caretaker_profile = current_account.caretaker_profile
    return if @caretaker_profile

    redirect_to new_sitter_profile_path, alert: "Set up a sitter profile first"
  end
end
