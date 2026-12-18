# frozen_string_literal: true

class CreateComments < ActiveRecord::Migration[7.2]
  def change
    create_table :comments do |t|
      t.references :post, null: false, foreign_key: { on_delete: :cascade }, index: true
      t.references :account, null: false, foreign_key: { on_delete: :cascade }, index: true
      t.text :body, null: false

      t.timestamps
    end

    add_check_constraint :comments, "btrim(body) <> ''", name: "comments_body_not_blank"
    add_check_constraint :comments, "char_length(body) <= 1000", name: "comments_body_max_length"
  end
end
