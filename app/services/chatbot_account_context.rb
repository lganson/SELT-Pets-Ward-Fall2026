# frozen_string_literal: true

# Builds strictly account-scoped Petsward context (pets, routines, posts, incoming/outgoing
# offers, and bookings) for Gemini AND structured rich inline cards for the Pet Tips chat UI.
class ChatbotAccountContext
  ACCOUNT_QUERY_PATTERN = /\b(my|mine|i have|new offers?|offers?|applicants?|posts?|care requests?|bookings?|schedule|upcoming|pets?|@)\b/i
  OFFERS_QUERY_PATTERN = /\b(offers?|applicants?|applied|bids?|proposals?|sitter interest)\b/i
  POSTS_QUERY_PATTERN = /\b(my posts?|care requests?|my listings?)\b/i
  # Bare "schedule" isn't enough: "give me a daily schedule for my dog" is a plan request
  # (PetTipsClient daily_plan), not a question about the user's bookings.
  BOOKINGS_QUERY_PATTERN = /\b(bookings?|booked|my (sitting |pet sitting |care )?schedule|upcoming (stays?|sits?|bookings?))\b/i
  PETS_LIST_QUERY_PATTERN = /\b(my pets?|show .* pets?|list .* pets?|pet profiles?)\b/i

  def self.pet_picker_items(account, url_helpers:)
    return [] unless account

    new(account, question: "", url_helpers: url_helpers).accessible_pets_payload
  end

  def initialize(account, question:, selected_pet_ids: [], url_helpers: Rails.application.routes.url_helpers)
    @account = account
    @question = question.to_s
    @selected_pet_ids = Array(selected_pet_ids).map(&:to_i).select(&:positive?).uniq
    @url_helpers = url_helpers
  end

  # Only questions about the user's own pets or activity (or with a pet picked) send account
  # details to Gemini. A general question ("Can cats eat chocolate?") stays anonymous, so the
  # names, bookings and prices of other members aren't sent along with every question.
  def context_relevant?
    return false unless @account

    @selected_pet_ids.any? || @question.match?(ACCOUNT_QUERY_PATTERN)
  end

  def accessible_pets_payload
    accessible_pets.map { |pet| serialize_pet(pet) }
  end

  def attached_pets
    @attached_pets ||= resolve_focused_pets.map { |pet| serialize_pet(pet) }
  end

  def system_context
    return "" unless context_relevant?

    sections = []
    sections << header_section
    sections << focused_pets_section if resolve_focused_pets.any?
    sections << all_pets_section
    sections << posts_and_offers_section
    sections << outgoing_offers_section if outgoing_offers.any?
    sections << bookings_section if account_bookings.any?
    sections.compact.join("\n\n")
  end

  def rich_cards
    return [] unless @account

    cards = []
    if @question.match?(OFFERS_QUERY_PATTERN)
      cards << build_offers_panel
    elsif @question.match?(BOOKINGS_QUERY_PATTERN)
      cards << build_bookings_panel
    elsif @question.match?(POSTS_QUERY_PATTERN)
      cards << build_posts_panel
    elsif @question.match?(PETS_LIST_QUERY_PATTERN)
      cards << build_pets_panel
    end
    cards.compact
  end

  private

  def accessible_pets
    @accessible_pets ||= begin
      owned = if @account.pet_owner_profile
                @account.pet_owner_profile.pets
                        .includes(:care_tasks, photo_attachment: :blob)
                        .order(:name, :id)
                        .to_a
      else
                []
      end
      shared = @account.shared_pets
                       .includes(:care_tasks, photo_attachment: :blob)
                       .order(:name, :id)
                       .to_a
      (owned + shared).uniq(&:id)
    end
  end

  def owner_posts
    @owner_posts ||= if @account.pet_owner_profile
                       @account.pet_owner_profile.posts
                               .includes(
                                 :booking,
                                 :care_tasks,
                                 image_attachment: :blob,
                                 pets: { photo_attachment: :blob },
                                 offers: { caretaker_profile: [ :reviews, { account: { avatar_attachment: :blob } } ] }
                               )
                               .order(created_at: :desc)
                               .limit(12)
                               .to_a
    else
                       []
    end
  end

  def outgoing_offers
    @outgoing_offers ||= if @account.caretaker_profile
                           @account.caretaker_profile.offers
                                   .includes(post: [ :pets, { image_attachment: :blob }, { pet_owner_profile: { account: { avatar_attachment: :blob } } } ])
                                   .order(created_at: :desc)
                                   .limit(10)
                                   .to_a
    else
                           []
    end
  end

  def account_bookings
    @account_bookings ||= begin
      owner_bookings = owner_posts.filter_map(&:booking)
      sitter_bookings = if @account.caretaker_profile
                          @account.caretaker_profile.bookings
                                  .includes(
                                    offer: { caretaker_profile: { account: { avatar_attachment: :blob } } },
                                    post: [ :pets, { image_attachment: :blob }, { pet_owner_profile: { account: { avatar_attachment: :blob } } } ]
                                  )
                                  .order(created_at: :desc)
                                  .limit(8)
                                  .to_a
      else
                          []
      end
      (owner_bookings + sitter_bookings).uniq(&:id)
    end
  end

  def resolve_focused_pets
    @resolve_focused_pets ||= begin
      by_id = accessible_pets.index_by(&:id)
      selected = @selected_pet_ids.filter_map { |id| by_id[id] }
      mentioned = parse_mentioned_pets
      (selected + mentioned).uniq(&:id)
    end
  end

  def parse_mentioned_pets
    return [] unless @question.include?("@")

    q = @question.downcase
    accessible_pets.sort_by { |pet| -pet.name.length }.select do |pet|
      escaped = Regexp.escape(pet.name.downcase)
      q.match?(/(?:^|\s)@#{escaped}(?=$|\s|[.,!?;:'")\]])/)
    end
  end

  def serialize_pet(pet)
    {
      id: pet.id,
      name: pet.name,
      species: pet.species,
      breed: pet.breed.presence,
      age: pet.age,
      care_notes: pet.care_notes.presence&.truncate(160),
      routines_count: pet.care_tasks.size,
      photo_url: blob_path_for(pet.photo),
      initials: pet.name.to_s.first(1).upcase.presence || "P",
      shared: !pet.owned_by?(@account),
      url: @url_helpers.pets_path
    }
  end

  def header_section
    roles = []
    roles << "Pet Owner" if @account.pet_owner_profile.present?
    roles << "Pet Sitter" if @account.caretaker_profile.present?
    "LIVE PETSWARD ACCOUNT CONTEXT FOR #{@account.name} (Roles: #{roles.join(', ').presence || 'Member'}, Today: #{Date.current}):\n" \
      "Use this live account data to personalize care advice and answer questions about the user's pets, " \
      "care routines, posts, incoming/outgoing offers, and bookings. Never invent offers, posts, or pets that are not listed below."
  end

  def focused_pets_section
    lines = [ "ATTACHED / @MENTIONED PETS (PRIMARY FOCUS FOR THIS QUESTION):" ]
    resolve_focused_pets.each { |pet| lines << format_pet_detail(pet) }
    lines.join("\n")
  end

  def all_pets_section
    return "USER'S PETS: None registered yet." if accessible_pets.empty?

    lines = [ "ALL OF USER'S PETS:" ]
    accessible_pets.each { |pet| lines << format_pet_detail(pet) }
    lines.join("\n")
  end

  def format_pet_detail(pet)
    parts = [ "- #{pet.name} (#{pet.species}" ]
    parts << ", #{pet.breed}" if pet.breed.present?
    parts << ", #{pet.age} #{'year'.pluralize(pet.age)} old" if pet.age.present?
    parts << ", shared pet" unless pet.owned_by?(@account)
    parts << ")"
    line = parts.join
    line += " | Care notes: #{pet.care_notes.squish}" if pet.care_notes.present?
    if pet.care_tasks.any?
      tasks = pet.care_tasks.map(&:display_with_details).join("; ")
      line += " | Daily routines: #{tasks}"
    end
    line
  end

  def posts_and_offers_section
    return "USER'S CARE REQUEST POSTS & INCOMING OFFERS: None yet." if owner_posts.empty?

    lines = [ "USER'S CARE REQUEST POSTS & INCOMING OFFERS:" ]
    owner_posts.each do |post|
      status = post_status_label(post)
      pet_names = post.pets.map(&:name).join(", ")
      line = "- Post \"#{post.title}\" [#{status}] (#{format_dates(post)}, #{post.service_type.humanize}"
      line += ", pets: #{pet_names}" if pet_names.present?
      line += ", quoted: #{post.price_summary}" if post.respond_to?(:price_summary) && post.price_summary.present?
      line += ")"
      lines << line

      sorted_offers = post.offers.sort_by { |o| [ o.status == "pending" ? 0 : 1, -o.created_at.to_i ] }
      if sorted_offers.empty?
        lines << "  * No offers on this post yet."
      else
        sorted_offers.each do |offer|
          sitter = offer.caretaker_profile&.account
          rating = offer.caretaker_profile&.rating_text
          offer_line = "  * Offer [#{offer.status_name}] from #{sitter&.name || 'Sitter'}"
          offer_line += " (#{rating})" if rating.present?
          offer_line += " for #{offer.amount_text}" if offer.amount_text.present?
          offer_line += ": \"#{offer.message.squish.truncate(180)}\"" if offer.message.present?
          lines << offer_line
        end
      end
    end
    lines.join("\n")
  end

  def outgoing_offers_section
    lines = [ "USER'S OUTGOING SITTER OFFERS:" ]
    outgoing_offers.each do |offer|
      title = offer.post&.title || offer.post_title || "Deleted post"
      line = "- Offer [#{offer.status_name}] on \"#{title}\""
      line += " for #{offer.amount_text}" if offer.amount_text.present?
      line += ": \"#{offer.message.squish.truncate(140)}\"" if offer.message.present?
      lines << line
    end
    lines.join("\n")
  end

  def bookings_section
    lines = [ "USER'S BOOKINGS:" ]
    account_bookings.each do |booking|
      post = booking.post
      next unless post

      role = post.pet_owner_profile.account_id == @account.id ? "Owner" : "Sitter"
      other = role == "Owner" ? booking.offer.caretaker_profile&.account : post.pet_owner_profile.account
      status = booking.settled? ? "Settled" : "Booked"
      line = "- [#{role} · #{status}] \"#{post.title}\" (#{format_dates(post)}) with #{other&.name || 'Member'}"
      line += " | #{booking.price_text}" if booking.price_text.present?
      lines << line
    end
    lines.join("\n")
  end

  def build_offers_panel
    asking_only_new = @question.match?(/\b(new|pending|unread|waiting)\b/i)
    grouped = owner_posts.filter_map do |post|
      offers = post.offers.sort_by { |o| [ o.status == "pending" ? 0 : 1, -o.created_at.to_i ] }
      offers = offers.select { |o| o.status == "pending" } if asking_only_new && offers.any? { |o| o.status == "pending" }
      next if offers.empty?

      {
        post_id: post.id,
        post_title: post.title,
        post_url: @url_helpers.post_path(post),
        post_photo_url: blob_path_for(post.display_photo),
        post_dates: format_dates(post),
        post_service: post.service_type.to_s.humanize,
        post_status: post_status_label(post),
        post_pets: post.pets.map(&:name),
        offers: offers.map { |offer| serialize_offer(offer) }
      }
    end

    total_pending = owner_posts.sum { |p| p.offers.count { |o| o.status == "pending" } }
    total_offers = grouped.sum { |g| g[:offers].size }

    {
      type: "offers_panel",
      title: total_pending.positive? ? "#{total_pending} pending #{'offer'.pluralize(total_pending)}" : "Your incoming offers",
      subtitle: total_offers.positive? ? "Review sitter offers on your care requests" : "No offers on your posts right now",
      total_pending: total_pending,
      posts: grouped,
      empty_cta_label: "View My Posts",
      empty_cta_url: @url_helpers.posts_path
    }
  end

  def serialize_offer(offer)
    profile = offer.caretaker_profile
    sitter = profile&.account
    avg_rating = profile&.average_rating
    rev_count = profile&.review_count.to_i

    {
      id: offer.id,
      status: offer.status,
      status_label: offer.status_name,
      amount: offer.amount_text,
      message: offer.message.to_s.strip.presence,
      created_label: offer.created_at ? offer.created_at.strftime("%b %-d") : nil,
      sitter_name: sitter&.name || "Petsward Sitter",
      sitter_business_name: profile&.business_name.presence,
      sitter_initials: initials_for(sitter),
      sitter_avatar_url: sitter ? blob_path_for(sitter.avatar) : nil,
      sitter_profile_url: sitter ? @url_helpers.public_profile_path(sitter) : nil,
      sitter_rating: avg_rating ? format("%g", avg_rating) : nil,
      sitter_review_count: rev_count,
      sitter_area: profile&.area.presence
    }
  end

  def build_posts_panel
    items = owner_posts.first(6).map do |post|
      pending_count = post.offers.count { |o| o.status == "pending" }
      {
        id: post.id,
        title: post.title,
        url: @url_helpers.post_path(post),
        photo_url: blob_path_for(post.display_photo),
        dates: format_dates(post),
        service: post.service_type.to_s.humanize,
        status: post_status_label(post),
        status_key: post_status_key(post),
        pending_offers: pending_count,
        total_offers: post.offers.size,
        price: post.respond_to?(:price_summary) ? post.price_summary : nil
      }
    end

    {
      type: "posts_panel",
      title: "Your care requests",
      subtitle: items.any? ? "#{items.size} #{'post'.pluralize(items.size)} on Petsward" : "You have no care requests yet",
      items: items,
      empty_cta_label: "Create a care request",
      empty_cta_url: @url_helpers.new_post_path
    }
  end

  def build_bookings_panel
    items = account_bookings.first(6).filter_map do |booking|
      post = booking.post
      next unless post

      is_owner = post.pet_owner_profile.account_id == @account.id
      counterparty = is_owner ? booking.offer.caretaker_profile&.account : post.pet_owner_profile.account
      {
        id: booking.id,
        title: post.title,
        url: @url_helpers.post_path(post),
        photo_url: blob_path_for(post.display_photo),
        dates: format_dates(post),
        role_label: is_owner ? "Your sitter" : "Pet owner",
        counterparty_name: counterparty&.name || "Member",
        counterparty_initials: initials_for(counterparty),
        counterparty_avatar_url: counterparty ? blob_path_for(counterparty.avatar) : nil,
        counterparty_profile_url: counterparty ? @url_helpers.public_profile_path(counterparty) : nil,
        price: booking.price_text,
        status: booking.settled? ? "Settled" : "Booked",
        status_key: booking.settled? ? "settled" : "accepted"
      }
    end

    {
      type: "bookings_panel",
      title: "Your bookings",
      subtitle: items.any? ? "#{items.size} confirmed #{'booking'.pluralize(items.size)}" : "No confirmed bookings yet",
      items: items,
      empty_cta_label: "View My Bookings",
      empty_cta_url: @url_helpers.bookings_path
    }
  end

  def build_pets_panel
    {
      type: "pets_panel",
      title: "Your pets",
      subtitle: accessible_pets.any? ? "#{accessible_pets.size} #{'pet'.pluralize(accessible_pets.size)} in your account" : "No pets added yet",
      items: accessible_pets_payload,
      empty_cta_label: "Add a pet",
      empty_cta_url: @url_helpers.new_pet_path
    }
  end

  def post_status_label(post)
    return "Booked" if post.booking.present?
    return "Past" if post.end_date.present? && post.end_date < Date.current

    post.visibility == "private" ? "Draft" : "Open"
  end

  def post_status_key(post)
    return "accepted" if post.booking.present?
    return "settled" if post.end_date.present? && post.end_date < Date.current

    "pending"
  end

  def format_dates(post)
    return "Flexible dates" unless post.start_date

    if post.end_date && post.end_date != post.start_date
      "#{post.start_date.strftime('%b %-d')} to #{post.end_date.strftime('%b %-d')}"
    else
      post.start_date.strftime("%b %-d")
    end
  end

  def blob_path_for(attachment)
    return nil unless attachment&.attached? && attachment.blob&.persisted?

    @url_helpers.rails_blob_path(attachment, only_path: true)
  end

  def initials_for(account)
    return "?" unless account

    [ account.first_name&.first, account.last_name&.first ].compact.join.upcase.presence || "?"
  end
end
