class AddEmailToAccounts < ActiveRecord::Migration[7.2]
  def change
    add_column :accounts, :email, :string, null: false
    add_index :accounts, :email, unique: true
  end
end
