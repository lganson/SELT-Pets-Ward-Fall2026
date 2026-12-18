# frozen_string_literal: true

# Issue #49: who can do what with a pet.
# - the owner can view, edit, remove and share it
# - a co-manager (an accepted PetCollaboration) can view and edit it
# - a pending share, or anyone else, gets nothing
# Pundit policies are plain Ruby classes with one question method per action:
# https://github.com/varvet/pundit#policies
class PetPolicy
  attr_reader :account, :pet

  # Pundit passes the logged in account (pundit_user in ApplicationController) and the pet.
  def initialize(account, pet)
    @account = account
    @pet = pet
  end

  def show?
    owner? || co_manager?
  end

  def update?
    owner? || co_manager?
  end

  # The edit form uses the same rule as saving it.
  def edit?
    update?
  end

  # Only the owner can remove the pet.
  def destroy?
    owner?
  end

  # Sharing the pet and revoking a share are both owner-only.
  def share?
    owner?
  end

  private

  def owner?
    pet.present? && pet.owned_by?(account)
  end

  def co_manager?
    pet.present? && pet.co_managed_by?(account)
  end
end
