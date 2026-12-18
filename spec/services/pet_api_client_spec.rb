# frozen_string_literal: true

require "rails_helper"

# Issue #51: the seam around the Pixabay API. WebMock stubs every HTTP call with
# saved JSON responses in spec/fixtures, so tests never hit the real API.
RSpec.describe "PetApiClient" do
  let(:siamese_json) { Rails.root.join("spec/fixtures/pixabay_siamese.json").read }
  let(:empty_json) { Rails.root.join("spec/fixtures/pixabay_empty.json").read }
  let(:pixabay_pattern) { %r{\Ahttps://pixabay\.com/api/\?} }

  def with_env(vars)
    old = vars.keys.to_h { |key| [ key, ENV.fetch(key, nil) ] }
    vars.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
    yield
  ensure
    old.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
  end

  around { |example| with_env("PIXABAY_API_KEY" => "test-pixabay-key") { example.run } }

  it "parses images from the API response" do
    stub_request(:get, pixabay_pattern).to_return(
      status: 200,
      headers: { "Content-Type" => "application/json" },
      body: siamese_json
    )

    result = PetApiClient.search("Siamese")

    expect(result).to be_live
    expect(result.provider).to eq("Pixabay")
    expect(result.images.size).to eq(3)
    expect(result.images.first.url).to eq("https://cdn.pixabay.com/photo/siamese-1_640.jpg")
    expect(result.images.first.alt).to eq("siamese, cat, feline")
    expect(result.images.first.photographer).to eq("cat_photographer")
    expect(result.images.first.page_url).to eq("https://pixabay.com/photos/siamese-cat-1001/")
  end

  it "returns an empty live result when the breed has no hits" do
    stub_request(:get, pixabay_pattern).to_return(
      status: 200,
      headers: { "Content-Type" => "application/json" },
      body: empty_json
    )

    result = PetApiClient.search("Dragon")

    expect(result).to be_live
    expect(result.provider).to eq("Pixabay")
    expect(result.images).to be_empty
  end

  it "caches results for 24 hours" do
    memory_cache = ActiveSupport::Cache::MemoryStore.new
    allow(Rails).to receive(:cache).and_return(memory_cache)

    stub = stub_request(:get, pixabay_pattern).to_return(
      status: 200,
      headers: { "Content-Type" => "application/json" },
      body: siamese_json
    )

    first_result = PetApiClient.search("Siamese")
    second_result = PetApiClient.search("siamese")

    expect(stub).to have_been_requested.once
    expect(second_result.images.map(&:url)).to eq(first_result.images.map(&:url))
  end

  it "falls back to fixture images on error or timeout" do
    failures = [
      -> { stub_request(:get, pixabay_pattern).to_return(status: 503) },
      -> { stub_request(:get, pixabay_pattern).to_return(status: 429) },
      -> { stub_request(:get, pixabay_pattern).to_timeout },
      -> { stub_request(:get, pixabay_pattern).to_return(status: 200, body: "not json") },
      -> { stub_request(:get, pixabay_pattern).to_return(status: 200, body: "[]") },
      -> { stub_request(:get, pixabay_pattern).to_raise(EOFError) }
    ]

    failures.each do |failure|
      WebMock.reset!
      failure.call
      result = PetApiClient.search("Siamese")

      expect(result).not_to be_live
      expect(result.images).not_to be_empty
      expect(result.images).to eq(PetApiClient.sample_images)
    end
  end

  it "falls back to fixture images when the API key is missing" do
    with_env("PIXABAY_API_KEY" => nil) do
      result = PetApiClient.search("Siamese")

      expect(result).not_to be_live
      expect(result.images).to eq(PetApiClient.sample_images)
    end
  end

  it "extracts pet types or breeds from pet tip text" do
    expect(PetApiClient.extract_pet_query("Can Siamese cats eat chocolate?")).to eq("siamese")
    expect(PetApiClient.extract_pet_query("How often should I walk my dog?")).to eq("dog")
    expect(PetApiClient.extract_pet_query("Keep toxic plants out of reach")).to eq("pet")
  end
end
