# frozen_string_literal: true

require "rails_helper"

RSpec.describe Post, type: :model do
  def owner_profile
    create(:account).pet_owner_profile
  end

  describe "validations" do
    it "is valid with a title and at least one of the owner's pets" do
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      post = build(:post, pet_owner_profile: profile, pets: [ pet ])

      expect(post).to be_valid
      expect(post.visibility).to eq("private")
    end

    it "requires a title" do
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      post = build(:post, title: nil, pet_owner_profile: profile, pets: [ pet ])

      expect(post).not_to be_valid
      expect(post.errors[:title]).to be_present
    end

    it "requires at least one pet" do
      post = build(:post, pets: [])

      expect(post).not_to be_valid
      expect(post.errors[:base]).to include("Choose at least one pet")
    end

    it "rejects another owner's pet" do
      owner = owner_profile
      other = owner_profile
      foreign_pet = create(:pet, pet_owner_profile: other)
      post = build(:post, pet_owner_profile: owner, pets: [ foreign_pet ])

      expect(post).not_to be_valid
      expect(post.errors[:pets]).to be_present
    end
  end

  # Issue #19: a post covers a start and end date.
  describe "date range" do
    def post_from(start_date, end_date)
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      build(:post, pet_owner_profile: profile, pets: [ pet ], start_date: start_date, end_date: end_date)
    end

    around do |example|
      travel_to(Date.new(2026, 12, 15)) { example.run }
    end

    it "requires start and end dates" do
      post = post_from(nil, nil)

      expect(post).not_to be_valid
      expect(post.errors[:start_date]).to include("can't be blank")
      expect(post.errors[:end_date]).to include("can't be blank")
    end

    it "rejects an end before the start" do
      post = post_from(Date.new(2026, 12, 22), Date.new(2026, 12, 20))

      expect(post).not_to be_valid
      expect(post.errors.full_messages).to include("End date must be on or after the start date")
    end

    it "allows a one-day range that starts and ends on the same day" do
      expect(post_from(Date.new(2026, 12, 20), Date.new(2026, 12, 20))).to be_valid
    end

    it "rejects a start in the past" do
      post = post_from(Date.new(2026, 12, 10), Date.new(2026, 12, 12))

      expect(post).not_to be_valid
      expect(post.errors.full_messages).to include("Start date can't be in the past")
    end

    it "allows a start of today" do
      expect(post_from(Date.new(2026, 12, 15), Date.new(2026, 12, 16))).to be_valid
    end

    # Issue #158: at 7pm Central it is already Dec 16 in UTC, which made today count as past.
    it "accepts today's start date at 7pm Central" do
      travel_to central_time("2026-12-15 19:00")
      expect(post_from(Date.new(2026, 12, 15), Date.new(2026, 12, 16))).to be_valid
    end

    it "still lets an owner edit a post whose start date has passed" do
      post = post_from(Date.new(2026, 12, 20), Date.new(2026, 12, 22))
      post.save!

      # A day after the post started. No block, since the around hook already froze time.
      travel_to Date.new(2026, 12, 21)
      expect(post.update(title: "Long weekend care")).to be(true)
    end

    # AGENTS.md rule 9: the model rule is backed by a database constraint.
    it "has a database check that the end is not before the start" do
      post = post_from(Date.new(2026, 12, 20), Date.new(2026, 12, 22))
      post.save!

      expect { post.update_column(:end_date, Date.new(2026, 12, 19)) }
        .to raise_error(ActiveRecord::StatementInvalid, /posts_end_date_not_before_start_date/)
    end

    it "lets the database keep older posts that have no dates" do
      post = post_from(Date.new(2026, 12, 20), Date.new(2026, 12, 22))
      post.save!

      expect { post.update_columns(start_date: nil, end_date: nil) }.not_to raise_error
    end

    it "counts days inclusively" do
      expect(post_from(Date.new(2026, 12, 20), Date.new(2026, 12, 22)).duration_days).to eq(3)
      expect(post_from(Date.new(2026, 12, 20), Date.new(2026, 12, 20)).duration_days).to eq(1)
    end

    # From review on !17: older posts can have no dates.
    it "has no duration without both dates" do
      expect(post_from(nil, nil).duration_days).to be_nil
      expect(post_from(Date.new(2026, 12, 20), nil).duration_days).to be_nil
    end

    it "describes the range with its day count" do
      expect(post_from(Date.new(2026, 12, 20), Date.new(2026, 12, 22)).date_range_text)
        .to eq("Dec 20 - Dec 22 (3 days)")
      expect(post_from(Date.new(2026, 12, 20), Date.new(2026, 12, 20)).date_range_text)
        .to eq("Dec 20 - Dec 20 (1 day)")
    end
  end

  # Issue #22: a post is tagged with one service type.
  describe "service type" do
    def post_with(service_type)
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      build(:post, pet_owner_profile: profile, pets: [ pet ], service_type: service_type)
    end

    it "service type is one of sitting, walking, feeding, grooming, boarding, other" do
      expect(Post::SERVICE_TYPES).to eq(%w[sitting walking feeding grooming boarding other])
      Post::SERVICE_TYPES.each { |type| expect(post_with(type)).to be_valid }

      post = post_with("dancing")
      expect(post).not_to be_valid
      expect(post.errors[:service_type]).to include("is not included in the list")
    end

    it "requires a service type with a single error" do
      post = post_with(nil)

      expect(post).not_to be_valid
      expect(post.errors.full_messages_for(:service_type)).to eq([ "Service type can't be blank" ])
    end

    it "has a readable name for display" do
      expect(post_with("walking").service_type_name).to eq("Walking")
    end

    # AGENTS.md rule 9: the select's options are also enforced by the database.
    it "has a database check limiting service types to the list" do
      post = post_with("walking")
      post.save!

      expect { post.update_column(:service_type, "dancing") }
        .to raise_error(ActiveRecord::StatementInvalid, /posts_service_type_in_list/)
    end
  end

  # Issue #21: where care happens.
  describe "place" do
    def post_at(place, name: nil, address: nil)
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      build(:post, pet_owner_profile: profile, pets: [ pet ], place: place, place_name: name, place_address: address)
    end

    it "place is one of owner_home, sitter_home, boarding_site" do
      expect(Post::PLACES).to eq(%w[owner_home sitter_home boarding_site])
      expect(post_at("owner_home")).to be_valid
      expect(post_at("sitter_home")).to be_valid
      expect(post_at("boarding_site", name: "Happy Paws", address: "123 Main St")).to be_valid

      post = post_at("the_moon")
      expect(post).not_to be_valid
      expect(post.errors[:place]).to include("is not included in the list")
    end

    it "requires a place with a single error" do
      post = post_at(nil)

      expect(post).not_to be_valid
      expect(post.errors.full_messages_for(:place)).to eq([ "Place can't be blank" ])
    end

    it "boarding site requires a name and address" do
      [ [ nil, "123 Main St" ], [ "Happy Paws", nil ], [ " ", " " ] ].each do |name, address|
        post = post_at("boarding_site", name: name, address: address)

        expect(post).not_to be_valid
        expect(post.errors.full_messages).to include("Boarding site needs a name and address")
      end
    end

    it "drops a boarding name and address when the place is a home" do
      post = post_at("owner_home", name: "Happy Paws", address: "123 Main St")
      post.validate

      expect([ post.place_name, post.place_address ]).to eq([ nil, nil ])
    end

    it "describes the place for display" do
      expect(post_at("owner_home").place_text).to eq("Owner's home")
      expect(post_at("sitter_home").place_text).to eq("Sitter's home")
      expect(post_at("boarding_site", name: "Happy Paws", address: "123 Main St").place_text)
        .to eq("Happy Paws, 123 Main St")
    end

    # AGENTS.md rule 9: the select's options and the boarding rule are also enforced by the database.
    it "has a database check limiting places to the list" do
      post = post_at("owner_home")
      post.save!

      expect { post.update_column(:place, "the_moon") }
        .to raise_error(ActiveRecord::StatementInvalid, /posts_place_in_list/)
    end

    it "has a database check that a boarding site has a name and address" do
      post = post_at("owner_home")
      post.save!

      expect { post.update_column(:place, "boarding_site") }
        .to raise_error(ActiveRecord::StatementInvalid, /posts_boarding_site_has_name_and_address/)
    end
  end

  describe "instructions" do
    def post_with_instructions(text, notes: "Allergic to chicken")
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile, care_notes: notes)
      build(:post, pet_owner_profile: profile, pets: [ pet ], instructions: text)
    end

    it "instructions are at most 2,000 characters" do
      expect(post_with_instructions("a" * 2000)).to be_valid

      post = post_with_instructions("a" * 2001)
      expect(post).not_to be_valid
      expect(post.errors.full_messages_for(:instructions))
        .to eq([ "Instructions are too long (maximum is 2000 characters)" ])
    end

    it "does not require instructions" do
      expect(post_with_instructions(nil)).to be_valid
    end

    it "shows care notes for each pet on the post" do
      profile = owner_profile
      mowgli = create(:pet, pet_owner_profile: profile, name: "Mowgli", care_notes: "Allergic to chicken")
      baloo = create(:pet, pet_owner_profile: profile, name: "Baloo", care_notes: "Needs a walk at noon")
      no_notes = create(:pet, pet_owner_profile: profile, name: "Bagheera", care_notes: nil)
      post = build(:post, pet_owner_profile: profile, pets: [ mowgli, baloo, no_notes ])
      expect(post.pet_care_notes)
        .to contain_exactly([ "Mowgli", "Allergic to chicken" ], [ "Baloo", "Needs a walk at noon" ])
    end
  end

  describe "quoted price" do
    def priced_post(price, unit = "total", start_date: Date.new(2026, 12, 20), end_date: Date.new(2026, 12, 22))
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      build(:post, pet_owner_profile: profile, pets: [ pet ], start_date: start_date, end_date: end_date,
                   quoted_price: price, price_unit: unit)
    end

    around do |example|
      travel_to(Date.new(2026, 12, 1)) { example.run }
    end

    it "quoted price is positive and stored in cents" do
      expect(priced_post("120").quoted_price_cents).to eq(12_000)
      expect(priced_post("40.50").quoted_price_cents).to eq(4050)

      [ "0", "-5" ].each do |price|
        post = priced_post(price)
        expect(post).not_to be_valid
        expect(post.errors.full_messages).to include("Price must be greater than 0")
      end
    end

    it "does not require a price" do
      post = priced_post("", "")
      expect(post).to be_valid
      expect(post.quoted_price_cents).to be_nil
      expect(post.price_unit).to be_nil
    end

    it "price unit is total or per day" do
      expect(priced_post("40", "per_day")).to be_valid
      expect(priced_post("40", "per_week")).not_to be_valid
      expect(priced_post("40", "")).not_to be_valid
    end

    it "rejects a price that is not a number" do
      post = priced_post("abc")
      expect(post).not_to be_valid
      expect(post.errors.full_messages).to include("Price is not a number")
    end

    it "per-day price totals across the date range" do
      expect(priced_post("40", "per_day").total_price_cents).to eq(12_000)
      expect(priced_post("120", "total").total_price_cents).to eq(12_000)
    end

    it "describes the price for display" do
      expect(priced_post("120", "total").price_text).to eq("$120 total")
      expect(priced_post("40", "per_day").price_text).to eq("$40/day ($120 total)")
      expect(priced_post("40.50", "per_day").price_text).to eq("$40.50/day ($121.50 total)")
      expect(priced_post("", "").price_text).to be_nil
    end

    it "shows a saved price in dollars on the edit form" do
      whole = priced_post("120")
      whole.save!
      cents = priced_post("40.50", "per_day")
      cents.save!

      expect(Post.find(whole.id).quoted_price).to eq("120")
      expect(Post.find(cents.id).quoted_price).to eq("40.50")
      expect(Post.new.quoted_price).to be_nil
    end

    it "shows only the per-day rate on an older post without dates" do
      post = priced_post("40", "per_day")
      post.save!
      post.update_columns(start_date: nil, end_date: nil)

      expect(post.total_price_cents).to be_nil
      expect(post.price_text).to eq("$40/day")
      expect(Post.new.total_price_cents).to be_nil
    end

    # Review on !31: only "per_day" multiplies by the days.
    it "has no total for a unit it doesn't know" do
      post = priced_post("40", "per_day")
      post.price_unit = "weekly"

      expect(post.total_price_cents).to be_nil
    end

    it "has database checks for a positive price and the unit list" do
      post = priced_post("120")
      post.save!

      # Each check in its own savepoint, since a failed statement aborts the surrounding transaction.
      expect { Post.transaction(requires_new: true) { post.update_column(:quoted_price_cents, 0) } }
        .to raise_error(ActiveRecord::StatementInvalid, /posts_quoted_price_positive/)
      expect { Post.transaction(requires_new: true) { post.update_column(:price_unit, "per_week") } }
        .to raise_error(ActiveRecord::StatementInvalid, /posts_price_unit_in_list/)
    end
  end

  describe "associations" do
    # Issue #155: the sitter keeps a record of a pending offer whose post was deleted.
    it "deleting a post withdraws its pending offers and keeps a record for the sitter" do
      post_record = create(:offer).post
      post_record.update!(title: "Weekend care")
      pending = post_record.offers.first
      declined = create(:offer, post: post_record, status: "declined")

      post_record.destroy

      expect(pending.reload).to have_attributes(status: "withdrawn", post_id: nil, post_title: "Weekend care")
      expect(Offer.exists?(declined.id)).to be(false)
    end

    it "a booked post can't be deleted and keeps its offer and booking" do
      offer = create(:offer)
      booking = Booking.accept!(offer)
      booked_post = offer.post

      expect(booked_post).not_to be_deletable
      expect(booked_post.destroy).to be(false)
      expect(booked_post.errors.full_messages).to include("A booked post can't be deleted")
      expect(Post.exists?(booked_post.id)).to be(true)
      expect(Booking.exists?(booking.id)).to be(true)
      expect(offer.reload.status).to eq("accepted")
    end

    it "an open post can be deleted" do
      expect(create(:offer).post).to be_deletable
    end

    it "removing the owner's profile still removes their booked posts" do
      offer = create(:offer)
      Booking.accept!(offer)

      offer.post.pet_owner_profile.destroy!

      expect(Post.exists?(offer.post_id)).to be(false)
    end

    it "counts its pending offers for the delete warning" do
      post_record = create(:offer).post
      create(:offer, post: post_record, status: "declined")

      expect(post_record.delete_confirmation).to eq("Delete this post? 1 pending offer will be withdrawn.")
      create(:offer, post: post_record)
      expect(post_record.delete_confirmation).to eq("Delete this post? 2 pending offers will be withdrawn.")
    end

    it "keeps the plain delete warning with no pending offers" do
      profile = owner_profile
      post_record = create(:post, pet_owner_profile: profile, pets: [ create(:pet, pet_owner_profile: profile) ])

      expect(post_record.delete_confirmation).to eq("Delete this post?")
    end

    it "belongs to an owner profile and keeps the tagged pets" do
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      post = create(:post, pet_owner_profile: profile, pets: [ pet ])

      expect(post.pet_owner_profile).to eq(profile)
      expect(post.pets).to include(pet)
      expect(profile.posts).to include(post)
    end

    it "a post has many care tasks" do
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      post = create(:post, pet_owner_profile: profile, pets: [ pet ])
      task = create(:care_task, pet: pet, name: "Feed", times_per_day: 2)

      post.care_tasks << task
      expect(post.care_tasks).to include(task)
      expect(task.posts).to include(post)
    end

    it "purges care tasks for pets that are no longer selected for the post" do
      profile = owner_profile
      pet1 = create(:pet, pet_owner_profile: profile, name: "Mowgli")
      pet2 = create(:pet, pet_owner_profile: profile, name: "Baloo")
      task1 = create(:care_task, pet: pet1, name: "Walk")
      task2 = create(:care_task, pet: pet2, name: "Honey")

      post = create(:post, pet_owner_profile: profile, pets: [ pet1, pet2 ])
      post.care_tasks << [ task1, task2 ]
      expect(post.care_tasks).to match_array([ task1, task2 ])

      # Update post removing pet2
      post.update!(pets: [ pet1 ])
      expect(post.reload.care_tasks).to eq([ task1 ])
      expect(CareTask.exists?(task2.id)).to be(true)
    end
  end

  # Issue #27: Browse open care requests
  describe ".open" do
    include ActiveSupport::Testing::TimeHelpers

    it "open scope returns published posts with future dates, newest first" do
      travel_to Date.parse("2026-12-15") do
        profile = owner_profile
        pet = create(:pet, pet_owner_profile: profile)

        post1 = create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                              start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-22"),
                              created_at: 2.hours.ago)
        post2 = create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                              start_date: Date.parse("2026-12-16"), end_date: Date.parse("2026-12-18"),
                              created_at: 1.hour.ago)

        private_post = create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "private",
                                     start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-22"))

        past_post = create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                                  start_date: Date.parse("2026-12-16"), end_date: Date.parse("2026-12-18"))
        past_post.update_columns(start_date: Date.parse("2026-12-10"), end_date: Date.parse("2026-12-14"))

        expect(Post.open).to eq([ post2, post1 ])
        expect(Post.open).not_to include(private_post)
        expect(Post.open).not_to include(past_post)
      end
    end

    # Issue #158: a post ending today stays on Browse until the Central day is over.
    it "open includes a post ending today in the evening" do
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      today_only = travel_to(central_time("2026-12-15 08:00")) do
        create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                      start_date: Date.parse("2026-12-15"), end_date: Date.parse("2026-12-15"))
      end

      travel_to(central_time("2026-12-15 19:00")) do
        expect(Post.open).to include(today_only)
      end
    end

    # Issue #110: a booked post has a sitter, so it leaves Browse.
    it "leaves out booked posts" do
      offer = create(:offer)
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      open_post = create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public")
      Booking.accept!(offer)

      expect(Post.open).to include(open_post)
      expect(Post.open).not_to include(offer.post)
    end
  end

  # Issue #31: a booked post stays published.
  describe "booking" do
    it "cannot unpublish once booked" do
      offer = create(:offer)
      post = offer.post
      Booking.accept!(offer)

      post.visibility = "private"
      expect(post).not_to be_valid
      expect(post.errors[:base]).to include("A booked post can't be unpublished")
      expect(post.reload.visibility).to eq("public")
    end

    it "is open until an offer is accepted" do
      offer = create(:offer)

      expect(offer.post).not_to be_booked
      expect(offer.post.booking_status).to eq("Open")
      Booking.accept!(offer)
      expect(offer.post.reload.booking_status).to eq("Booked")
    end
  end

  # Issue #26: Publish a post
  describe "publishing" do
    def post_with_pet(**attrs)
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      create(:post, pet_owner_profile: profile, pets: [ pet ], **attrs)
    end

    it "published scope excludes private posts" do
      private_post = post_with_pet
      public_post = post_with_pet(visibility: "public")

      expect(Post.published).to include(public_post)
      expect(Post.published).not_to include(private_post)
    end

    it "can unpublish while open" do
      post = post_with_pet(visibility: "public")

      expect(post.update(visibility: "private")).to be(true)
      expect(post.reload).not_to be_published
    end
  end

  # Issue #39: request an overnight stay as a distinct kind of care.
  describe "overnight stays" do
    def post_with_dates(start_date, end_date, **attrs)
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      build(:post, pet_owner_profile: profile, pets: [ pet ], start_date: start_date, end_date: end_date, **attrs)
    end

    around do |example|
      travel_to(Date.new(2026, 12, 15)) { example.run }
    end

    it "counts nights as days minus one" do
      expect(post_with_dates(Date.new(2026, 12, 20), Date.new(2026, 12, 22)).nights).to eq(2)
      expect(post_with_dates(Date.new(2026, 12, 20), Date.new(2026, 12, 20)).nights).to eq(0)
      expect(post_with_dates(nil, nil).nights).to be_nil
    end

    it "overnight requires at least one night" do
      post = post_with_dates(Date.new(2026, 12, 20), Date.new(2026, 12, 20), overnight: true)

      expect(post).not_to be_valid
      expect(post.errors[:base]).to include("Overnight care needs at least one night")
    end

    it "allows overnight care when the post spans at least one night" do
      post = post_with_dates(Date.new(2026, 12, 20), Date.new(2026, 12, 22),
                             overnight: true, overnight_instructions: "Guest bedroom with her favorite toy")

      expect(post).to be_valid
      expect(post.overnight_text).to eq("Overnight: 2 nights")
    end

    it "formats singular night in overnight_text" do
      post = post_with_dates(Date.new(2026, 12, 20), Date.new(2026, 12, 21), overnight: true)

      expect(post.overnight_text).to eq("Overnight: 1 night")
    end

    it "clears overnight instructions when overnight is false" do
      post = post_with_dates(Date.new(2026, 12, 20), Date.new(2026, 12, 22),
                             overnight: false, overnight_instructions: "Guest bedroom")
      post.valid?

      expect(post.overnight_instructions).to be_nil
      expect(post.overnight_text).to be_nil
    end

    it "limits overnight instructions to 2000 characters" do
      post = post_with_dates(Date.new(2026, 12, 20), Date.new(2026, 12, 22),
                             overnight: true, overnight_instructions: "a" * 2001)

      expect(post).not_to be_valid
      expect(post.errors[:overnight_instructions]).to be_present
    end

    it "overnight care is separate from care tasks" do
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      task = create(:care_task, pet: pet, name: "Morning walk")
      post = create(:post, pet_owner_profile: profile, pets: [ pet ],
                           start_date: Date.new(2026, 12, 20), end_date: Date.new(2026, 12, 22),
                           overnight: true, overnight_instructions: "Guest bedroom with her favorite toy",
                           care_tasks: [ task ])

      expect(post.overnight?).to be(true)
      expect(post.care_tasks).to contain_exactly(task)
      expect(post.care_tasks.map(&:name)).not_to include("Overnight")
    end

    it "enforces overnight night requirement at the database level" do
      post = post_with_dates(Date.new(2026, 12, 20), Date.new(2026, 12, 20))
      post.save!

      expect { post.update_column(:overnight, true) }
        .to raise_error(ActiveRecord::StatementInvalid, /posts_overnight_needs_at_least_one_night/)
    end
  end

  # Issue #35: friends-only posts
  describe "visibility" do
    it "lets a booked post go friends-only, but not private" do
      offer = create(:offer)
      post = offer.post
      Booking.accept!(offer)

      expect(post.update(visibility: "friends_only")).to be(true)
      expect(post.reload).to be_shared
      expect(post.visibility_name).to eq("Friends only")
      expect(post.update(visibility: "private")).to be(false)
    end

    it "is refused by the database when it isn't in the list" do
      profile = owner_profile
      post = create(:post, pet_owner_profile: profile, pets: [ create(:pet, pet_owner_profile: profile) ])

      expect { post.update_column(:visibility, "everyone") }
        .to raise_error(ActiveRecord::StatementInvalid, /posts_visibility_in_list/)
    end
  end

  # Issue #36: Restrict comments
  describe "comment permission" do
    def post_with_pet(**attrs)
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      create(:post, pet_owner_profile: profile, pets: [ pet ], **attrs)
    end

    it "defaults to everyone and allows friends_only and off" do
      post = post_with_pet
      expect(post.comment_permission).to eq("everyone")
      expect(post.update(comment_permission: "friends_only")).to be(true)
      expect(post.update(comment_permission: "off")).to be(true)
    end

    it "rejects unknown comment permissions in model and database" do
      post = post_with_pet
      expect(post.update(comment_permission: "strangers")).to be(false)
      expect do
        post.update_column(:comment_permission, "strangers") # rubocop:disable Rails/SkipsModelValidations
      end.to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  # Issue #50: an optional photo on the post.
  # file_fixture reads from spec/fixtures/files:
  # https://api.rubyonrails.org/classes/ActiveSupport/Testing/FileFixtures.html
  # attach takes an io, a filename and a content type:
  # https://guides.rubyonrails.org/active_storage_overview.html#attaching-file-io-objects
  describe "image" do
    def post_with_pet
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      build(:post, pet_owner_profile: profile, pets: [ pet ])
    end

    def attach_fixture(post, name, content_type)
      post.image.attach(io: file_fixture(name).open, filename: name, content_type: content_type)
    end

    it "accepts JPG, PNG and WebP" do
      { "mowgli.jpg" => "image/jpeg", "mowgli.png" => "image/png", "mowgli.webp" => "image/webp" }.each do |name, type|
        post = post_with_pet
        attach_fixture(post, name, type)

        expect(post).to be_valid, "expected #{name} to be accepted"
      end
    end

    it "rejects other file types" do
      post = post_with_pet
      attach_fixture(post, "notes.txt", "text/plain")

      expect(post).not_to be_valid
      expect(post.errors.full_messages).to include("Image must be a JPG, PNG or WebP")
    end

    it "rejects images over 5 MB" do
      post = post_with_pet
      # JPEG magic bytes, then padding, so only the size is wrong.
      big = StringIO.new("\xFF\xD8\xFF\xE0".b + ("\0" * 6.megabytes))
      post.image.attach(io: big, filename: "big.jpg", content_type: "image/jpeg")

      expect(post).not_to be_valid
      expect(post.errors.full_messages).to include("Image must be under 5 MB")
    end
  end

  # Issue #46: Search care requests
  describe ".search" do
    include ActiveSupport::Testing::TimeHelpers

    it "search matches title, instructions and pet names, case insensitive" do
      profile = owner_profile
      cat = create(:pet, pet_owner_profile: profile, name: "Whiskers")
      dog = create(:pet, pet_owner_profile: profile, name: "Rex")

      title_match = create(:post, pet_owner_profile: profile, pets: [ dog ],
                                  title: "Cat sitting downtown", instructions: "Feed twice")
      instructions_match = create(:post, pet_owner_profile: profile, pets: [ dog ],
                                         title: "Afternoon visit", instructions: "CATnip treat at noon")
      pet_match = create(:post, pet_owner_profile: profile, pets: [ cat ],
                                title: "Afternoon visit", instructions: "Check water bowl")
      other_post = create(:post, pet_owner_profile: profile, pets: [ dog ],
                                 title: "Dog walking", instructions: "Park loop")
      multi_pet = create(:post, pet_owner_profile: profile, pets: [ cat, dog ],
                                title: "Cat and whiskers care", instructions: "Give whiskers treats")

      expect(described_class.search("cat")).to contain_exactly(title_match, instructions_match, multi_pet)
      expect(described_class.search("WHISKERS")).to contain_exactly(pet_match, multi_pet)
      expect(described_class.search("   ")).to include(title_match, instructions_match, pet_match, other_post, multi_pet)
    end

    it "escapes SQL LIKE wildcard characters in queries" do
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile, name: "Mowgli")
      percent_post = create(:post, pet_owner_profile: profile, pets: [ pet ],
                                   title: "100% care", instructions: "Daily check_in")
      other_post = create(:post, pet_owner_profile: profile, pets: [ pet ],
                                 title: "1000 care", instructions: "Daily checkin")

      expect(described_class.search("100%")).to contain_exactly(percent_post)
      expect(described_class.search("check_in")).to contain_exactly(percent_post)
      expect(described_class.search("100%")).not_to include(other_post)
    end

    it "search only returns open posts" do
      travel_to Date.parse("2026-12-15") do
        profile = owner_profile
        pet = create(:pet, pet_owner_profile: profile, name: "Mowgli")

        open_post = create(:post, pet_owner_profile: profile, pets: [ pet ],
                                  visibility: "public", title: "Cat sitting",
                                  start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-22"))
        create(:post, pet_owner_profile: profile, pets: [ pet ],
                      visibility: "private", title: "Cat private draft",
                      start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-22"))
        past_post = create(:post, pet_owner_profile: profile, pets: [ pet ],
                                  visibility: "public", title: "Cat past request",
                                  start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-22"))
        past_post.update_columns(start_date: Date.parse("2026-12-10"), end_date: Date.parse("2026-12-14")) # rubocop:disable Rails/SkipsModelValidations

        booked_post = create(:post, pet_owner_profile: profile, pets: [ pet ],
                                    visibility: "public", title: "Cat booked request",
                                    start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-22"))
        Booking.accept!(create(:offer, post: booked_post))

        expect(described_class.open.search("cat")).to contain_exactly(open_post)
      end
    end
  end

  # Issue #47: Filter care requests
  describe ".filter_by" do
    include ActiveSupport::Testing::TimeHelpers

    it "filters by service, place, date overlap and max price" do
      travel_to Date.parse("2026-12-15") do
        profile = owner_profile
        pet = create(:pet, pet_owner_profile: profile, name: "Mowgli")

        walking = create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                                title: "Weekend walks", service_type: "walking", place: "owner_home",
                                start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-21"),
                                quoted_price: "60", price_unit: "total")
        boarding = create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                                 title: "Holiday boarding", service_type: "boarding", place: "boarding_site",
                                 place_name: "Happy Paws", place_address: "123 Main St",
                                 start_date: Date.parse("2026-12-24"), end_date: Date.parse("2026-12-28"),
                                 quoted_price: "300", price_unit: "total")
        sitting = create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                                title: "Cat sitting", service_type: "sitting", place: "sitter_home",
                                start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-22"),
                                quoted_price: "40", price_unit: "per_day")
        unpriced = create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                                 title: "Unpriced feeding", service_type: "feeding", place: "owner_home",
                                 start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-21"))

        expect(described_class.filter_by(service_type: "walking")).to contain_exactly(walking)
        expect(described_class.filter_by(place: "boarding_site")).to contain_exactly(boarding)
        expect(described_class.filter_by(start_date: "2026-12-21", end_date: "2026-12-25"))
          .to contain_exactly(walking, boarding, sitting, unpriced)
        expect(described_class.filter_by(max_price: "150")).to contain_exactly(walking, sitting)
        expect(described_class.filter_by(max_price: "100")).to contain_exactly(walking)
        expect(described_class.filter_by(start_date: "2026-12-25", end_date: "2026-12-20")).to be_empty
      end
    end

    it "filters combine with search" do
      travel_to Date.parse("2026-12-15") do
        profile = owner_profile
        pet = create(:pet, pet_owner_profile: profile, name: "Mowgli")

        match = create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                              title: "Cat walking", service_type: "walking",
                              start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-21"),
                              quoted_price: "50", price_unit: "total")
        create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                      title: "Cat sitting", service_type: "sitting",
                      start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-21"),
                      quoted_price: "50", price_unit: "total")

        results = described_class.open.search("cat").filter_by(service_type: "walking", max_price: "100")
        expect(results).to contain_exactly(match)
      end
    end

    it "ignores blank filters" do
      travel_to Date.parse("2026-12-15") do
        profile = owner_profile
        pet = create(:pet, pet_owner_profile: profile, name: "Mowgli")
        post = create(:post, pet_owner_profile: profile, pets: [ pet ], visibility: "public",
                             start_date: Date.parse("2026-12-20"), end_date: Date.parse("2026-12-21"))

        expect(described_class.filter_by({})).to include(post)
        expect(described_class.filter_by(service_type: "", place: nil, start_date: "not-a-date", max_price: ""))
          .to include(post)
        expect(described_class.filter_by(max_price: "Infinity")).to include(post)
        expect(described_class.filter_by(max_price: "NaN")).to include(post)
        expect(described_class.filter_by(max_price: "1e200000")).to include(post)
      end
    end
  end

  # Liam's review on !71: cover Post#display_photo precedence and fallback.
  describe "#display_photo" do
    it "prefers the post's own persisted image over a tagged pet's photo" do
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      pet.photo.attach(io: file_fixture("mowgli.png").open, filename: "mowgli.png", content_type: "image/png")
      pet.save!

      post = create(:post, pet_owner_profile: profile, pets: [ pet ])
      post.image.attach(io: file_fixture("mowgli.jpg").open, filename: "mowgli.jpg", content_type: "image/jpeg")
      post.save!

      expect(post.display_photo).to eq(post.image)
      expect(post.display_photo.filename.to_s).to eq("mowgli.jpg")
    end

    it "falls back to the first tagged pet's persisted photo when the post has no image" do
      profile = owner_profile
      first_pet = create(:pet, pet_owner_profile: profile, name: "Milo")
      second_pet = create(:pet, pet_owner_profile: profile, name: "Mowgli")
      second_pet.photo.attach(io: file_fixture("mowgli.png").open, filename: "mowgli.png", content_type: "image/png")
      second_pet.save!

      post = create(:post, pet_owner_profile: profile, pets: [ first_pet, second_pet ])

      expect(post.display_photo).to eq(second_pet.photo)
      expect(post.display_photo.filename.to_s).to eq("mowgli.png")
    end

    it "returns nil when neither the post nor its pets have a persisted photo" do
      profile = owner_profile
      pet = create(:pet, pet_owner_profile: profile)
      post = create(:post, pet_owner_profile: profile, pets: [ pet ])

      expect(post.display_photo).to be_nil
    end
  end
end
