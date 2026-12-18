# frozen_string_literal: true

require "webmock/rspec"

# Issue #42: payments are simulated (Req 9d), so no test may reach a real outside service.
# Localhost stays open for headless Chrome in the JS system specs.
WebMock.disable_net_connect!(allow_localhost: true)
