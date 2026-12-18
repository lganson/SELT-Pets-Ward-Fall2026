# frozen_string_literal: true

# Issue #42: the app's only payment path. It simulates a charge and returns a reference such as
# "SIM-PAY-4F7K2Q9ZB1XC". It never moves real money or calls an outside service (Req 9d).
# Unavailable is the failure a real gateway could have; tests raise it through a double.
class SimulatedPaymentGateway
  class Unavailable < StandardError; end

  def self.charge(amount_cents)
    raise ArgumentError, "amount must be a positive number of cents" unless amount_cents.is_a?(Integer) && amount_cents.positive?

    "SIM-PAY-#{SecureRandom.alphanumeric(12).upcase}"
  end
end
