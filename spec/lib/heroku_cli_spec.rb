# frozen_string_literal: true

require "rails_helper"

# Issue #48: HerokuCli is the one place that shells out to the Heroku CLI.
# The runner is injected, so these examples record the commands instead of running them.
# Flags come from `heroku apps:destroy --help` and `heroku addons:destroy --help`:
# https://devcenter.heroku.com/articles/heroku-cli-commands
RSpec.describe HerokuCli do
  let(:commands) { [] }
  let(:runner) { ->(*command) { commands << command; true } }

  subject(:heroku) { described_class.new(app: "pets-ward-test", runner: runner) }

  describe "#destroy_database!" do
    it "destroys the app's Postgres add-on and waits for it to finish" do
      # DATABASE is the attachment name Heroku gives the primary Postgres add-on:
      # https://devcenter.heroku.com/articles/managing-heroku-postgres-using-cli
      heroku.destroy_database!

      expect(commands).to eq([
        %w[heroku addons:destroy DATABASE --app pets-ward-test --confirm pets-ward-test --wait]
      ])
    end
  end

  describe "#destroy_app!" do
    it "permanently deletes the app" do
      heroku.destroy_app!

      expect(commands).to eq([
        %w[heroku apps:destroy --app pets-ward-test --confirm pets-ward-test]
      ])
    end
  end

  it "raises when a Heroku command fails, so the app is never deleted after a failed database step" do
    failing = described_class.new(app: "pets-ward-test", runner: ->(*) { false })

    expect { failing.destroy_database! }
      .to raise_error(HerokuCli::Error, /heroku addons:destroy failed/)
  end

  it "refuses to run without an app name" do
    expect { described_class.new(app: " ", runner: runner) }
      .to raise_error(ArgumentError, /app name/)
  end
end
