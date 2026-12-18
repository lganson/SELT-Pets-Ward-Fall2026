# frozen_string_literal: true

# Issue #48: the one place that shells out to the Heroku CLI, so the teardown task can be tested with a double.
# lib/ is autoloaded by `config.autoload_lib` in config/application.rb:
# https://guides.rubyonrails.org/v7.2/autoloading_and_reloading_constants.html#config-autoload-lib-ignore
class HerokuCli
  # Raised when a heroku command exits non-zero, so later steps never run.
  class Error < StandardError; end

  attr_reader :app

  # runner defaults to Kernel#system. Passing the command as separate words skips the shell,
  # so the app name is never interpreted as shell syntax:
  # https://docs.ruby-lang.org/en/3.3/Kernel.html#method-i-system
  def initialize(app:, runner: Kernel.method(:system))
    raise ArgumentError, "Heroku app name is required" if app.to_s.strip.empty?

    @app = app
    @runner = runner
  end

  # Permanently destroys the app's primary Postgres add-on (attached as DATABASE) and waits for it to finish.
  # https://devcenter.heroku.com/articles/managing-heroku-postgres-using-cli
  def destroy_database!
    run("addons:destroy", "DATABASE", "--app", app, "--confirm", app, "--wait")
  end

  # Permanently deletes the app, which takes its URL offline.
  # https://devcenter.heroku.com/articles/heroku-cli-commands#heroku-apps-destroy
  def destroy_app!
    run("apps:destroy", "--app", app, "--confirm", app)
  end

  private

  # Kernel#system returns true on success, and false or nil on failure.
  def run(command, *args)
    return true if @runner.call("heroku", command, *args)

    raise Error, "heroku #{command} failed for #{app}"
  end
end
