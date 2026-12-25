class CreateMonuments < ActiveRecord::Migration[8.1]
  def change
    create_table :monuments do |t|
      t.string :merimee_ref
      t.string :name
      t.string :commune_insee
      t.string :protection
      t.references :place, null: true, foreign_key: true

      t.timestamps
    end
    add_index :monuments, :merimee_ref, unique: true
    add_index :monuments, :commune_insee
  end
end
