class CreateSpecialties < ActiveRecord::Migration[8.1]
  def change
    create_table :specialties do |t|
      t.references :department, null: false, foreign_key: true
      t.string :name
      t.string :kind
      t.string :label
      t.text :description

      t.timestamps
    end
  end
end
