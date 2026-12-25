class AddWikidataToMonuments < ActiveRecord::Migration[8.1]
  def change
    add_column :monuments, :wikidata_id, :string
    add_index :monuments, :wikidata_id
    add_column :monuments, :sitelinks, :integer
    add_index :monuments, :sitelinks
    add_column :monuments, :wikidata_label, :string
    add_column :monuments, :lat, :decimal, precision: 9, scale: 6
    add_column :monuments, :lng, :decimal, precision: 9, scale: 6
    add_column :monuments, :commons_file, :string
    add_column :monuments, :frwiki, :string
  end
end
