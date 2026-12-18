# frozen_string_literal: true

module HomeHelper
  # Public open care requests featured on the home page (strictly public visibility).
  def home_featured_posts(limit: 4)
    Post.open
        .where(visibility: "public")
        .includes(pets: { photo_attachment: :blob })
        .with_attached_image
        .limit(limit)
  end

  # Top sitters ordered by review count and average rating for the home page.
  def home_top_sitters(limit: 6)
    CaretakerProfile
      .includes(account: { avatar_attachment: :blob })
      .left_joins(:reviews)
      .group("caretaker_profiles.id")
      .order(Arel.sql("COUNT(reviews.id) DESC, COALESCE(AVG(reviews.rating), 0) DESC, caretaker_profiles.created_at ASC"))
      .limit(limit)
  end

  # Compact Airbnb-style date range: "Dec 17–20" or "Dec 30 – Jan 2" or "Dec 16".
  def compact_date_range(post)
    return post.date_range_text if post.start_date.blank? || post.end_date.blank?

    s = post.start_date
    e = post.end_date
    if s == e
      s.strftime("%b %-d")
    elsif s.month == e.month && s.year == e.year
      "#{s.strftime('%b %-d')}–#{e.strftime('%-d')}"
    else
      "#{s.strftime('%b %-d')} – #{e.strftime('%b %-d')}"
    end
  end
end
