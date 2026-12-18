# frozen_string_literal: true

# Steps for issue #42, settling a finished booking through the simulated payment gateway.
# "I press" (publish_post_steps.rb) opens @post's page first, so these steps set @post.

Given("{string} has a booking for {string} from {string} to {string}") do |name, title, start_date, end_date|
  @post = published_post_for(account_named(name), title)
  @post.update!(start_date: Date.parse(start_date), end_date: Date.parse(end_date))
end

Given("{string} is the sitter with an agreed price of {int} dollars") do |name, amount|
  sitter = account_named(name, owner: false, sitter: true)
  offer = FactoryBot.create(:offer, post: @post, caretaker_profile: sitter.caretaker_profile, amount: amount.to_s)
  Booking.accept!(offer)
end

Given("the payment gateway is down") do
  allow(SimulatedPaymentGateway).to receive(:charge).and_raise(SimulatedPaymentGateway::Unavailable)
end

Then("I should see a reference starting with {string}") do |prefix|
  expect(page).to have_content(/#{Regexp.escape(prefix)}[A-Z0-9]+/)
end

Then("no real payment should be made") do
  expect(a_request(:any, /.*/)).not_to have_been_made
end

Then("the booking should not be settled") do
  expect(page).to have_no_content("Settled:")
  expect(@post.booking.reload).not_to be_settled
end
