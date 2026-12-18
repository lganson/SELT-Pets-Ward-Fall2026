class CreatePosts < ActiveRecord::Migration[7.2]
  def change
    create_table :posts do |t|
      t.references :pet_owner_profile, null: false, foreign_key: true
      t.string :title, null: false
      t.string :visibility, null: false, default: "private"
      t.timestamps
    end
  end
end
