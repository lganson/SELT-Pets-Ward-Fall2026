# frozen_string_literal: true

require "rails_helper"

# Issue #199 / #200: SVG role icons and compact currency formatting for /profile.
RSpec.describe ProfileIconsHelper, type: :helper do
  describe "#format_cents_compact" do
    it "formats whole-dollar amounts without trailing cents" do
      expect(helper.format_cents_compact(8500)).to eq("$85")
      expect(helper.format_cents_compact(0)).to eq("$0")
      expect(helper.format_cents_compact(nil)).to eq("$0")
    end

    it "keeps cents when the amount is not a whole dollar" do
      expect(helper.format_cents_compact(8550)).to eq("$85.50")
    end
  end

  describe "SVG role icons" do
    it "renders decorative aria-hidden SVGs for owner and sitter roles" do
      expect(helper.profile_owner_icon).to include("<svg", 'aria-hidden="true"', 'stroke="currentColor"')
      expect(helper.profile_sitter_icon).to include("<svg", 'aria-hidden="true"', 'stroke="currentColor"')
    end
  end
end
