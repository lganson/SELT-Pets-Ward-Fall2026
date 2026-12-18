# frozen_string_literal: true

# Demo data for testers and the TA (issue #25). Safe to run any number of times:
# records are looked up by email / name and only created if missing.
#
#   bin/rails db:seed                                  # locally
#   heroku run rails db:seed -a pets-ward-team3        # on Heroku
#
# Every demo account uses the password below.
DEMO_PASSWORD = "PetsWard2026!" unless defined?(DEMO_PASSWORD)

def seed_account(email:, first_name:, last_name:, owner: false, caretaker: false)
  Account.find_or_create_by!(email: email) do |account|
    account.first_name = first_name
    account.last_name = last_name
    account.password = DEMO_PASSWORD
    account.password_confirmation = DEMO_PASSWORD
    account.role_pet_owner = "1" if owner
    account.role_caretaker = "1" if caretaker
  end
end

def seed_pet(owner, name:, species:, breed: nil, age: nil, care_notes: nil)
  owner.pet_owner_profile.pets.find_or_create_by!(name: name) do |pet|
    pet.species = species
    pet.breed = breed
    pet.age = age
    pet.care_notes = care_notes
  end
end

owner = seed_account(email: "demo_owner@example.com", first_name: "Olivia", last_name: "Owner", owner: true)
seed_account(email: "demo_sitter@example.com", first_name: "Sam", last_name: "Sitter", caretaker: true)
both = seed_account(email: "demo_both@example.com", first_name: "Bailey", last_name: "Both", owner: true, caretaker: true)

seed_pet(owner, name: "Mowgli", species: "Cat", breed: "Tabby", age: 3,
                care_notes: "Feed twice a day. Allergic to chicken.")
seed_pet(owner, name: "Baloo", species: "Dog", breed: "Bernese Mountain Dog", age: 5,
                care_notes: "30 minute walk every morning. Sleeps in the guest room.")
seed_pet(both, name: "Kaa", species: "Snake", breed: "Ball Python", age: 2,
               care_notes: "Feed once a week. Keep the tank at 80F.")

puts "Seeded #{Account.count} accounts and #{Pet.count} pets (password: #{DEMO_PASSWORD})" unless Rails.env.test?
