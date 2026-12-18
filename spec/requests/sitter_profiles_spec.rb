# frozen_string_literal: true

require "rails_helper"

# Issue #97: edit or leave a sitter profile.
# Request specs: https://rspec.info/features/7-0/rspec-rails/request-specs/request-spec/
RSpec.describe "Sitter profiles", type: :request do
  let(:account) { create(:account, role_caretaker: "1") }

  describe "PATCH /sitter_profile" do
    it "updates the profile" do
      log_in_as(account)

      patch sitter_profile_path, params: { caretaker_profile: { area: "Coralville" } }

      expect(response).to redirect_to(profile_path)
      expect(account.caretaker_profile.reload.area).to eq("Coralville")
    end

    it "re-renders the form with 422 on invalid input" do
      log_in_as(account)

      patch sitter_profile_path, params: { caretaker_profile: { business_name: "a" * 101 } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(account.caretaker_profile.reload.business_name).to be_nil
    end
  end

  describe "DELETE /sitter_profile" do
    it "destroys the profile" do
      log_in_as(account)

      expect { delete sitter_profile_path }.to change(CaretakerProfile, :count).by(-1)
      expect(response).to redirect_to(profile_path)
    end

    it "redirects to login when logged out" do
      account # create it before the expect block

      expect { delete sitter_profile_path }.not_to change(CaretakerProfile, :count)
      expect(response).to redirect_to(login_path)
    end
  end
end
