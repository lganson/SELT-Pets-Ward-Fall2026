# frozen_string_literal: true

# View-layer helper for user avatar initials and uploaded profile pictures.
# ActiveStorage::Attached::One#attached? is true when a file is attached:
# https://api.rubyonrails.org/classes/ActiveStorage/Attached/One.html#method-i-attached-3F
module AvatarHelper
  def account_initials(account)
    return "?" if account.nil?

    "#{account.first_name.to_s[0]}#{account.last_name.to_s[0]}".upcase.presence || "?"
  end

  def account_has_persisted_avatar?(account)
    account&.avatar&.attached? && account.avatar.blob&.persisted?
  end

  def render_avatar(account, size: :md, css_class: nil, img_class: nil)
    classes = [ "pw-avatar", "pw-avatar--#{size}", css_class ].compact.join(" ")
    image_classes = [ "pw-avatar__img", img_class ].compact.join(" ")
    tag.span(class: classes, "aria-hidden": "true") do
      if account_has_persisted_avatar?(account)
        image_tag(account.avatar, alt: "", class: image_classes, loading: "lazy")
      else
        account_initials(account)
      end
    end
  end

  # Wraps a user avatar in a clean link to their public profile when an account is present.
  def link_to_avatar(account, size: :md, css_class: nil, img_class: nil, link_class: "user-avatar-link")
    avatar = render_avatar(account, size: size, css_class: css_class, img_class: img_class)
    return avatar unless account

    link_to(avatar, public_profile_path(account), class: link_class, aria: { label: "View #{account.name}'s profile" })
  end

  # Links a user's display name (or custom block) to their public profile with consistent styling.
  def link_to_profile(account, text = nil, css_class: "user-profile-link", &block)
    return (block ? capture(&block) : text) unless account

    if block
      link_to(public_profile_path(account), class: css_class, &block)
    else
      link_to(text.presence || account.name, public_profile_path(account), class: css_class)
    end
  end
end
