# frozen_string_literal: true

require "rails_helper"
# Not autoloaded: production.rb requires it directly before the app boots.
require Rails.root.join("lib/required_config").to_s

# RequiredConfig stops a production boot when a config var is missing (issue #25),
# so a bad Heroku release fails loudly instead of half-working.
RSpec.describe RequiredConfig do
  let(:complete_env) { { "DATABASE_URL" => "postgres://example", "SECRET_KEY_BASE" => "abc123" } }

  it "passes when every required variable is set" do
    expect { described_class.check!(complete_env) }.not_to raise_error
  end

  it "fails with a message naming the missing variable" do
    env = complete_env.except("SECRET_KEY_BASE")

    expect { described_class.check!(env) }
      .to raise_error(RequiredConfig::MissingError, /SECRET_KEY_BASE/)
  end

  it "names every missing variable at once" do
    expect { described_class.check!({}) }
      .to raise_error(RequiredConfig::MissingError, /DATABASE_URL.*SECRET_KEY_BASE/)
  end

  it "treats a blank value as missing" do
    env = complete_env.merge("DATABASE_URL" => "  ")

    expect { described_class.check!(env) }
      .to raise_error(RequiredConfig::MissingError, /DATABASE_URL/)
  end
end
