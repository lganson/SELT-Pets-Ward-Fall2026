# frozen_string_literal: true

# Issue #48: end-of-project teardown. Destroys the Heroku Postgres database first, then deletes the app.
#
#   HEROKU_APP_NAME=pets-ward-team3 bin/rails teardown CONFIRM=yes
#
# Rake reads NAME=value words after the task name into ENV:
# https://ruby.github.io/rake/doc/command_line_usage_rdoc.html
# Depending on :environment loads the app so HerokuCli autoloads from lib/:
# https://guides.rubyonrails.org/v7.2/command_line.html#custom-rake-tasks
desc "Permanently destroy the Heroku database, then the app (needs CONFIRM=yes and HEROKU_APP_NAME)"
task teardown: :environment do
  # Anything other than exactly "yes" is a dry stop, so a typo can never delete production.
  unless ENV["CONFIRM"] == "yes"
    puts "Run with CONFIRM=yes to tear down"
    next
  end

  app = ENV["HEROKU_APP_NAME"].to_s.strip
  # Kernel#abort prints to stderr and exits non-zero: https://docs.ruby-lang.org/en/3.3/Kernel.html#method-i-abort
  abort "Set HEROKU_APP_NAME to the app you want to tear down" if app.empty?

  heroku = HerokuCli.new(app: app)

  # Database first, so no live data is left behind if deleting the app fails.
  # HerokuCli raises on failure, which stops the task before the next step.
  puts "Destroying the Heroku Postgres database for #{app}..."
  heroku.destroy_database!

  puts "Deleting the Heroku app #{app}..."
  heroku.destroy_app!

  # Newer Heroku URLs add a random suffix to the app name, so the task can't print the live URL.
  # Note it from `heroku apps:info` before running, then check that it no longer loads.
  puts "#{app} was torn down. Check that the live URL no longer loads."
end
