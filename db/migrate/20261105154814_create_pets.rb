class CreatePets < ActiveRecord::Migration[7.2]
  def change
    create_table :pets do |t|
      t.references :pet_owner_profile, null: false, foreign_key: true
      t.string :name, null: false
      t.string :species, null: false
      t.string :breed
      t.integer :age
      t.text :care_notes

      t.timestamps
    end
  end
end
