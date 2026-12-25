class CreateGroupMemberships < ActiveRecord::Migration[8.1]
  def change
    create_table :group_memberships do |t|
      t.references :group_profile,  null: false, foreign_key: { to_table: :profiles }
      t.references :member_profile, null: false, foreign_key: { to_table: :profiles }
      t.timestamps
    end
    add_index :group_memberships, [:group_profile_id, :member_profile_id], unique: true
  end
end
