class CreateCategories < ActiveRecord::Migration[8.1]
  def change
    create_table :categories do |t|
      t.string :slug
      t.string :name
      t.string :icon
      t.boolean :counts_in_progress

      t.timestamps
    end
    add_index :categories, :slug, unique: true
  end
end
