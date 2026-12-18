# frozen_string_literal: true

require "rails_helper"

# The chat a pet tip is shared from: its turns, attached pets and AI visuals.
RSpec.describe PetTipDraft do
  let(:account) { create(:account) }
  let(:profile) { account.pet_owner_profile }

  def pet_with_photo(name, species, owner_profile = profile)
    pet = create(:pet, name: name, species: species, pet_owner_profile: owner_profile)
    pet.photo.attach(io: file_fixture("mowgli.png").open, filename: "#{name}.png", content_type: "image/png")
    pet
  end

  def context(turns: [], pet_ids: [], visuals: [])
    { turns: turns, pet_ids: pet_ids, visuals: visuals }.to_json
  end

  let(:dinner_turns) do
    [ { question: "What should I give my pets for dinner tonight?", answer: "Try a salmon bowl." },
      { question: "I wanna switch it up, give me a new idea", answer: "Serve the kibble in a slow feeder." } ]
  end

  it "offers only the chat's pets this account can see that have a photo" do
    milo = pet_with_photo("Milo", "Dog")
    no_photo = create(:pet, name: "Luna", species: "Cat", pet_owner_profile: profile)
    strangers = pet_with_photo("Rex", "Dog", create(:account).pet_owner_profile)

    draft = described_class.new(context(turns: dinner_turns, pet_ids: [ strangers.id, no_photo.id, milo.id ]), account)

    expect(draft.pets).to eq([ milo ])
    expect(draft.pets_with_ids([ milo.id, strangers.id ])).to eq([ milo ])
  end

  it "titles a dinner chat about a cat and a dog from the whole conversation when Gemini is unavailable" do
    milo = pet_with_photo("Milo", "Dog")
    luna = create(:pet, name: "Luna", species: "Cat", pet_owner_profile: profile)
    allow(PetTipsClient).to receive(:title_for).and_return(nil)

    draft = described_class.new(context(turns: dinner_turns, pet_ids: [ milo.id, luna.id ]), account)

    expect(draft.suggested_title).to eq("Dinner ideas for cats and dogs")
  end

  it "prefers Gemini's summary of the chat" do
    allow(PetTipsClient).to receive(:title_for).and_return("Fresh dinner ideas for cats and dogs")

    draft = described_class.new(context(turns: dinner_turns), account)

    expect(draft.suggested_title).to eq("Fresh dinner ideas for cats and dogs")
    expect(PetTipsClient).to have_received(:title_for).with(turns: dinner_turns, pets: [])
  end

  it "falls back to the first question when the chat has no known topic" do
    allow(PetTipsClient).to receive(:title_for).and_return(nil)

    draft = described_class.new(context(turns: [ { question: "Any fun facts?", answer: "Sure." } ]), account)

    expect(draft.suggested_title).to eq("Any fun facts?")
  end

  it "picks visuals by index, at most four, and ignores bad input" do
    chart = { kind: "chart", data: { type: "bar", title: "T", items: [ { label: "a", value: 1, max: 2 } ] } }
    draft = described_class.new(context(turns: dinner_turns, visuals: Array.new(6) { |i| chart.deep_merge(data: { title: "T#{i}" }) }), account)

    expect(draft.visuals.size).to eq(6)
    expect(draft.visuals_at(%w[0 5 2 2 -1 9 1 3]).map { |v| v.dig("data", "title") }).to eq(%w[T0 T5 T2 T1])
    expect(described_class.new("{not json", account).turns).to eq([])
  end
end
