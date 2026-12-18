# frozen_string_literal: true

require "webmock/cucumber"
# RSpec stubs in steps, e.g. the payment gateway being down (#42).
require "cucumber/rspec/doubles"

# Issue #42: payments are simulated (Req 9d), so no scenario may reach a real outside service.
WebMock.disable_net_connect!(allow_localhost: true)
