# frozen_string_literal: true

# isseu 17, care request from an owner.
class Post < ApplicationRecord
  include DollarAmounts

  # Issue #35. Keep in sync with the posts_visibility_in_list database check.
  VISIBILITY_LABELS = { "private" => "Private", "friends_only" => "Friends only", "public" => "Public" }.freeze
  VISIBILITIES = VISIBILITY_LABELS.keys.freeze
  # Issue #36. Keep in sync with the posts_comment_permission_in_list database check.
  COMMENT_PERMISSION_LABELS = {
    "everyone" => "Everyone",
    "friends_only" => "Friends only",
    "off" => "Off"
  }.freeze
  COMMENT_PERMISSIONS = COMMENT_PERMISSION_LABELS.keys.freeze
  # Issue #22. Keep in sync with the posts_service_type_in_list database check.
  SERVICE_TYPES = %w[sitting walking feeding grooming boarding other].freeze
  # Issue #21. Keep in sync with the posts_place_in_list database check.
  PLACE_LABELS = { "owner_home" => "Owner's home", "sitter_home" => "Sitter's home",
                   "boarding_site" => "Boarding site" }.freeze
  PLACES = PLACE_LABELS.keys.freeze

  # Issue #50: photo types and size an owner may upload.
  IMAGE_CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze
  MAX_IMAGE_SIZE = 5.megabytes

  # Issue #99: Edit Post fields that are kept, unsaved, while the owner adds, edits or removes a care task.
  DRAFT_FIELDS = %i[title start_date end_date service_type place place_name place_address instructions
                    quoted_price price_unit overnight overnight_instructions
                    comment_permission].freeze

  belongs_to :pet_owner_profile
  has_many :post_pets, dependent: :destroy
  has_many :pets, through: :post_pets
  has_many :post_care_tasks, dependent: :destroy
  has_many :care_tasks, -> { order("care_tasks.created_at ASC, care_tasks.id ASC") }, through: :post_care_tasks
  # Issue #30: sitters' offers to take this post.
  # Issue #31: the accepted offer, once the owner books the post.
  has_one :booking, dependent: :destroy
  has_many :offers, dependent: :destroy
  # Issue #155: pending offers outlive the post as "withdrawn", so the sitter sees it was deleted.
  # prepend: true runs this before the dependent: :destroy above deletes the post's offers.
  before_destroy :withdraw_pending_offers, prepend: true
  # Chris's review on !59: a booked post keeps its booking, payment, review and care records.
  # Declared after, so its prepend puts it first, before any offer is withdrawn or deleted.
  before_destroy :keep_booked_post, prepend: true
  # Issue #34: comments on the post.
  has_many :comments, -> { order(created_at: :asc, id: :asc) }, dependent: :destroy
  # Issue #50: an optional photo. Active Storage keeps the file (in Postgres via active_storage_db, see storage.yml).
  # https://guides.rubyonrails.org/active_storage_overview.html#has-one-attached
  has_one_attached :image
  validate :image_is_acceptable
  validate :stays_published_once_booked, on: :update

  # Returns the post's own uploaded image if present, otherwise the first tagged pet's photo.
  def display_photo
    return image if image.attached? && image.blob&.persisted?

    pets.find { |pet| pet.photo.attached? && pet.photo.blob&.persisted? }&.photo
  end

  # Issue #27: Browse open care requests. Issue #110: a booked post already has its sitter, so it's left out.
  # where.missing(:booking) keeps only posts with no booking row (a LEFT OUTER JOIN).
  # Issue #35: friends-only posts are open too; PostPolicy::Scope then keeps them for friends only.
  scope :open, -> { shared.where("end_date >= ?", Date.current).where.missing(:booking).order(created_at: :desc) }

  # Issue #46: Keyword search across post title, instructions, and pet names (case-insensitive).
  scope :search, ->(query) {
    term = query.to_s.strip
    return all if term.blank?

    pattern = "%#{sanitize_sql_like(term.downcase)}%"
    left_outer_joins(:pets)
      .where(
        "LOWER(posts.title) LIKE :pattern OR LOWER(COALESCE(posts.instructions, '')) LIKE :pattern OR LOWER(COALESCE(pets.name, '')) LIKE :pattern",
        pattern: pattern
      )
      .distinct
  }

  # Issue #47: Filter open care requests by service type, place, date overlap, and max price.
  scope :filter_by, ->(filters) {
    params = (filters || {}).to_h.symbolize_keys
    rel = all
    rel = rel.where(service_type: params[:service_type]) if SERVICE_TYPES.include?(params[:service_type].to_s)
    rel = rel.where(place: params[:place]) if PLACES.include?(params[:place].to_s)
    rel = rel.filter_by_dates(params[:start_date], params[:end_date])
    rel.filter_by_max_price(params[:max_price])
  }

  scope :filter_by_dates, ->(start_param, end_param) {
    start_date = Post.parse_filter_date(start_param)
    end_date = Post.parse_filter_date(end_param)
    return none if start_date && end_date && start_date > end_date

    rel = all
    rel = rel.where("posts.end_date >= ?", start_date) if start_date
    rel = rel.where("posts.start_date <= ?", end_date) if end_date
    rel
  }

  scope :filter_by_max_price, ->(max_price_param) {
    max_cents = Post.parse_max_price_cents(max_price_param)
    return all unless max_cents

    where(
      "posts.quoted_price_cents IS NOT NULL AND " \
      "(CASE WHEN posts.price_unit = 'per_day' " \
      "THEN posts.quoted_price_cents::numeric * ((posts.end_date - posts.start_date) + 1) " \
      "ELSE posts.quoted_price_cents::numeric END) <= ?",
      max_cents
    )
  }

  def self.parse_filter_date(value)
    return if value.blank?

    Date.iso8601(value.to_s.strip)
  rescue ArgumentError
    nil
  end

  def self.parse_max_price_cents(value)
    return if value.blank?

    amount = BigDecimal(value.to_s.strip)
    return if !amount.finite? || amount.negative? || amount.exponent > 1000

    (amount * 100).round
  rescue ArgumentError
    nil
  end

  # Auto set visibility to private
  before_validation :assign_default_visibility
  after_save :purge_unselected_pet_care_tasks

  # Published means visibility is "public" (see #26). Scopes are reusable queries:
  # https://guides.rubyonrails.org/active_record_querying.html#scopes
  scope :published, -> { where(visibility: "public") }
  # Issue #35: shared with someone, publicly or with friends. Private posts are drafts.
  scope :shared, -> { where(visibility: %w[public friends_only]) }

  validates :title, presence: true # Title cant be blank
  validates :visibility, presence: true, inclusion: { in: VISIBILITIES } # Visibility cannot be blank
  validates :comment_permission, presence: true, inclusion: { in: COMMENT_PERMISSIONS }
  validate :at_least_one_pet
  validate :pets_belong_to_owner

  def comment_permission_name
    COMMENT_PERMISSION_LABELS[comment_permission]
  end

  # Issue #19: date range for the care request.
  validates :start_date, presence: true
  validates :end_date, presence: true
  validate :end_date_not_before_start_date
  # Checked only when the start date is set or changed, so an owner can still edit a post that has already started.
  validate :start_date_not_in_past, if: :will_save_change_to_start_date?

  # Issue #22: service type. allow_blank keeps a missing type to the single "can't be blank" error.
  validates :service_type, presence: true
  validates :service_type, inclusion: { in: SERVICE_TYPES }, allow_blank: true

  # e.g. "Walking"
  def service_type_name
    service_type&.humanize
  end

  # Issue #21: where care happens. Only a boarding site keeps a name and address.
  before_validation :clear_place_details_unless_boarding
  validates :place, presence: true
  validates :place, inclusion: { in: PLACES }, allow_blank: true
  validate :boarding_site_has_name_and_address

  def boarding_site?
    place == "boarding_site"
  end

  # e.g. "Owner's home" or "Happy Paws, 123 Main St"
  def place_text
    return "#{place_name}, #{place_address}" if boarding_site?

    PLACE_LABELS[place]
  end

  # Days of care, counting both the first and last day.
  def duration_days
    return unless start_date && end_date

    (end_date - start_date).to_i + 1
  end

  # Issue #39: overnight stays count nights between the first and last day (days minus one).
  before_validation :clear_overnight_instructions_unless_overnight
  validates :overnight_instructions, length: { maximum: 2000, too_long: "are too long (maximum is %{count} characters)" }
  validate :overnight_requires_at_least_one_night

  def nights
    return unless duration_days

    duration_days - 1
  end

  # e.g. "Overnight: 2 nights". Nil when overnight care is not requested or has no nights.
  def overnight_text
    return unless overnight? && nights&.positive?

    "Overnight: #{nights} #{"night".pluralize(nights)}"
  end

  # Issue #24: free-text instructions for the sitter, up to 2,000 characters.
  # too_long is worded so the full message reads "Instructions are too long (maximum is 2000 characters)".
  validates :instructions, length: { maximum: 2000, too_long: "are too long (maximum is %{count} characters)" }

  # Care notes of each tagged pet that has some, example "Mowgli", "Allergic to chicken".
  def pet_care_notes
    pets.filter_map { |pet| [ pet.name, pet.care_notes ] if pet.care_notes.present? }
  end

  # Issue #30: a published post is visible to other users and takes offers (published means visibility public, see #26).
  def published?
    visibility == "public"
  end

  # Issue #35
  def friends_only?
    visibility == "friends_only"
  end

  def shared?
    published? || friends_only?
  end

  # e.g. "Friends only"
  def visibility_name
    VISIBILITY_LABELS[visibility]
  end

  # Issue #31. Asks the database, so it is right even right after another object booked the post.
  def booked?
    persisted? && Booking.exists?(post_id: id)
  end

  # The owner can delete a post until it's booked.
  def deletable?
    !booked?
  end

  # Issue #155: the Delete post confirmation, e.g. "Delete this post? 1 pending offer will be withdrawn."
  def delete_confirmation
    count = offers.pending.count
    return "Delete this post?" if count.zero?

    "Delete this post? #{count} pending #{'offer'.pluralize(count)} will be withdrawn."
  end

  # "Booked" once an offer is accepted, otherwise "Open".
  def booking_status
    booked? ? "Booked" : "Open"
  end

  # Issue #37: an optional quoted price, stored in cents, for the whole stay or per day.
  # Keep in sync with the posts_quoted_price_positive and posts_price_unit_in_list database checks.
  PRICE_UNIT_LABELS = { "total" => "Total", "per_day" => "Per day" }.freeze
  PRICE_UNITS = PRICE_UNIT_LABELS.keys.freeze

  before_validation :clear_price_unit_without_price
  validates :quoted_price, numericality: { greater_than: 0 }, allow_blank: true
  validates :price_unit, presence: true, inclusion: { in: PRICE_UNITS, allow_blank: true }, if: :quoted_price_cents?

  # The price in dollars as typed on the form, e.g. "120" or "40.50".
  def quoted_price
    return @quoted_price_input if defined?(@quoted_price_input)
    return if quoted_price_cents.nil?

    (quoted_price_cents % 100).zero? ? (quoted_price_cents / 100).to_s : format("%.2f", quoted_price_cents / 100.0)
  end

  # Takes dollars from the form and stores cents. Text that isn't a number is kept for the error message.
  def quoted_price=(value)
    @quoted_price_input = value
    self.quoted_price_cents = (BigDecimal(value.to_s.strip) * 100).round
  rescue ArgumentError
    self.quoted_price_cents = nil
  end

  # The whole stay's price in cents: the quoted price, or the per-day price times the days of care.
  def total_price_cents
    return if quoted_price_cents.nil?
    return quoted_price_cents if price_unit == "total"
    return quoted_price_cents * duration_days if price_unit == "per_day" && duration_days

    nil
  end

  # e.g. "$120 total" or "$40/day ($120 total)". Nil when there is no price.
  def price_text
    return if quoted_price_cents.nil?
    return "#{dollars(quoted_price_cents)} total" if price_unit == "total"

    per_day = "#{dollars(quoted_price_cents)}/day"
    total_price_cents ? "#{per_day} (#{dollars(total_price_cents)} total)" : per_day
  end

  # e.g. "Dec 20 - Dec 22 (3 days)". Nil for posts saved before dates existed.
  def date_range_text
    return if start_date.blank? || end_date.blank?

    days = duration_days
    "#{start_date.strftime('%b %-d')} - #{end_date.strftime('%b %-d')} (#{days} #{'day'.pluralize(days)})"
  end

  def purge_unselected_pet_care_tasks
    post_care_tasks.joins(:care_task).where.not(care_tasks: { pet_id: pet_ids }).destroy_all
    post_care_tasks.reset
    care_tasks.reset
  end

  private

  # Issue #155: keeps each pending offer, now without its post, as a record for the sitter.
  # reset drops any offers already loaded, so dependent: :destroy only finds the rest.
  def withdraw_pending_offers
    offers.pending.update_all(status: "withdrawn", post_id: nil, post_title: title, updated_at: Time.current)
    offers.reset
  end

  # Removing the owner's profile still removes everything, so this only stops deleting the post itself.
  def keep_booked_post
    return if deletable? || destroyed_by_association

    errors.add(:base, "A booked post can't be deleted")
    throw :abort
  end

  # Issue #31: once booked, a post can't go back to private.
  # Issue #35: it can go friends-only, because PostPolicy still lets the booked sitter see it.
  def stays_published_once_booked
    return unless booked? && will_save_change_to_visibility? && !shared?

    errors.add(:base, "A booked post can't be unpublished")
  end

  def clear_price_unit_without_price
    self.price_unit = price_unit.presence
    self.price_unit = nil if quoted_price_cents.nil? && quoted_price.blank?
  end

  def clear_place_details_unless_boarding
    self.place_name = place_name.presence&.strip
    self.place_address = place_address.presence&.strip
    return if boarding_site?

    self.place_name = nil
    self.place_address = nil
  end

  def clear_overnight_instructions_unless_overnight
    self.overnight_instructions = overnight_instructions.presence
    self.overnight_instructions = nil unless overnight?
  end

  def overnight_requires_at_least_one_night
    return unless overnight?
    return if nights&.positive?

    errors.add(:base, "Overnight care needs at least one night")
  end

  def boarding_site_has_name_and_address
    return unless boarding_site?
    return if place_name.present? && place_address.present?

    errors.add(:base, "Boarding site needs a name and address")
  end

  def end_date_not_before_start_date
    return if start_date.blank? || end_date.blank?

    errors.add(:end_date, "must be on or after the start date") if end_date < start_date
  end

  def start_date_not_in_past
    return if start_date.blank?

    errors.add(:start_date, "can't be in the past") if start_date < Date.current
  end

  def assign_default_visibility
    self.visibility = "private" if visibility.blank?
  end

  def at_least_one_pet
    errors.add(:base, "Choose at least one pet") if pets.empty?
  end

  # Issue #50: Active Storage sets content_type from the file's own bytes (Marcel), not just its name,
  # and byte_size from the upload:
  # https://api.rubyonrails.org/classes/ActiveStorage/Blob.html
  def image_is_acceptable
    return unless image.attached?

    errors.add(:image, "must be a JPG, PNG or WebP") unless IMAGE_CONTENT_TYPES.include?(image.blob.content_type)
    errors.add(:image, "must be under 5 MB") if image.blob.byte_size > MAX_IMAGE_SIZE
  end

  def pets_belong_to_owner
    return if pet_owner_profile.blank?
    # Pets tagged in post that DO NOT belong to the owner that posted the post
    foreign_pets = pets.any? { |pet| pet.pet_owner_profile_id != pet_owner_profile_id }
    errors.add(:pets, "must belong to you") if foreign_pets
  end
end
