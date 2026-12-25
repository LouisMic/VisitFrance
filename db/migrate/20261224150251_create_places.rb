class CreatePlaces < ActiveRecord::Migration[8.1]
  def change
    create_table :places do |t|
      t.string :name
      t.text :description
      t.decimal :lat, precision: 9, scale: 6
      t.decimal :lng, precision: 9, scale: 6
      t.string :commune_insee
      t.string :image_url
      t.string :image_credit
      t.string :wikidata_id
      t.string :source
      t.string :source_id
      t.boolean :counts_in_progress
      t.references :owner_household, null: true, foreign_key: { to_table: :households }  # null: true = lieu global
      t.jsonb   :details, null: false, default: {}
      t.integer :monuments_count, null: false, default: 0

      t.timestamps
    end
    add_index :places, :commune_insee
    add_index :places, :wikidata_id
    add_index :places, [:source, :source_id], unique: true
  end
end
