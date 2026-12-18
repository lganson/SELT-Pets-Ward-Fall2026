# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.2].define(version: 2026_12_12_130000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "plpgsql"

  create_table "accounts", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "email", null: false
    t.string "password_digest", null: false
    t.string "first_name", null: false
    t.string "last_name", null: false
    t.string "phone_number"
    t.string "privacy_level", default: "standard", null: false
    t.string "remember_token_digest"
    t.string "address"
    t.string "phone_privacy", default: "private", null: false
    t.string "address_privacy", default: "private", null: false
    t.string "email_privacy", default: "private", null: false
    t.index ["email"], name: "index_accounts_on_email", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_db_files", force: :cascade do |t|
    t.string "ref", null: false
    t.binary "data", null: false
    t.datetime "created_at", null: false
    t.index ["ref"], name: "index_active_storage_db_files_on_ref", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "bookings", force: :cascade do |t|
    t.bigint "post_id", null: false
    t.bigint "offer_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "agreed_price_cents"
    t.datetime "settled_at"
    t.string "payment_reference"
    t.index ["offer_id"], name: "index_bookings_on_offer_id", unique: true
    t.index ["payment_reference"], name: "index_bookings_on_payment_reference", unique: true
    t.index ["post_id"], name: "index_bookings_on_post_id", unique: true
    t.check_constraint "(settled_at IS NULL) = (payment_reference IS NULL)", name: "bookings_settled_with_reference"
    t.check_constraint "agreed_price_cents IS NULL OR agreed_price_cents > 0", name: "bookings_agreed_price_positive"
  end

  create_table "care_tasks", force: :cascade do |t|
    t.bigint "pet_id", null: false
    t.string "name", null: false
    t.integer "times_per_day", default: 1, null: false
    t.integer "duration"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "days_of_week", default: [], array: true
    t.index "pet_id, lower((name)::text)", name: "index_care_tasks_on_pet_id_and_lower_name", unique: true
    t.index ["pet_id"], name: "index_care_tasks_on_pet_id"
    t.check_constraint "btrim(name::text) <> ''::text", name: "care_tasks_name_not_blank"
    t.check_constraint "days_of_week <@ ARRAY['Mon'::character varying, 'Tue'::character varying, 'Wed'::character varying, 'Thu'::character varying, 'Fri'::character varying, 'Sat'::character varying, 'Sun'::character varying]", name: "care_tasks_days_of_week_valid"
    t.check_constraint "duration IS NULL OR duration > 0", name: "care_tasks_duration_positive"
    t.check_constraint "times_per_day >= 1", name: "care_tasks_times_per_day_at_least_one"
  end

  create_table "caretaker_profiles", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "bio"
    t.string "services_offered"
    t.string "area"
    t.string "business_name", limit: 100
    t.index ["account_id"], name: "index_caretaker_profiles_on_account_id", unique: true
    t.check_constraint "char_length(business_name::text) <= 100", name: "caretaker_profiles_business_name_max_length"
  end

  create_table "chat_threads", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "client_id", limit: 64, null: false
    t.string "title", limit: 80
    t.string "title_source", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "client_id"], name: "index_chat_threads_on_account_id_and_client_id", unique: true
    t.index ["account_id"], name: "index_chat_threads_on_account_id"
    t.check_constraint "(title_source::text <> ALL (ARRAY['generated'::character varying, 'fallback'::character varying, 'manual'::character varying]::text[])) OR title IS NOT NULL", name: "chat_threads_finished_title_present"
    t.check_constraint "title IS NULL OR btrim(title::text) <> ''::text", name: "chat_threads_title_not_blank"
    t.check_constraint "title_source::text = ANY (ARRAY['pending'::character varying, 'needs_context'::character varying, 'generating'::character varying, 'generated'::character varying, 'fallback'::character varying, 'manual'::character varying]::text[])", name: "chat_threads_title_source_in_list"
  end

  create_table "comments", force: :cascade do |t|
    t.bigint "post_id", null: false
    t.bigint "account_id", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_comments_on_account_id"
    t.index ["post_id"], name: "index_comments_on_post_id"
    t.check_constraint "btrim(body) <> ''::text", name: "comments_body_not_blank"
    t.check_constraint "char_length(body) <= 1000", name: "comments_body_max_length"
  end

  create_table "friendships", force: :cascade do |t|
    t.bigint "requester_id", null: false
    t.bigint "addressee_id", null: false
    t.string "status", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "LEAST(requester_id, addressee_id), GREATEST(requester_id, addressee_id)", name: "index_friendships_on_pair", unique: true
    t.index ["addressee_id"], name: "index_friendships_on_addressee_id"
    t.index ["requester_id"], name: "index_friendships_on_requester_id"
    t.check_constraint "requester_id <> addressee_id", name: "friendships_not_self"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'accepted'::character varying]::text[])", name: "friendships_status_in_list"
  end

  create_table "offers", force: :cascade do |t|
    t.bigint "post_id"
    t.bigint "caretaker_profile_id", null: false
    t.text "message"
    t.string "status", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "amount_cents"
    t.string "post_title"
    t.index ["caretaker_profile_id"], name: "index_offers_on_caretaker_profile_id"
    t.index ["post_id", "caretaker_profile_id"], name: "index_offers_on_post_id_and_caretaker_profile_id", unique: true
    t.index ["post_id"], name: "index_offers_on_post_id"
    t.check_constraint "amount_cents IS NULL OR amount_cents > 0", name: "offers_amount_positive"
    t.check_constraint "char_length(message) <= 1000", name: "offers_message_max_length"
    t.check_constraint "post_id IS NOT NULL OR status::text = 'withdrawn'::text", name: "offers_post_present_unless_withdrawn"
    t.check_constraint "status::text <> 'withdrawn'::text OR post_title IS NOT NULL AND btrim(post_title::text) <> ''::text", name: "offers_withdrawn_has_title"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'accepted'::character varying, 'declined'::character varying, 'withdrawn'::character varying]::text[])", name: "offers_status_in_list"
  end

  create_table "pet_collaborations", force: :cascade do |t|
    t.bigint "pet_id", null: false
    t.bigint "account_id", null: false
    t.string "status", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_pet_collaborations_on_account_id"
    t.index ["pet_id", "account_id"], name: "index_pet_collaborations_on_pet_id_and_account_id", unique: true
    t.index ["pet_id"], name: "index_pet_collaborations_on_pet_id"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'accepted'::character varying]::text[])", name: "pet_collaborations_status_in_list"
  end

  create_table "pet_owner_profiles", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_pet_owner_profiles_on_account_id", unique: true
  end

  create_table "pet_tips", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "title", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "image_url", limit: 500
    t.jsonb "visuals", default: [], null: false
    t.index ["account_id"], name: "index_pet_tips_on_account_id"
    t.check_constraint "btrim(body) <> ''::text", name: "pet_tips_body_not_blank"
    t.check_constraint "btrim(title::text) <> ''::text", name: "pet_tips_title_not_blank"
    t.check_constraint "char_length(body) <= 2000", name: "pet_tips_body_max_length"
    t.check_constraint "char_length(title::text) <= 150", name: "pet_tips_title_max_length"
    t.check_constraint "image_url IS NULL OR char_length(image_url::text) <= 500", name: "pet_tips_image_url_max_length"
    t.check_constraint "jsonb_array_length(visuals) <= 4", name: "pet_tips_visuals_max_count"
    t.check_constraint "jsonb_typeof(visuals) = 'array'::text", name: "pet_tips_visuals_is_array"
  end

  create_table "pets", force: :cascade do |t|
    t.bigint "pet_owner_profile_id", null: false
    t.string "name", null: false
    t.string "species", null: false
    t.string "breed"
    t.integer "age"
    t.text "care_notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["pet_owner_profile_id"], name: "index_pets_on_pet_owner_profile_id"
  end

  create_table "post_care_tasks", force: :cascade do |t|
    t.bigint "post_id", null: false
    t.bigint "care_task_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["care_task_id"], name: "index_post_care_tasks_on_care_task_id"
    t.index ["post_id", "care_task_id"], name: "index_post_care_tasks_on_post_id_and_care_task_id", unique: true
    t.index ["post_id"], name: "index_post_care_tasks_on_post_id"
  end

  create_table "post_pets", force: :cascade do |t|
    t.bigint "post_id", null: false
    t.bigint "pet_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["pet_id"], name: "index_post_pets_on_pet_id"
    t.index ["post_id", "pet_id"], name: "index_post_pets_on_post_id_and_pet_id", unique: true
    t.index ["post_id"], name: "index_post_pets_on_post_id"
  end

  create_table "posts", force: :cascade do |t|
    t.bigint "pet_owner_profile_id", null: false
    t.string "title", null: false
    t.string "visibility", default: "private", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "start_date"
    t.date "end_date"
    t.string "service_type"
    t.string "place"
    t.string "place_name"
    t.string "place_address"
    t.text "instructions"
    t.integer "quoted_price_cents"
    t.string "price_unit"
    t.string "comment_permission", default: "everyone", null: false
    t.boolean "overnight", default: false, null: false
    t.text "overnight_instructions"
    t.index ["pet_owner_profile_id"], name: "index_posts_on_pet_owner_profile_id"
    t.check_constraint "NOT overnight OR start_date IS NOT NULL AND end_date IS NOT NULL AND end_date > start_date", name: "posts_overnight_needs_at_least_one_night"
    t.check_constraint "char_length(instructions) <= 2000", name: "posts_instructions_max_length"
    t.check_constraint "comment_permission::text = ANY (ARRAY['everyone'::character varying, 'friends_only'::character varying, 'off'::character varying]::text[])", name: "posts_comment_permission_in_list"
    t.check_constraint "end_date >= start_date", name: "posts_end_date_not_before_start_date"
    t.check_constraint "overnight_instructions IS NULL OR char_length(overnight_instructions) <= 2000", name: "posts_overnight_instructions_max_length"
    t.check_constraint "place::text <> 'boarding_site'::text OR btrim(COALESCE(place_name, ''::character varying)::text) <> ''::text AND btrim(COALESCE(place_address, ''::character varying)::text) <> ''::text", name: "posts_boarding_site_has_name_and_address"
    t.check_constraint "place::text = ANY (ARRAY['owner_home'::character varying, 'sitter_home'::character varying, 'boarding_site'::character varying]::text[])", name: "posts_place_in_list"
    t.check_constraint "price_unit IS NULL OR (price_unit::text = ANY (ARRAY['total'::character varying, 'per_day'::character varying]::text[]))", name: "posts_price_unit_in_list"
    t.check_constraint "quoted_price_cents IS NULL OR quoted_price_cents > 0", name: "posts_quoted_price_positive"
    t.check_constraint "service_type::text = ANY (ARRAY['sitting'::character varying, 'walking'::character varying, 'feeding'::character varying, 'grooming'::character varying, 'boarding'::character varying, 'other'::character varying]::text[])", name: "posts_service_type_in_list"
    t.check_constraint "visibility::text = ANY (ARRAY['private'::character varying, 'friends_only'::character varying, 'public'::character varying]::text[])", name: "posts_visibility_in_list"
  end

  create_table "reviews", force: :cascade do |t|
    t.bigint "booking_id", null: false
    t.bigint "pet_owner_profile_id", null: false
    t.integer "rating", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["booking_id"], name: "index_reviews_on_booking_id", unique: true
    t.index ["pet_owner_profile_id"], name: "index_reviews_on_pet_owner_profile_id"
    t.check_constraint "char_length(body) <= 1000", name: "reviews_body_length"
    t.check_constraint "rating >= 1 AND rating <= 5", name: "reviews_rating_range"
  end

  create_table "task_executions", force: :cascade do |t|
    t.bigint "booking_id", null: false
    t.bigint "care_task_id", null: false
    t.bigint "caretaker_profile_id", null: false
    t.datetime "performed_at", null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["booking_id", "care_task_id", "performed_at"], name: "index_task_executions_on_booking_task_and_time"
    t.index ["care_task_id"], name: "index_task_executions_on_care_task_id"
    t.index ["caretaker_profile_id"], name: "index_task_executions_on_caretaker_profile_id"
    t.check_constraint "note IS NULL OR char_length(note) <= 1000", name: "task_executions_note_length"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "bookings", "offers"
  add_foreign_key "bookings", "posts"
  add_foreign_key "care_tasks", "pets", on_delete: :cascade
  add_foreign_key "caretaker_profiles", "accounts"
  add_foreign_key "chat_threads", "accounts"
  add_foreign_key "comments", "accounts", on_delete: :cascade
  add_foreign_key "comments", "posts", on_delete: :cascade
  add_foreign_key "friendships", "accounts", column: "addressee_id"
  add_foreign_key "friendships", "accounts", column: "requester_id"
  add_foreign_key "offers", "caretaker_profiles"
  add_foreign_key "offers", "posts"
  add_foreign_key "pet_collaborations", "accounts", on_delete: :cascade
  add_foreign_key "pet_collaborations", "pets", on_delete: :cascade
  add_foreign_key "pet_owner_profiles", "accounts"
  add_foreign_key "pet_tips", "accounts"
  add_foreign_key "pets", "pet_owner_profiles"
  add_foreign_key "post_care_tasks", "care_tasks", on_delete: :cascade
  add_foreign_key "post_care_tasks", "posts", on_delete: :cascade
  add_foreign_key "post_pets", "pets"
  add_foreign_key "post_pets", "posts"
  add_foreign_key "posts", "pet_owner_profiles"
  add_foreign_key "reviews", "bookings"
  add_foreign_key "reviews", "pet_owner_profiles"
  add_foreign_key "task_executions", "bookings"
  add_foreign_key "task_executions", "care_tasks"
  add_foreign_key "task_executions", "caretaker_profiles"
end
