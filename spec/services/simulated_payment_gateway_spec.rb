# frozen_string_literal: true

require "rails_helper"

# Issue #42: the only payment path. It never moves real money or calls an outside service (Req 9d).
RSpec.describe "SimulatedPaymentGateway" do
  subject(:gateway) { SimulatedPaymentGateway }

  it "returns a SIM-PAY reference" do
    reference = gateway.charge(10_000)

    expect(reference).to match(/\ASIM-PAY-[A-Z0-9]{12}\z/)
    expect(gateway.charge(10_000)).not_to eq(reference)
  end

  it "never calls an external service" do
    gateway.charge(10_000)

    expect(a_request(:any, /.*/)).not_to have_been_made
  end

  it "only charges a positive amount" do
    expect { gateway.charge(0) }.to raise_error(ArgumentError)
    expect { gateway.charge(nil) }.to raise_error(ArgumentError)
  end
end
