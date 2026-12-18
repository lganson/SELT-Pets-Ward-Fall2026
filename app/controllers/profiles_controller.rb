# frozen_string_literal: true

class ProfilesController < ApplicationController
  before_action :require_login

  # GET /profile
  def show
    @account = current_account
    @owner_profile = @account.pet_owner_profile
    @sitter_profile = @account.caretaker_profile

    load_owner_showcase if @owner_profile.present?
    load_sitter_showcase if @sitter_profile.present?
    load_upcoming_bookings
  end

  private

  def load_owner_showcase
    @owner_pets = @owner_profile.pets.includes(:care_tasks).with_attached_photo.order(:name).limit(6)
    @owner_pets_count = @owner_profile.pets.count
    @owner_posts = @owner_profile.posts.includes({ pets: { photo_attachment: :blob } }, :booking).with_attached_image.order(created_at: :desc).limit(3)
    @owner_posts_count = @owner_profile.posts.count
    @owner_bookings_count = owner_bookings_scope.count
  end

  def load_sitter_showcase
    @sitter_bookings = @sitter_profile.bookings
                                      .includes(post: [ :pets, { image_attachment: :blob }, { pet_owner_profile: :account } ])
                                      .order(created_at: :desc)
                                      .limit(3)
    @sitter_bookings_count = @sitter_profile.bookings.count
    # Liam's review on !70: exclude accepted/withdrawn/orphaned offers before limiting so
    # older pending offers still surface in Sitting activity.
    @sitter_offers = @sitter_profile.offers
                                    .where.not(status: %w[accepted withdrawn])
                                    .where.not(post_id: nil)
                                    .includes(post: [ :pets, { image_attachment: :blob } ])
                                    .order(created_at: :desc)
                                    .limit(3)
    @sitter_offers_count = @sitter_profile.offers.count
    @sitter_settled_earnings_cents = @sitter_profile.bookings.where.not(settled_at: nil).sum(:agreed_price_cents)
    @sitter_reviews = @sitter_profile.reviews
                                     .includes(pet_owner_profile: :account)
                                     .order(created_at: :desc)
                                     .limit(2)
    @sitter_rating_text = @sitter_profile.rating_text
    @sitter_completion = build_sitter_completion(@sitter_profile)
  end

  def build_sitter_completion(sitter)
    steps = [
      {
        key: :bio,
        label: "Introduce yourself",
        done: sitter.bio.present?,
        preview: sitter.bio.to_s.truncate(48),
        anchor: "caretaker_profile_bio"
      },
      {
        key: :services,
        label: "Choose your services",
        done: sitter.services_offered.present?,
        preview: sitter.services_offered.to_s.truncate(48),
        anchor: "caretaker_profile_services_offered"
      },
      {
        key: :area,
        label: "Set your location",
        done: sitter.area.present?,
        preview: sitter.area.to_s,
        anchor: "caretaker_profile_area"
      }
    ]
    completed_count = steps.count { |step| step[:done] }
    {
      steps: steps,
      completed: completed_count,
      total: steps.size,
      percent: ((completed_count.to_f / steps.size) * 100).round,
      complete: completed_count == steps.size
    }
  end

  def load_upcoming_bookings
    today = Date.current
    entries = []
    past_count = 0

    if @owner_profile.present?
      owner_upcoming = owner_bookings_scope
                       .where("posts.end_date >= ? OR posts.end_date IS NULL", today)
                       .includes(post: [ :pets, { image_attachment: :blob } ], offer: { caretaker_profile: :account })
                       .order(Arel.sql("posts.start_date ASC NULLS LAST, bookings.created_at DESC"))
                       .limit(6)
      entries.concat(owner_upcoming.map { |b| { booking: b, role: :owner } })
      past_count += owner_bookings_scope.where("posts.end_date < ?", today).count
    end

    if @sitter_profile.present?
      sitter_upcoming = @sitter_profile.bookings
                                       .joins(:post)
                                       .where("posts.end_date >= ? OR posts.end_date IS NULL", today)
                                       .includes(post: [ :pets, { image_attachment: :blob }, { pet_owner_profile: :account } ])
                                       .order(Arel.sql("posts.start_date ASC NULLS LAST, bookings.created_at DESC"))
                                       .limit(6)
      entries.concat(sitter_upcoming.map { |b| { booking: b, role: :sitter } })
      past_count += @sitter_profile.bookings.joins(:post).where("posts.end_date < ?", today).count
    end

    @upcoming_bookings = entries.sort_by { |e| [ e[:booking].post.start_date || Date.new(9999, 12, 31), e[:booking].id ] }.first(6)
    @past_bookings_count = past_count
  end

  def owner_bookings_scope
    Booking.joins(:post).where(posts: { pet_owner_profile_id: @owner_profile.id })
  end
end
