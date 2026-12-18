# frozen_string_literal: true

# Issue #158: our users are on Central time, so tests set the clock to a Central wall-clock time.
# The zone is named here on purpose, not taken from Time.zone, so a test still means
# "7pm in Iowa" even if the app's zone setting is wrong.
module CentralTimeHelpers
  CENTRAL = ActiveSupport::TimeZone["Central Time (US & Canada)"]

  # e.g. central_time("2026-12-15 19:00"), which is 01:00 the next day in UTC.
  def central_time(text)
    CENTRAL.parse(text)
  end
end

RSpec.configure do |config|
  config.include CentralTimeHelpers
end
