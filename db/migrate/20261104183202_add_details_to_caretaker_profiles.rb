class AddDetailsToCaretakerProfiles < ActiveRecord::Migration[7.2]
  def change
    add_column :caretaker_profiles, :bio, :text
    add_column :caretaker_profiles, :services_offered, :string
    add_column :caretaker_profiles, :area, :string
  end
end
