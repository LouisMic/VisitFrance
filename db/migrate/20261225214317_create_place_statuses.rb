class CreatePlaceStatuses < ActiveRecord::Migration[8.1]
  def change
    create_table :place_statuses do |t|
      t.references :profile, null: false, foreign_key: true
      t.references :place,   null: false, foreign_key: true
      t.integer :status,   null: false, default: 0
      t.integer :priority, null: false, default: 2
      t.timestamps
    end
    add_index :place_statuses, [:profile_id, :place_id], unique: true
  end
end
