class AddRememberTokenDigestToAccounts < ActiveRecord::Migration[7.2]
  def change
    add_column :accounts, :remember_token_digest, :string # used for remember me functionality
  end
end
