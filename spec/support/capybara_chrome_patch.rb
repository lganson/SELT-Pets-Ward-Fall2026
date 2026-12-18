# frozen_string_literal: true

# Chrome 158+ rejects '*' as an origin for Storage.clearDataForOrigin.
# Capybara 3.40 passes origin: '*' in ChromeDriver#reset!.
# This patch rescues the invalid argument error for '*' so teardown succeeds.
module CapybaraChromeDriverStoragePatch
  def reset!
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError => e
    raise unless e.message.include?("not a valid URL")

    begin
      @browser.manage.delete_all_cookies
    rescue Selenium::WebDriver::Error::WebDriverError
      nil
    end
  end
end

if defined?(Capybara::Selenium::Driver::ChromeDriver)
  Capybara::Selenium::Driver::ChromeDriver.prepend(CapybaraChromeDriverStoragePatch)
end
