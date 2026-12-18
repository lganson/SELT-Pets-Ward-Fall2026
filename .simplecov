# frozen_string_literal: true

# Loaded by every `require "simplecov"` (RSpec, Cucumber and Minitest helpers).
# AGENTS.md rule 7: sprint coverage reports show line and branch coverage.
SimpleCov.configure do
  enable_coverage :branch
end
