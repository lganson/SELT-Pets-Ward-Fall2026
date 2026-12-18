# frozen_string_literal: true

require "rails_helper"

# Issue #31: accepting an offer books the post.
RSpec.describe Booking, type: :model do
  let(:offer) { create(:offer) }
  let(:post_record) { offer.post }
  let!(:other_offer) { create(:offer, post: post_record) }

  it "accepting creates a booking and declines the other offers" do
    booking = described_class.accept!(offer)

    expect(booking).to be_persisted
    expect(booking).to have_attributes(post: post_record, offer: offer)
    expect(offer.reload.status).to eq("accepted")
    expect(other_offer.reload.status).to eq("declined")
    expect(post_record.reload).to be_booked
  end

  it "a post can have only one accepted offer" do
    described_class.accept!(offer)

    expect { described_class.accept!(other_offer.reload) }.to raise_error(ActiveRecord::RecordInvalid, /already booked/)
    expect(other_offer.reload.status).to eq("declined")
    expect(described_class.where(post: post_record).count).to eq(1)
  end

  it "only accepts a pending offer" do
    offer.update!(status: "declined")

    expect { described_class.accept!(offer) }.to raise_error(ActiveRecord::RecordInvalid, /no longer pending/)
    expect(post_record.reload).not_to be_booked
  end

  it "has a unique index so a post can't be booked twice" do
    described_class.accept!(offer)

    expect {
      described_class.new(post: post_record, offer: other_offer).save!(validate: false)
    }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  # Chris's review on !59: deleting the post is refused, so the booking stays.
  it "stays when its post is deleted, and goes when the owner's profile is removed" do
    described_class.accept!(offer)

    expect { post_record.destroy }.not_to change(described_class, :count)
    expect { post_record.pet_owner_profile.destroy! }.to change(described_class, :count).by(-1)
  end

  # Issue #38: the accepted offer's amount is what the owner owes.
  describe "agreed price" do
    before { offer.update_column(:amount_cents, 10_000) }

    it "copies the offer amount as the agreed price" do
      booking = described_class.accept!(offer)

      expect(booking.reload.agreed_price_cents).to eq(10_000)
    end

    it "agreed price is read-only once set" do
      booking = described_class.accept!(offer)

      expect(booking.update(agreed_price_cents: 5_000)).to be(false)
      expect(booking.errors.full_messages).to include("The agreed price can't be changed after acceptance")
      expect(booking.reload.agreed_price_cents).to eq(10_000)
    end

    it "keeps the agreed price when the sitter's offer changes later" do
      booking = described_class.accept!(offer)
      offer.update_column(:amount_cents, 20_000)

      expect(booking.reload.agreed_price_cents).to eq(10_000)
    end

    it "shows the quoted and agreed prices" do
      post_record.update!(quoted_price: "120", price_unit: "total")
      booking = described_class.accept!(offer)

      expect(booking.price_text).to eq("Quoted $120 · Agreed $100")
    end

    it "can be saved again when the agreed price doesn't change" do
      booking = described_class.accept!(offer)

      expect(booking.update(updated_at: 1.minute.from_now)).to be(true)
    end

    it "a booking made before agreed prices shows no price" do
      booking = described_class.accept!(offer)
      booking.update_column(:agreed_price_cents, nil)

      expect(booking.reload.price_text).to be_nil
    end

    it "has a database check that the agreed price is positive" do
      booking = described_class.accept!(offer)

      expect { booking.update_column(:agreed_price_cents, 0) }
        .to raise_error(ActiveRecord::StatementInvalid, /bookings_agreed_price_positive/)
    end
  end

  # Issue #42: the owner settles the agreed price through the simulated gateway from the stay's last day.
  describe "settling" do
    let(:booking) { described_class.accept!(offer) }
    let(:gateway) { class_double(SimulatedPaymentGateway, charge: "SIM-PAY-TEST00000001") }

    before { travel_to(post_record.end_date + 1) }

    it "settles for the agreed price" do
      expect(booking.settle(gateway: gateway)).to be(true)

      expect(gateway).to have_received(:charge).with(10_000).once
      expect(booking.reload).to be_settled
      expect(booking).to have_attributes(payment_reference: "SIM-PAY-TEST00000001", settled_at: Time.current)
      expect(booking.settled_text).to eq("Settled: $100")
    end

    it "settles through the simulated gateway by default" do
      expect(booking.settle).to be(true)
      expect(booking.reload.payment_reference).to start_with("SIM-PAY-")
    end

    it "cannot settle twice" do
      booking.settle(gateway: gateway)

      expect(booking.settle(gateway: gateway)).to be(false)
      expect(booking.errors.full_messages).to include("This booking is already settled")
      expect(gateway).to have_received(:charge).once
    end

    it "stays unsettled if the gateway fails" do
      allow(gateway).to receive(:charge).and_raise(SimulatedPaymentGateway::Unavailable)

      expect(booking.settle(gateway: gateway)).to be(false)
      expect(booking.errors.full_messages).to include("Payment couldn't be completed. Try again later")
      expect(booking.reload).not_to be_settled
    end

    it "not before the stay's last day" do
      travel_to(post_record.end_date - 1)

      expect(booking.settle(gateway: gateway)).to be(false)
      expect(booking.errors.full_messages).to include("You can settle from the stay's last day")
      expect(gateway).not_to have_received(:charge)
      expect(booking.settled_text).to be_nil
    end

    # Issue #157: the post page shows Settle payment only when this is true.
    it "settleable? is true from the stay's last day" do
      expect(booking).to be_settleable

      travel_to(post_record.end_date)
      expect(booking).to be_settleable

      travel_to(post_record.end_date - 1)
      expect(booking).not_to be_settleable
    end

    it "settleable? is false once settled or without an agreed price" do
      booking.settle(gateway: gateway)
      expect(booking).not_to be_settleable

      unpriced = described_class.accept!(create(:offer))
      unpriced.update_column(:agreed_price_cents, nil)
      travel_to(unpriced.post.end_date + 1)
      expect(unpriced).not_to be_settleable
    end

    # Issue #158: at 7pm Central the day before the last day, it is already the last day in UTC.
    it "can't settle the evening before the stay's last day" do
      booking
      travel_to(central_time("#{post_record.end_date - 1} 19:00"))

      expect(booking.settle(gateway: gateway)).to be(false)
      expect(booking.errors.full_messages).to include("You can settle from the stay's last day")
      expect(gateway).not_to have_received(:charge)
    end

    it "can settle on the stay's last day" do
      travel_to(central_time("#{post_record.end_date} 9:00"))

      expect(booking.settle(gateway: gateway)).to be(true)
      expect(booking.reload).to be_settled
    end

    it "needs an agreed price" do
      booking.update_column(:agreed_price_cents, nil)

      expect(booking.reload.settle(gateway: gateway)).to be(false)
      expect(booking.errors.full_messages).to include("This booking has no agreed price to settle")
      expect(gateway).not_to have_received(:charge)
    end

    # One database error per example: Postgres aborts the test transaction after the first.
    it "has a unique index on the payment reference" do
      booking.settle(gateway: gateway)
      other = described_class.accept!(create(:offer))

      expect { other.update_columns(settled_at: Time.current, payment_reference: booking.payment_reference) }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "has a database check that the settled time and reference are set together" do
      expect { booking.update_columns(settled_at: Time.current) }
        .to raise_error(ActiveRecord::StatementInvalid, /bookings_settled_with_reference/)
    end
  end
end
