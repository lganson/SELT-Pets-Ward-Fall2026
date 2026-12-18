class AddPersonalDetailPrivacyToAccounts < ActiveRecord::Migration[7.2]
  def change
    add_column :accounts, :address, :string
    add_column :accounts, :phone_privacy, :string, default: "private", null: false
    add_column :accounts, :address_privacy, :string, default: "private", null: false
    add_column :accounts, :email_privacy, :string, default: "private", null: false
  end
end
