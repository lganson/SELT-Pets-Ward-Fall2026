# frozen_string_literal: true

# Issue #21: where care happens. Nullable so older posts still migrate. The checks mirror
# Post::PLACES and the boarding site rule (AGENTS.md rule 9); both pass when place is NULL.
class AddPlaceToPosts < ActiveRecord::Migration[7.2]
  def change
    add_column :posts, :place, :string
    add_column :posts, :place_name, :string
    add_column :posts, :place_address, :string

    add_check_constraint :posts, "place IN ('owner_home', 'sitter_home', 'boarding_site')",
                         name: "posts_place_in_list"
    add_check_constraint :posts,
                         "place <> 'boarding_site' OR " \
                         "(btrim(coalesce(place_name, '')) <> '' AND btrim(coalesce(place_address, '')) <> '')",
                         name: "posts_boarding_site_has_name_and_address"
  end
end
