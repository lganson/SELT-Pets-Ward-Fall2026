# frozen_string_literal: true

require "rails_helper"

# The AI visuals a shared pet tip can carry arrive from the browser, so only known shapes survive.
RSpec.describe PetTipVisuals do
  let(:meal_plan) do
    { "type" => "meal_plan", "title" => "Salmon night", "meals" => [
      { "pet_name" => "Milo", "dish" => "Salmon bowl", "tone" => "good", "pet_photo_url" => "/x.png",
        "ingredients" => [ { "name" => "Salmon", "amount" => "1/4 cup" } ] }
    ] }
  end
  let(:bar_chart) do
    { "type" => "bar", "title" => "Sleep by life stage",
      "items" => [ { "label" => "Adult cats", "value" => 15, "max" => 24, "display" => "12–16 hrs", "tone" => "lavender" } ] }
  end

  it "keeps cards, charts and breed photos, re-checked field by field" do
    list = described_class.sanitize_list([
      { "kind" => "card", "data" => meal_plan },
      { "kind" => "chart", "data" => bar_chart },
      { "kind" => "media", "data" => { "title" => "Siamese Cat", "image_url" => "https://upload.wikimedia.org/cat.jpg" } }
    ])

    expect(list.map { |v| v["kind"] }).to eq(%w[card chart media])
    expect(list[0].dig("data", "meals", 0)).not_to have_key("pet_photo_url")
    expect(list[1].dig("data", "items", 0)).to include("label" => "Adult cats", "value" => 15, "tone" => "lavender")
  end

  it "drops private account cards, unknown kinds and malformed visuals" do
    list = described_class.sanitize_list([
      { "kind" => "account_card", "data" => { "type" => "offers_panel" } },
      { "kind" => "card", "data" => { "type" => "offers_panel", "title" => "Your offers" } },
      { "kind" => "chart", "data" => { "type" => "bar", "title" => "No bars", "items" => [] } },
      "not a hash"
    ])

    expect(list).to be_empty
  end

  it "only accepts https breed photos and safe chart tones" do
    media = described_class.sanitize({ "kind" => "media", "data" => { "title" => "Cat", "image_url" => "javascript:alert(1)" } })
    chart = described_class.sanitize({ "kind" => "chart", "data" => bar_chart.merge(
      "items" => [ { "label" => "x", "value" => 1, "max" => 2, "tone" => "red\" onclick=\"x" } ]
    ) })

    expect(media).to be_nil
    expect(chart.dig("data", "items", 0, "tone")).to eq("accent")
  end

  it "keeps a line chart only when every series has a point per label" do
    line = { "type" => "line", "title" => "Age", "x_labels" => %w[1yr 3yr],
             "series" => [ { "name" => "Cat", "color" => "accent", "points" => [ 15, 280 ] },
                           { "name" => "Short", "points" => [ 1 ] } ] }

    data = described_class.sanitize({ "kind" => "chart", "data" => line })["data"]

    expect(data["series"]).to eq([ { "name" => "Cat", "color" => "accent", "points" => [ 15, 100 ] } ])
  end
end
