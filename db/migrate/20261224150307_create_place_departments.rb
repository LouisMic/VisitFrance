class CreatePlaceDepartments < ActiveRecord::Migration[8.1]
  def change
    create_table :place_departments do |t|
      t.references :place, null: false, foreign_key: true
      t.references :department, null: false, foreign_key: true

      t.timestamps
    end
    add_index :place_departments, [:place_id, :department_id], unique: true
  end
end
