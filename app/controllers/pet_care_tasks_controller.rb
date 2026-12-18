# frozen_string_literal: true

# PetCareTasksController manages adding and removing recurring care tasks under a pet profile.
class PetCareTasksController < ApplicationController
  before_action :require_login
  before_action :require_owner_profile
  before_action :set_own_pet

  def create
    @care_task = @pet.care_tasks.build(care_task_params)

    if @care_task.save
      redirect_to pet_path(@pet), notice: "Care task added"
    else
      @care_tasks = @pet.care_tasks.includes(:pet).order(:created_at, :id)
      flash.now[:alert] = @care_task.errors.full_messages.to_sentence
      render "pets/show", status: :unprocessable_content
    end
  end

  def edit
    @care_task = @pet.care_tasks.find_by(id: params[:id])
    if @care_task
      @return_to = safe_return_to(params[:return_to]) || safe_referer_path
      render :edit
    else
      redirect_to pet_path(@pet), alert: "Task not found"
    end
  end

  def update
    @care_task = @pet.care_tasks.find_by(id: params[:id])
    unless @care_task
      redirect_to pet_path(@pet), alert: "Task not found"
      return
    end

    if @care_task.update(care_task_params)
      destination = safe_return_to(params[:return_to]) || pet_path(@pet)
      redirect_to destination, notice: "Care task updated"
    else
      @return_to = safe_return_to(params[:return_to])
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @care_task = @pet.care_tasks.find_by(id: params[:id])
    if @care_task
      @care_task.destroy
      redirect_to pet_path(@pet), notice: "Care task removed", status: :see_other
    else
      redirect_to pet_path(@pet), alert: "Task not found", status: :see_other
    end
  end

  private

  def set_own_pet
    @pet = current_account.pet_owner_profile&.pets&.find_by(id: params[:pet_id])
    return if @pet

    redirect_to (current_account.pet_owner_profile ? pets_path : account_path), alert: "You can only manage your own pets"
  end

  def require_owner_profile
    return if current_account&.pet_owner_profile.present?

    redirect_to account_path, alert: "You need a pet owner profile to manage pets"
  end

  def care_task_params
    params.require(:care_task).permit(:name, :times_per_day, :duration, :notes, days_of_week: [])
  end

  def safe_return_to(raw_path = params[:return_to])
    uri = parse_safe_uri(raw_path)
    return nil unless uri&.relative? && uri.path.match?(%r{\A/posts(?:/|\z)}) && !uri.path.start_with?("//")

    uri.query ? "#{uri.path}?#{uri.query}" : uri.path
  end

  def safe_referer_path
    uri = parse_safe_uri(request.referer)
    return nil unless uri && (uri.host.nil? || uri.host == request.host) && uri.path.match?(%r{\A/posts(?:/|\z)})

    uri.query ? "#{uri.path}?#{uri.query}" : uri.path
  end

  def parse_safe_uri(raw)
    return nil if raw.blank?

    URI.parse(raw.to_s)
  rescue URI::InvalidURIError
    nil
  end
end
