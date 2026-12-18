# frozen_string_literal: true

require "rails_helper"

# Issue #30: viewing a published post, sending and withdrawing offers, and My Offers.
RSpec.describe "Offers", type: :request do
  let(:owner) { create(:account, first_name: "Mowgli", email: "mowgli_mom@example.com") }
  let(:published_post) do
    create(:post, title: "Weekend care", visibility: "public", pet_owner_profile: owner.pet_owner_profile,
                  pets: [ create(:pet, pet_owner_profile: owner.pet_owner_profile) ])
  end
  let(:private_post) do
    create(:post, title: "Secret draft", pet_owner_profile: owner.pet_owner_profile,
                  pets: [ create(:pet, pet_owner_profile: owner.pet_owner_profile) ])
  end
  let(:sitter) { create(:account, first_name: "Sam", role_pet_owner: "0", role_caretaker: "1") }
  let(:other_sitter) { create(:account, first_name: "Lee", role_pet_owner: "0", role_caretaker: "1") }

  it "redirects logged-out visitors to the login page" do
    post post_offers_path(published_post), params: { offer: { message: "Hi" } }
    expect(response).to redirect_to(login_path)

    get offers_path
    expect(response).to redirect_to(login_path)
  end

  describe "as a sitter" do
    before { log_in_as(sitter) }

    it "shows a published post with the offer form" do
      get post_path(published_post)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Weekend care")
      expect(response.body).to include("Make an offer")
      expect(response.body).not_to include("Edit post")
    end

    it "still hides a private post" do
      get post_path(private_post)

      expect(response).to have_http_status(:not_found)
      expect(response.body).to include("Post not found")
    end

    it "sends an offer on a published post" do
      expect {
        post post_offers_path(published_post), params: { offer: { message: "Happy to help!", amount: "100" } }
      }.to change(Offer, :count).by(1)

      expect(response).to redirect_to(post_path(published_post))
      follow_redirect!
      expect(response.body).to include("Offer sent")
      expect(response.body).to include("Your offer is pending")
      expect(Offer.last).to have_attributes(caretaker_profile: sitter.caretaker_profile, status: "pending")
    end

    it "does not send an offer on a private post" do
      expect {
        post post_offers_path(private_post), params: { offer: { message: "Hi" } }
      }.not_to change(Offer, :count)

      expect(response).to have_http_status(:not_found)
    end

    it "shows Post not found for a post that doesn't exist" do
      get post_path(id: 0)
      expect(response).to have_http_status(:not_found)

      post post_offers_path(post_id: 0), params: { offer: { message: "Hi" } }
      expect(response).to have_http_status(:not_found)
      expect(response.body).to include("Post not found")
    end

    # Issue #38: the sitter names their price, prefilled with the post's quoted total.
    describe "price" do
      it "prefills Your price with the post's quoted total" do
        published_post.update!(quoted_price: "40", price_unit: "per_day")
        get post_path(published_post)

        expect(response.body).to include("Your price")
        expect(response.body).to match(/name="offer\[amount\]"[^>]*value="120"|value="120"[^>]*name="offer\[amount\]"/)
      end

      it "saves the price the sitter typed" do
        published_post.update!(quoted_price: "120", price_unit: "total")
        post post_offers_path(published_post), params: { offer: { message: "Hi", amount: "100" } }

        expect(Offer.last.amount_cents).to eq(10_000)
      end

      it "needs a price when the post has no quoted price" do
        expect {
          post post_offers_path(published_post), params: { offer: { message: "Hi", amount: "" } }
        }.not_to change(Offer, :count)

        # Same as the other offer errors: back to the post with the reason.
        expect(response).to redirect_to(post_path(published_post))
        follow_redirect!
        expect(response.body).to include("Your price can&#39;t be blank")
      end
    end

    # Issue #38: the agreed price is between the owner and the booked sitter.
    it "only the owner and the booked sitter see the agreed price" do
      published_post.update!(quoted_price: "120", price_unit: "total")
      booked = create(:offer, post: published_post, caretaker_profile: other_sitter.caretaker_profile)
      create(:offer, post: published_post, caretaker_profile: sitter.caretaker_profile)
      Booking.accept!(booked)

      get post_path(published_post)
      expect(response.body).to include("Booked")
      expect(response.body).not_to include("Agreed $100")

      log_in_as(other_sitter)
      get post_path(published_post)
      expect(response.body).to include("Quoted $120 · Agreed $100")

      log_in_as(owner)
      get post_path(published_post)
      expect(response.body).to include("Quoted $120 · Agreed $100")
    end

    it "does not send a second offer on the same post" do
      create(:offer, post: published_post, caretaker_profile: sitter.caretaker_profile)

      expect {
        post post_offers_path(published_post), params: { offer: { message: "Again" } }
      }.not_to change(Offer, :count)

      expect(response).to redirect_to(post_path(published_post))
      follow_redirect!
      expect(response.body).to include("You already made an offer on this post")
    end

    it "lists my offers with their status" do
      create(:offer, post: published_post, caretaker_profile: sitter.caretaker_profile)
      get offers_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Weekend care")
      expect(response.body).to include("Pending")
      expect(response.body).to include("care-task-card__header")
    end

    # Issue #155: the post is gone, so the offer shows what happened instead of a link.
    it "My Offers lists withdrawn offers with the deleted post's title" do
      create(:offer, post: published_post, caretaker_profile: sitter.caretaker_profile)
      published_post.destroy
      get offers_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Withdrawn: the owner deleted Weekend care")
      expect(response.body).not_to include(">Withdraw<")
    end

    # Review on !44: the sitter sees the price they offered, like the owner does on the post page.
    it "shows the price I offered on My Offers" do
      create(:offer, post: published_post, caretaker_profile: sitter.caretaker_profile, amount: "85.50")
      get offers_path

      expect(response.body).to include("$85.50")
    end

    it "shows no price on My Offers for an offer sent before prices" do
      offer = create(:offer, post: published_post, caretaker_profile: sitter.caretaker_profile)
      offer.update_column(:amount_cents, nil)
      get offers_path

      expect(response.body).to include("Weekend care")
      expect(response.body).not_to include("$")
    end

    it "withdraws my pending offer" do
      offer = create(:offer, post: published_post, caretaker_profile: sitter.caretaker_profile)

      expect { delete offer_path(offer) }.to change(Offer, :count).by(-1)
      expect(response).to redirect_to(offers_path)
      expect(response).to have_http_status(:see_other)
    end

    it "withdraws my pending offer from the post page and goes back to the post" do
      offer = create(:offer, post: published_post, caretaker_profile: sitter.caretaker_profile)
      get post_path(published_post)
      expect(response.body).to include("Withdraw")

      expect { delete offer_path(offer), params: { from: "post" } }.to change(Offer, :count).by(-1)
      expect(response).to redirect_to(post_path(published_post))
      follow_redirect!
      expect(response.body).to include("Offer withdrawn", "Make an offer")
    end

    # Chris's review on !59: Dismiss clears a withdrawn offer from My Offers.
    it "dismisses a withdrawn offer from My Offers" do
      offer = create(:offer, post: published_post, caretaker_profile: sitter.caretaker_profile)
      published_post.destroy
      get offers_path
      expect(response.body).to include("Dismiss")

      expect { delete offer_path(offer) }.to change(Offer, :count).by(-1)
      expect(response).to redirect_to(offers_path)
      follow_redirect!
      expect(response.body).to include("Offer dismissed")
      expect(response.body).not_to include("Withdrawn: the owner deleted Weekend care")
    end

    it "shows Dismiss only on withdrawn offers" do
      create(:offer, post: published_post, caretaker_profile: sitter.caretaker_profile)
      get offers_path
      expect(response.body).not_to include("Dismiss")
    end

    # Issue #155: a stale Withdraw click on the post page after the owner deleted the post.
    it "goes back to My Offers when withdrawing from a post that was deleted" do
      offer = create(:offer, post: published_post, caretaker_profile: sitter.caretaker_profile)
      published_post.destroy

      expect { delete offer_path(offer), params: { from: "post" } }.not_to change(Offer, :count)
      expect(response).to redirect_to(offers_path)
      follow_redirect!
      expect(response.body).to include("Only a pending offer can be withdrawn")
    end

    it "cannot withdraw an offer once it is accepted" do
      offer = create(:offer, post: published_post, caretaker_profile: sitter.caretaker_profile, status: "accepted")

      expect { delete offer_path(offer) }.not_to change(Offer, :count)
      expect(response).to redirect_to(offers_path)
    end

    it "only the owner can accept or decline" do
      offer = create(:offer, post: published_post, caretaker_profile: other_sitter.caretaker_profile)

      post offer_booking_path(offer)
      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("Only the post's owner can accept offers")

      patch offer_path(offer), params: { offer: { status: "declined" } }
      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("Only the post's owner can decline offers")

      expect(offer.reload.status).to eq("pending")
      expect(published_post.reload).not_to be_booked
    end

    it "can't offer on a booked post and is told it is booked" do
      Booking.accept!(create(:offer, post: published_post, caretaker_profile: other_sitter.caretaker_profile))

      get post_path(published_post)
      expect(response.body).to include("This post is booked")
      expect(response.body).not_to include("Make an offer")

      expect {
        post post_offers_path(published_post), params: { offer: { message: "Me too" } }
      }.not_to change(Offer, :count)
      follow_redirect!
      expect(response.body).to include("This post is already booked")
    end

    it "cannot withdraw another sitter's offer" do
      offer = create(:offer, post: published_post, caretaker_profile: other_sitter.caretaker_profile)

      expect { delete offer_path(offer) }.not_to change(Offer, :count)
      expect(response).to redirect_to(offers_path)
      expect(response).to have_http_status(:see_other)
      follow_redirect!
      expect(response.body).to include("Offer not found")
    end
  end

  describe "as the post's owner" do
    before { log_in_as(owner) }

    it "shows my published post without the offer form" do
      create(:caretaker_profile, account: owner)
      get post_path(published_post)

      expect(response.body).to include("Edit post")
      expect(response.body).not_to include("Make an offer")
    end

    it "does not let me offer on my own post" do
      create(:caretaker_profile, account: owner)

      expect {
        post post_offers_path(published_post), params: { offer: { message: "Me" } }
      }.not_to change(Offer, :count)
    end

    # Issue #31: the owner answers offers on their post.
    describe "answering offers" do
      let!(:offer) { create(:offer, post: published_post, caretaker_profile: sitter.caretaker_profile) }
      let!(:other_offer) { create(:offer, post: published_post, caretaker_profile: other_sitter.caretaker_profile) }

      it "lists the offers on my post with Accept and Decline" do
        get post_path(published_post)

        expect(response.body).to include("Sam", "Lee", "Happy to help!")
        expect(response.body).to include("Accept", "Decline")
        expect(response.body).to include("Open")
      end

      # Issue #38: the owner compares prices, and the booked post shows what was quoted and agreed.
      it "shows each offer's price and the sitter's business name" do
        offer.update_column(:amount_cents, 10_000)
        other_offer.update_column(:amount_cents, 12_550)
        sitter.caretaker_profile.update!(business_name: "Happy Paws Boarding")
        get post_path(published_post)

        expect(offer_item_html("Sam")).to include("$100", "Happy Paws Boarding")
        expect(offer_item_html("Lee")).to include("$125.50")
      end

      it "shows the quoted and agreed prices once booked" do
        published_post.update!(quoted_price: "120", price_unit: "total")
        offer.update_column(:amount_cents, 10_000)
        post offer_booking_path(offer)
        follow_redirect!

        expect(response.body).to include("Quoted $120 · Agreed $100")
      end

      it "shows only the agreed price when the post had no quote" do
        offer.update_column(:amount_cents, 10_000)
        post offer_booking_path(offer)
        follow_redirect!

        expect(response.body).to include("Agreed $100")
        expect(response.body).not_to include("Quoted")
      end

      it "accepts an offer, books the post and declines the others" do
        post offer_booking_path(offer)

        expect(response).to redirect_to(post_path(published_post))
        follow_redirect!
        expect(response.body).to include("Offer accepted. Your post is booked")
        expect(response.body).to include("Booked")
        expect(offer.reload.status).to eq("accepted")
        expect(other_offer.reload.status).to eq("declined")
      end

      it "declines an offer and leaves the post open" do
        patch offer_path(offer), params: { offer: { status: "declined" } }

        expect(response).to redirect_to(post_path(published_post))
        follow_redirect!
        expect(response.body).to include("Offer declined")
        expect(offer.reload.status).to eq("declined")
        expect(published_post.reload).not_to be_booked
      end

      it "does not accept a second offer once booked" do
        post offer_booking_path(offer)
        post offer_booking_path(other_offer)

        follow_redirect!
        expect(response.body).to include("This post is already booked")
        expect(other_offer.reload.status).to eq("declined")
      end

      it "does not accept an offer I already declined" do
        offer.update!(status: "declined")
        post offer_booking_path(offer)

        follow_redirect!
        expect(response.body).to include("That offer is no longer pending")
        expect(published_post.reload).not_to be_booked
      end

      it "goes back to My Posts with Offer not found for an offer that doesn't exist" do
        post offer_booking_path(offer_id: 0)
        expect(response).to redirect_to(posts_path)
        expect(response).to have_http_status(:see_other)
        follow_redirect!
        expect(response.body).to include("Offer not found")

        patch offer_path(id: 0), params: { offer: { status: "declined" } }
        expect(response).to redirect_to(posts_path)
        expect(response).to have_http_status(:see_other)
        follow_redirect!
        expect(response.body).to include("Offer not found")
      end

      # Issue #155: a stale Accept or Decline click after the owner deleted the post.
      it "treats an offer withdrawn with its deleted post as not found" do
        published_post.destroy
        expect(offer.reload).to be_withdrawn

        post offer_booking_path(offer)
        expect(response).to redirect_to(posts_path)

        patch offer_path(offer), params: { offer: { status: "declined" } }
        expect(response).to redirect_to(posts_path)
        follow_redirect!
        expect(response.body).to include("Offer not found")
      end

      it "only changes an offer's status to declined" do
        patch offer_path(offer), params: { offer: { status: "accepted" } }

        expect(offer.reload.status).to eq("pending")
        expect(published_post.reload).not_to be_booked
      end
    end

    it "sends me to my account to set up a sitter profile before offering or opening My Offers" do
      post post_offers_path(published_post), params: { offer: { message: "Hi" } }
      expect(response).to redirect_to(account_path)

      get offers_path
      expect(response).to redirect_to(account_path)
    end
  end

  # The HTML of one offer in the post page's offer list, found by the sitter's name.
  def offer_item_html(name)
    Nokogiri::HTML(response.body).css("#post-offers li").find { |li| li.text.include?(name) }&.to_html.to_s
  end
end
