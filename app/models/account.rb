# frozen_string_literal: true

# The Account model represents the unified user identity across Pets-Ward.
# It manages core credentials (email, encrypted password), privacy tiers,
# and composable 1-to-1 profile roles (PetOwnerProfile and CaretakerProfile).
class Account < ApplicationRecord
  VALID_PRIVACY_LEVELS = %w[standard strict public].freeze
  # Per-detail privacy settings (issue #16). Friends only means accepted friends (issue #156).
  DETAIL_PRIVACY_SETTINGS = %w[public friends_only private].freeze
  AVATAR_CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze
  MAX_AVATAR_SIZE = 5.megabytes

  # Encrypts password using BCrypt into `password_digest`.
  # Automatically validates presence on create and checks matching password_confirmation.
  has_secure_password

  # Optional profile picture stored via Active Storage (Postgres via active_storage_db).
  has_one_attached :avatar

  # Associations: An account can hold zero or one of each profile type.
  # Profiles are destroyed if the parent account is deleted.
  has_one :pet_owner_profile, dependent: :destroy
  has_one :caretaker_profile, dependent: :destroy
  # Issue #34: comments authored by this account.
  has_many :comments, dependent: :destroy
  has_many :pet_tips, dependent: :destroy # issue #45

  # Titles of this account's Pet Tips chats (the chats themselves live in the browser).
  has_many :chat_threads, dependent: :destroy
  # Issue #33: friend requests this account sent and received. Both go away with the account.
  has_many :sent_friendships, class_name: "Friendship", foreign_key: :requester_id,
           inverse_of: :requester, dependent: :destroy
  has_many :received_friendships, class_name: "Friendship", foreign_key: :addressee_id,
           inverse_of: :addressee, dependent: :destroy

  # Issue #49: pets other owners have shared with this account. Pending shares wait for an Accept;
  # accepted ones make this account a co-manager. Both go away with the account.
  # https://guides.rubyonrails.org/v7.2/association_basics.html#the-has-many-through-association
  has_many :pet_collaborations, dependent: :destroy
  has_many :accepted_pet_collaborations, -> { accepted }, class_name: "PetCollaboration", inverse_of: :account
  has_many :shared_pets, through: :accepted_pet_collaborations, source: :pet

  # Virtual attributes used during registration to capture role choices from form checkboxes.
  attr_accessor :role_pet_owner, :role_caretaker, :roles

  # Virtual attribute used during account updates to verify user password and remove PFP
  attr_accessor :current_password, :skip_current_password_check, :remove_avatar

  # Callbacks to clean inputs and populate defaults before validation runs.
  before_validation :normalize_attributes
  before_validation :set_defaults

  # Automatically instantiate selected profile roles once the account record is persisted.
  after_create :build_selected_profiles

  # --- Validations ---

  # Email: required, case-insensitive unique in DB, and valid format.
  # `allow_blank: true` on format prevents duplicate "is invalid" error when empty.
  validates :email, presence: true,
                    uniqueness: { case_sensitive: false },
                    format: { with: URI::MailTo::EMAIL_REGEXP, allow_blank: true }

  validates :first_name, presence: true
  validates :last_name, presence: true

  # Privacy level: must be one of standard, strict, public
  validates :privacy_level, presence: true, inclusion: { in: VALID_PRIVACY_LEVELS }

  # Phone, address and email privacy: each must be public, friends_only or private
  validates :phone_privacy, :address_privacy, :email_privacy, inclusion: { in: DETAIL_PRIVACY_SETTINGS }

  # Password length & complexity:
  # `allow_nil: true` allows existing accounts to update non-password fields without re-entering password.
  validates :password, length: { minimum: 6 }, allow_nil: true
  validates :password, format: {
    with: /\A(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[^a-zA-Z\d]).+\z/,
    message: "must include at least one uppercase letter, one lowercase letter, one number, and one special character"
  }, allow_nil: true

  # Security rule: Any changes to an account require entering current password
  validate :verify_current_password, on: :update, unless: :skip_current_password_check

  # Enforce business requirement: Sign-up requires selecting at least one profile role.
  validate :must_select_at_least_one_role, on: :create
  validate :avatar_is_acceptable

  # --- Virtual Accessors ---

  # Virtual setter: Accepts a single "name" string (e.g. from sign-up form "Ava Taylor")
  # and splits it into first_name and last_name to satisfy non-null DB columns.
  def name=(full_name)
    parts = full_name.to_s.strip.split(/\s+/, 2)
    self.first_name = parts[0] if parts[0].present?
    self.last_name = parts[1].presence || parts[0] if parts[0].present?
  end

  # Virtual getter: Combines first_name and last_name for display.
  def name
    [ first_name, last_name ].compact.reject(&:blank?).join(" ").strip
  end

  # A detail is always visible to its owner. Anyone else sees it only as its own setting allows
  # (issue #156): public for everyone, friends_only for accepted friends (friends_with? below),
  # private for no one. The account's privacy_level doesn't override this.
  # case/when: https://docs.ruby-lang.org/en/3.4/syntax/control_expressions_rdoc.html#label-case+Expression
  def visible_to?(viewer, detail)
    return true if viewer&.id == id # safe nav

    case public_send("#{detail}_privacy")
    when "public" then true
    when "friends_only" then friends_with?(viewer)
    else false
    end
  end

  # Helper to determine if "Pet Owner" role was chosen on the form.
  def role_pet_owner?
    role_pet_owner == "1" || Array(roles).include?("pet_owner")
  end

  # Helper to determine if "Pet Caretaker" role was chosen on the form.
  def role_caretaker?
    role_caretaker == "1" || Array(roles).include?("caretaker")
  end

  # --- Remember me (issue #14) ---
  # The browser keeps a random token in a signed cookie; only its BCrypt digest is
  # stored here, the same way has_secure_password stores password_digest.

  # Creates a new token, saves its digest (replacing any older one) and returns the token.
  def remember!
    token = SecureRandom.urlsafe_base64(32)
    update_column(:remember_token_digest, BCrypt::Password.create(token, cost: bcrypt_cost))
    token
  end

  # True if the token matches the stored digest.
  def remembered?(token)
    return false if remember_token_digest.blank? || token.blank?

    BCrypt::Password.new(remember_token_digest).is_password?(token)
  end

  # Clears the stored digest so any remember cookie stops working.
  def forget!
    update_column(:remember_token_digest, nil)
  end

  # --- Friends (issue #33) ---

  # Accounts with an accepted friendship with this one, whichever side sent the request.
  # https://guides.rubyonrails.org/v7.2/active_record_querying.html#or-conditions
  def friends
    accepted = Friendship.accepted
    Account.where(id: accepted.where(requester_id: id).select(:addressee_id))
           .or(Account.where(id: accepted.where(addressee_id: id).select(:requester_id)))
  end

  # True once the two accounts are friends. A pending request doesn't count.
  def friends_with?(other)
    return false if other.nil?

    Friendship.accepted.between(self, other).exists?
  end

  # The pending or accepted friendship between this account and other, or nil.
  def friendship_with(other)
    return if other.nil? || other.id == id

    Friendship.between(self, other).first
  end

  # Friends this account and other have in common ("Friends with ..." on a public profile).
  # Never includes either of the two accounts themselves.
  def mutual_friends_with(other)
    return Account.none if other.nil? || other.id == id

    Account.where(id: friends.select(:id))
           .where(id: other.friends.select(:id))
           .where.not(id: [ id, other.id ])
  end

  # Either side can end a friendship (or take back a request).
  def unfriend(other)
    friendship_with(other)&.destroy
  end

  private

  # Matches has_secure_password: the cheapest cost in tests, the normal cost elsewhere.
  def bcrypt_cost
    ActiveModel::SecurePassword.min_cost ? BCrypt::Engine::MIN_COST : BCrypt::Engine.cost
  end

  # Downcase and trim whitespace on email and privacy_level.
  def normalize_attributes
    self.email = email.to_s.strip.downcase if email.present?
    self.privacy_level = privacy_level.to_s.strip.downcase if privacy_level.present?
  end

  # Fallback defaults for required database attributes.
  def set_defaults
    self.privacy_level ||= "standard"
    self.last_name ||= first_name.presence || "Account"
  end

  # Verifies current password before allowing updates to existing account.
  # Checks against password_digest_was if password was changed in memory.
  def verify_current_password
    if current_password.blank?
      errors.add(:current_password, "can't be blank")
    else
      digest_to_check = password_digest_was || password_digest
      is_valid = if digest_to_check.present?
                   BCrypt::Password.new(digest_to_check).is_password?(current_password)
      else
                   authenticate(current_password)
      end
      errors.add(:current_password, "is incorrect") unless is_valid
    end
  rescue BCrypt::Errors::BcryptError
    errors.add(:current_password, "is incorrect")
  end

  # Validation ensuring at least one role is selected on registration.
  def must_select_at_least_one_role
    return if pet_owner_profile.present? || caretaker_profile.present?
    return if role_pet_owner? || role_caretaker?

    errors.add(:base, "Choose at least one: pet owner or pet caretaker")
  end

  # Lifecycle callback: Creates the corresponding profile records chosen during sign-up.
  def build_selected_profiles
    create_pet_owner_profile! if role_pet_owner? && pet_owner_profile.nil?
    create_caretaker_profile! if role_caretaker? && caretaker_profile.nil?
  end

  def avatar_is_acceptable
    return unless avatar.attached?

    errors.add(:avatar, "must be a JPG, PNG or WebP") unless AVATAR_CONTENT_TYPES.include?(avatar.blob.content_type)
    errors.add(:avatar, "must be under 5 MB") if avatar.blob.byte_size > MAX_AVATAR_SIZE
  end
end

# Backward-compatibility alias in case legacy tests or references use `User`
User = Account unless defined?(User)
