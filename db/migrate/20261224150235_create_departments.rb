class CreateDepartments < ActiveRecord::Migration[8.1]
  def change
    create_table :departments do |t|
      t.string :code
      t.string :name
      t.string :region
      t.string :chef_lieu_insee

      t.timestamps
    end
    add_index :departments, :code, unique: true
  end
end
