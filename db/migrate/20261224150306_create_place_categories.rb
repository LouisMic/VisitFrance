class CreatePlaceCategories < ActiveRecord::Migration[8.1]
  def change
    create_table :place_categories do |t|
      t.references :place, null: false, foreign_key: true
      t.references :category, null: false, foreign_key: true

      t.timestamps
    end
    add_index :place_categories,  [:place_id, :category_id],   unique: true
  end
end
