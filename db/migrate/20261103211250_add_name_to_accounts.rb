class AddNameToAccounts < ActiveRecord::Migration[7.2]
  def change
    add_column :accounts, :first_name, :string, null: false
    add_column :accounts, :last_name, :string, null: false
  end
end
