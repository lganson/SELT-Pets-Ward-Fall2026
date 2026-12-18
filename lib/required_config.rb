# frozen_string_literal: true

# Checks that the config vars production needs are set, so a Heroku release with a
# missing secret fails at boot with a clear message instead of half-working (issue #25).
module RequiredConfig
  class MissingError < StandardError; end

  VARIABLES = %w[DATABASE_URL SECRET_KEY_BASE].freeze

  # Raises MissingError naming every required variable that is unset or blank.
  def self.check!(env = ENV)
    missing = VARIABLES.select { |name| env[name].to_s.strip.empty? }
    return if missing.empty?

    raise MissingError,
          "Missing required config var(s): #{missing.join(', ')}. " \
          "Set them with `heroku config:set NAME=value`."
  end
end
