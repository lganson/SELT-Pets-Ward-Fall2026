# frozen_string_literal: true

require "rails_helper"

# Demo seed data for testers and the TA (issue #25, task #64).
RSpec.describe "db/seeds.rb" do
  def load_seeds
    load Rails.root.join("db/seeds.rb")
  end

  it "creates demo owner, sitter and dual-role accounts" do
    load_seeds

    owner = Account.find_by!(email: "demo_owner@example.com")
    sitter = Account.find_by!(email: "demo_sitter@example.com")
    both = Account.find_by!(email: "demo_both@example.com")

    expect(owner.pet_owner_profile).to be_present
    expect(owner.caretaker_profile).to be_nil
    expect(sitter.caretaker_profile).to be_present
    expect(sitter.pet_owner_profile).to be_nil
    expect(both.pet_owner_profile).to be_present
    expect(both.caretaker_profile).to be_present
  end

  it "gives the demo owners pets" do
    load_seeds

    owner_pets = Account.find_by!(email: "demo_owner@example.com").pet_owner_profile.pets
    expect(owner_pets.pluck(:name)).to contain_exactly("Mowgli", "Baloo")
    expect(Account.find_by!(email: "demo_both@example.com").pet_owner_profile.pets).not_to be_empty
  end

  it "lets demo accounts log in with the documented password" do
    load_seeds

    expect(Account.find_by!(email: "demo_owner@example.com").authenticate("PetsWard2026!")).to be_truthy
  end

  it "doesn't create duplicates when run twice" do
    load_seeds

    expect { load_seeds }.not_to change { [ Account.count, PetOwnerProfile.count, CaretakerProfile.count, Pet.count ] }
  end
end
