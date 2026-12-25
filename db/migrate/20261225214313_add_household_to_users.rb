class AddHouseholdToUsers < ActiveRecord::Migration[8.1]
  def change
    add_reference :users, :household, null: true, foreign_key: true
    add_column :users, :admin, :boolean, null: false, default: false
  end
end
