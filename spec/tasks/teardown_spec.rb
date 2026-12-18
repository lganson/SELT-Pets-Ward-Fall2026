# frozen_string_literal: true

require "rails_helper"
require "rake"

# Issue #48: `bin/rails teardown CONFIRM=yes` destroys the Heroku Postgres database, then deletes the app.
# HerokuCli is replaced with a test double, so this spec never touches Heroku:
# https://rspec.info/features/3-13/rspec-mocks/verifying-doubles/instance-doubles/
RSpec.describe "rake teardown" do
  let(:heroku) { instance_double(HerokuCli, destroy_database!: true, destroy_app!: true) }

  # Loads lib/tasks/*.rake once, the same way bin/rails does:
  # https://api.rubyonrails.org/v7.2/classes/Rails/Engine.html#method-i-load_tasks
  before(:all) { Rails.application.load_tasks unless Rake::Task.task_defined?("teardown") }

  before do
    allow(HerokuCli).to receive(:new).and_return(heroku)
    # A Rake task only runs once per process unless it's re-enabled:
    # https://ruby.github.io/rake/Rake/Task.html#method-i-reenable
    Rake::Task["teardown"].reenable
  end

  # Runs the task with these environment variables, as if typed on the command line.
  # stub_const swaps ENV for a plain hash for this example only:
  # https://rspec.info/features/3-13/rspec-mocks/mutating-constants/stub-defined-constant/
  def run_teardown(env)
    stub_const("ENV", ENV.to_hash.merge(env))
    Rake::Task["teardown"].invoke
  end

  it "does nothing without CONFIRM=yes" do
    [ {}, { "CONFIRM" => "no" }, { "CONFIRM" => "YES please" } ].each do |env|
      Rake::Task["teardown"].reenable

      expect { run_teardown(env.merge("HEROKU_APP_NAME" => "pets-ward-test")) }
        .to output(/Run with CONFIRM=yes to tear down/).to_stdout
    end

    expect(HerokuCli).not_to have_received(:new)
  end

  it "calls the Heroku destroy steps in order: database, then app" do
    # .ordered fails the example if the app is deleted before the database:
    # https://rspec.info/features/3-13/rspec-mocks/setting-constraints/message-order/
    expect(heroku).to receive(:destroy_database!).ordered
    expect(heroku).to receive(:destroy_app!).ordered

    expect { run_teardown("CONFIRM" => "yes", "HEROKU_APP_NAME" => "pets-ward-test") }
      .to output(/pets-ward-test was torn down/).to_stdout
    expect(HerokuCli).to have_received(:new).with(app: "pets-ward-test")
  end

  it "stops before deleting anything when HEROKU_APP_NAME is missing" do
    expect { run_teardown("CONFIRM" => "yes", "HEROKU_APP_NAME" => nil) }
      .to raise_error(SystemExit).and output(/Set HEROKU_APP_NAME/).to_stderr
    expect(HerokuCli).not_to have_received(:new)
  end

  it "stops before deleting the app when destroying the database fails" do
    allow(heroku).to receive(:destroy_database!).and_raise(HerokuCli::Error, "heroku addons:destroy failed")

    expect { run_teardown("CONFIRM" => "yes", "HEROKU_APP_NAME" => "pets-ward-test") }
      .to raise_error(HerokuCli::Error).and output(/Destroying the Heroku Postgres database/).to_stdout
    expect(heroku).not_to have_received(:destroy_app!)
  end
end
