# frozen_string_literal: true

class AddImageUrlToPetTips < ActiveRecord::Migration[7.2]
  def change
    add_column :pet_tips, :image_url, :string, limit: 500
    add_check_constraint :pet_tips, "image_url IS NULL OR char_length(image_url) <= 500",
                         name: "pet_tips_image_url_max_length"
  end
end
