class AddPrivacyLevelToAccounts < ActiveRecord::Migration[7.2]
  def change
    add_column :accounts, :privacy_level, :string, null: false, default: "standard" # standard, strict, or public
  end
end
