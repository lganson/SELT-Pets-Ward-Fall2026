# frozen_string_literal: true

class OwnerProfilesController < ApplicationController
  # Users need to be logged in before being able to use the owner
  # profile controller
  # "The method simply stores an error message in the flash and redirects
  # to the login form if the user is not logged in."
  # Source: https://guides.rubyonrails.org/v7.2/action_controller_overview.html#action-callbacks
  before_action :require_login
  # Issue #97: leave/destroy need the current owner profile.
  before_action :set_pet_owner_profile, only: %i[leave destroy]

  # GET owner/profile/new
  # Shows create profile form
  def new
    # Check if the user already has an owner profile
    # if they do, redirect them to profile path and flash notice
    if current_account.pet_owner_profile.present?
      redirect_to profile_path, notice: "You already have an owner profile"
      return
    end
    # If user does NOT already have an owner profile, build one
    # build_pet_owner_profile comes from has_one. It makes an unsaved
    # PetOwnerProfile linked to this account (for the form), but does not
    # write to the database yet.
    # Source: https://guides.rubyonrails.org/v7.2/association_basics.html#has-one-association-reference
    @pet_owner_profile = current_account.build_pet_owner_profile
  end

  # POST owner_profile
  # Create the owner profile after the form is submitted
  #
  def create
    # Need to check if user already has owner profile again, as they are seperate requests
    if current_account.pet_owner_profile.present?
      redirect_to profile_path, notice: "You already have an owner profile"
      return
    end

    # create, both build and save the pet owner profile
    @pet_owner_profile = current_account.create_pet_owner_profile! # ! raises ActiveRecord RecordInvalid if valid. fail
    redirect_to profile_path, notice: "Owner profile created"
    # Catch any exceptions from create (rescue in ruby)
    # source: https://guides.rubyonrails.org/layouts_and_rendering.html#the-status-option
  rescue ActiveRecord::RecordInvalid => invalid
    # flash alert if rescue is caight and creation is invalid
    flash.now[:alert] = "Could not create owner profile" # TODO flash actual message from record
    # Re show the new form with http 422 so the browser and tests KNOW the creation failed
    # source(s): https://mitchcraver.com/2022/01/09/rails-7-explicit-http-status-codes , https://guides.rubyonrails.org/layouts_and_rendering.html
    render :new, status: :unprocessable_entity
  end

  # GET /owner_profile/leave: confirm page that says what else gets deleted
  def leave
    @pet_count = @pet_owner_profile.pets.count
    @post_count = @pet_owner_profile.posts.count
  end

  # DELETE /owner_profile
  # has_many :pets / :posts with dependent: :destroy remove them too.
  # https://guides.rubyonrails.org/v7.2/association_basics.html#options-for-has-many-dependent
  def destroy
    @pet_owner_profile.destroy!
    redirect_to profile_path, notice: "Owner profile removed", status: :see_other
  end

  private

  def set_pet_owner_profile
    @pet_owner_profile = current_account.pet_owner_profile
    return if @pet_owner_profile

    redirect_to new_owner_profile_path, alert: "Set up an owner profile first"
  end
end
