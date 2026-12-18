class AddPasswordToAccounts < ActiveRecord::Migration[7.2]
  def change
    add_column :accounts, :password_digest, :string, null: false
  end
end
