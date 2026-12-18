# frozen_string_literal: true

require "rails_helper"

RSpec.describe ChatbotVisualRegistry do
  it "registers all 11 visual component types and builds a prompt catalog" do
    expect(described_class.types).to include(
      "daily_plan", "meal_plan", "feeding_calculator", "body_condition",
      "data_chart", "timeline", "diagram", "checklist", "comparison", "steps", "metrics"
    )
    expect(described_class.prompt_catalog).to include("feeding_calculator", "body_condition", "diagram")
  end

  it "sanitizes feeding_calculator with safe bounds and veterinary caveat" do
    block = described_class.sanitize(
      "type" => "feeding_calculator",
      "species" => "dog",
      "pet_name" => "Milo",
      "default_weight_lb" => 60,
      "default_lifestyle" => "neutered_adult",
      "default_kcal_per_cup" => 380
    )

    expect(block).to include(
      type: "feeding_calculator",
      species: "dog",
      pet_name: "Milo",
      default_weight_lb: 60.0,
      default_lifestyle: "neutered_adult",
      default_kcal_per_cup: 380
    )
    expect(block[:caveat]).to include("RER/MER")
  end

  it "sanitizes body_condition with clamped score and medical caveat" do
    block = described_class.sanitize(
      "type" => "body_condition",
      "species" => "cat",
      "highlight_score" => 12,
      "assessment" => "Mildly above ideal"
    )

    expect(block).to include(
      type: "body_condition",
      species: "cat",
      highlight_score: 9,
      assessment: "Mildly above ideal"
    )
    expect(block[:caveat]).to include("palpation")
  end

  it "sanitizes data_chart with reference band and rejects single-point charts" do
    valid = described_class.sanitize(
      "type" => "data_chart",
      "chart_kind" => "line",
      "title" => "Dog Age in Human Years",
      "unit" => "yr",
      "reference_band" => { "min" => 35, "max" => 65, "label" => "Middle age" },
      "points" => [
        { "label" => "1 yr", "value" => 15 },
        { "label" => "5 yr", "value" => 36 },
        { "label" => "10 yr", "value" => 56 }
      ]
    )
    expect(valid[:points].size).to eq(3)
    expect(valid[:reference_band]).to eq(min: 35.0, max: 65.0, label: "Middle age")

    too_short = described_class.sanitize("type" => "data_chart", "points" => [ { "label" => "1", "value" => 10 } ])
    expect(too_short).to be_nil
  end

  it "sanitizes timeline milestones and rejects unsafe diagram SVG paths" do
    timeline = described_class.sanitize(
      "type" => "timeline",
      "title" => "Puppy Vaccine Schedule",
      "milestones" => [
        { "marker" => "6-8 wks", "title" => "First DHPP", "detail" => "Core starter dose", "tone" => "good" },
        { "marker" => "10-12 wks", "title" => "Second DHPP", "detail" => "Booster dose", "tone" => "info" }
      ]
    )
    expect(timeline[:milestones].size).to eq(2)

    diagram = described_class.sanitize(
      "type" => "diagram",
      "title" => "Dog Nail Anatomy",
      "elements" => [
        { "kind" => "path", "d" => "M10 10 L100 100 Z", "tone" => "accent" },
        { "kind" => "path", "d" => "M10 10; alert(1)", "tone" => "danger" },
        { "kind" => "script", "text" => "evil()" }
      ],
      "hotspots" => [
        { "x" => 150, "y" => 120, "label" => "Quick", "detail" => "Avoid cutting the pink blood vessel.", "tone" => "danger" }
      ]
    )
    expect(diagram[:elements].size).to eq(1)
    expect(diagram[:elements].first[:d]).to eq("M10 10 L100 100 Z")
    expect(diagram[:hotspots].first[:label]).to eq("Quick")
  end
end
