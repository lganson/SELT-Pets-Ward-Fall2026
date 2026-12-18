# frozen_string_literal: true

# travel / travel_to in Cucumber steps (e.g. "return 7 days later").
World(ActiveSupport::Testing::TimeHelpers)

# Issue #158: central_time("2026-12-20 19:00") is that wall-clock time in Iowa. The zone is named
# here on purpose, so the steps still mean Central time even if the app's zone setting is wrong.
module CentralTimeSteps
  def central_time(text)
    ActiveSupport::TimeZone["Central Time (US & Canada)"].parse(text)
  end
end
World(CentralTimeSteps)

After do
  travel_back
end
