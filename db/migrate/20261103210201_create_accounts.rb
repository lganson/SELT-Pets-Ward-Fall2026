class CreateAccounts < ActiveRecord::Migration[7.2]
  def up
    create_table :accounts do |t|
      t.timestamps
    end
  end
  def down
    drop_table :accounts
  end
end
