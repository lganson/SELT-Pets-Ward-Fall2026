# frozen_string_literal: true

require "rails_helper"

RSpec.describe ChatbotVisuals do
  describe ".for" do
    it "returns a chocolate toxicity bar chart for chocolate questions" do
      visuals = described_class.for("Can cats eat chocolate?")

      expect(visuals[:chart]).to include(
        type: "bar",
        title: "Theobromine Levels by Chocolate Type"
      )
      expect(visuals[:chart][:items].length).to eq(5)
    end

    it "returns an aging curve line chart for human-years questions" do
      visuals = described_class.for("How do dog years compare to human age?")

      expect(visuals[:chart]).to include(
        type: "line",
        title: "Dog & Cat Equivalent Human Age"
      )
      expect(visuals[:chart][:series].length).to eq(2)
    end

    it "returns vital signs, sleep, hydration, exercise, and nutrition charts by topic" do
      expect(described_class.for("What is a normal dog heart rate?")[:chart][:title]).to eq("Normal Resting Vital Signs")
      expect(described_class.for("How many hours should a puppy sleep?")[:chart][:title]).to eq("Average Daily Sleep by Life Stage")
      expect(described_class.for("How much water should my dog drink?")[:chart][:title]).to eq("Daily Water Intake by Body Weight")
      expect(described_class.for("How much daily exercise does a dog need?")[:chart][:title]).to eq("Recommended Daily Activity")
      expect(described_class.for("Best dog diet tips", "Check protein levels")[:chart][:title]).to eq("AAFCO Adult Minimum Nutrient Baselines")
    end

    it "returns an empty hash for general questions without breed or chart matches" do
      expect(described_class.for("How do I greet a shy pet?")).to eq({})
    end

    it "returns Pixabay breed media when PIXABAY_API_KEY is configured and live" do
      image = PetApiClient::Image.new(
        url: "https://cdn.example.com/golden.jpg",
        alt: "Golden Retriever sitting in a park",
        photographer: "Alex",
        page_url: "https://pixabay.com/photos/golden-123/"
      )
      result = PetApiClient::Result.new(images: [ image ], provider: "Pixabay", live: true, query: "Golden Retriever")

      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("PIXABAY_API_KEY", nil).and_return("test-key")
      allow(PetApiClient).to receive(:search).with("Golden Retriever").and_return(result)

      visuals = described_class.for("Tell me about Golden Retrievers")

      expect(visuals[:media]).to eq(
        title: "Golden Retriever",
        caption: "Golden Retriever sitting in a park",
        image_url: "https://cdn.example.com/golden.jpg",
        source_name: "Pixabay · Alex",
        source_url: "https://pixabay.com/photos/golden-123/"
      )
    end

    it "skips unstubbed Wikipedia requests in the test environment" do
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("PIXABAY_API_KEY", nil).and_return(nil)

      expect(described_class.for("Tell me about Golden Retrievers")).not_to have_key(:media)
    end
  end

  it "leaves plan requests to the AI's daily plan instead of a generic activity chart" do
    expect(described_class.for("Draft me up a weight loss plan and exercise routine for my dog")).not_to have_key(:chart)
  end
end
