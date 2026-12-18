# frozen_string_literal: true

# Issue #49: sharing a pet's profile so someone else can help manage it.
# - POST   /pets/:pet_id/collaborations      the owner shares the pet by the other person's email
# - PATCH  /pets/:pet_id/collaborations/:id  the collaborator accepts a pending share
# - DELETE /pets/:pet_id/collaborations/:id  the owner revokes a share, or the collaborator declines or leaves it
class PetCollaborationsController < ApplicationController
  before_action :require_login
  before_action :set_pet

  # POST /pets/:pet_id/collaborations (the "Share pet" form on the pet's page)
  def create
    # policy(...) comes from Pundit::Authorization: https://github.com/varvet/pundit#policies
    return redirect_to(pet_path(@pet), alert: "Only the owner can share this pet") unless policy(@pet).share?

    # Emails are saved lowercase (Account#normalize_attributes), so match them the same way.
    collaborator = Account.find_by(email: params[:email].to_s.strip.downcase)
    return redirect_to(pet_path(@pet), alert: "No account uses that email") unless collaborator

    collaboration = @pet.pet_collaborations.build(account: collaborator)
    if collaboration.save
      redirect_to pet_path(@pet), notice: "#{@pet.name} was shared with #{collaborator.name}. They need to accept it."
    else
      redirect_to pet_path(@pet), alert: collaboration.errors.full_messages.to_sentence
    end
  end

  # PATCH /pets/:pet_id/collaborations/:id. Only the person it was shared with can accept it.
  def update
    collaboration = @pet.pet_collaborations.pending.find_by(id: params[:id], account: current_account)
    return redirect_to(pets_path, alert: "That share wasn't found") unless collaboration

    collaboration.accept!
    redirect_to pets_path, notice: "You can now help manage #{@pet.name}"
  end

  # DELETE /pets/:pet_id/collaborations/:id
  # 303 See Other so the browser follows the redirect with a GET:
  # https://api.rubyonrails.org/v7.2/classes/ActionController/Redirecting.html#method-i-redirect_to
  def destroy
    collaboration = @pet.pet_collaborations.find_by(id: params[:id])

    if collaboration && policy(@pet).share?
      collaboration.destroy
      redirect_to pet_path(@pet), notice: "#{@pet.name} is no longer shared with #{collaboration.account.name}",
                                  status: :see_other
    elsif collaboration && collaboration.account_id == current_account.id
      collaboration.destroy
      redirect_to pets_path, notice: "You're no longer helping manage #{@pet.name}", status: :see_other
    else
      redirect_to pets_path, alert: "That share wasn't found", status: :see_other
    end
  end

  private

  def set_pet
    @pet = Pet.find_by(id: params[:pet_id])
    redirect_to pets_path, alert: "That pet wasn't found" unless @pet
  end
end
