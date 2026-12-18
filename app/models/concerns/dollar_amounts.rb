# frozen_string_literal: true

# Formats prices stored in cents for display, e.g. 12000 as "$120" and 4050 as "$40.50".
# Shared by posts (#37 quoted price), offers and bookings (#38 agreed price).
module DollarAmounts
  extend ActiveSupport::Concern

  private

  def dollars(cents)
    ActiveSupport::NumberHelper.number_to_currency(cents / 100.0, precision: (cents % 100).zero? ? 0 : 2)
  end
end
