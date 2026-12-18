class CreateProfiles < ActiveRecord::Migration[7.2]
  def up
    create_table :pet_owner_profiles do |t|
      t.references :account, null: false, foreign_key: true, index: { unique: true }
      t.timestamps
    end

    create_table :caretaker_profiles do |t|
      t.references :account, null: false, foreign_key: true, index: { unique: true }
      t.timestamps
    end
  end
  def down
    drop_table :pet_owner_profiles
    drop_table :caretaker_profiles
  end
end
