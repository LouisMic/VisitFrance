# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_25_214317) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "categories", force: :cascade do |t|
    t.string "slug"
    t.string "name"
    t.string "icon"
    t.boolean "counts_in_progress"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_categories_on_slug", unique: true
  end

  create_table "departments", force: :cascade do |t|
    t.string "code"
    t.string "name"
    t.string "region"
    t.string "chef_lieu_insee"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_departments_on_code", unique: true
  end

  create_table "group_memberships", force: :cascade do |t|
    t.bigint "group_profile_id", null: false
    t.bigint "member_profile_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["group_profile_id", "member_profile_id"], name: "idx_on_group_profile_id_member_profile_id_e821372d1c", unique: true
    t.index ["group_profile_id"], name: "index_group_memberships_on_group_profile_id"
    t.index ["member_profile_id"], name: "index_group_memberships_on_member_profile_id"
  end

  create_table "households", force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "monuments", force: :cascade do |t|
    t.string "merimee_ref"
    t.string "name"
    t.string "commune_insee"
    t.string "protection"
    t.bigint "place_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "wikidata_id"
    t.integer "sitelinks"
    t.string "wikidata_label"
    t.decimal "lat", precision: 9, scale: 6
    t.decimal "lng", precision: 9, scale: 6
    t.string "commons_file"
    t.string "frwiki"
    t.index ["commune_insee"], name: "index_monuments_on_commune_insee"
    t.index ["merimee_ref"], name: "index_monuments_on_merimee_ref", unique: true
    t.index ["place_id"], name: "index_monuments_on_place_id"
    t.index ["sitelinks"], name: "index_monuments_on_sitelinks"
    t.index ["wikidata_id"], name: "index_monuments_on_wikidata_id"
  end

  create_table "place_categories", force: :cascade do |t|
    t.bigint "place_id", null: false
    t.bigint "category_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["category_id"], name: "index_place_categories_on_category_id"
    t.index ["place_id", "category_id"], name: "index_place_categories_on_place_id_and_category_id", unique: true
    t.index ["place_id"], name: "index_place_categories_on_place_id"
  end

  create_table "place_departments", force: :cascade do |t|
    t.bigint "place_id", null: false
    t.bigint "department_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["department_id"], name: "index_place_departments_on_department_id"
    t.index ["place_id", "department_id"], name: "index_place_departments_on_place_id_and_department_id", unique: true
    t.index ["place_id"], name: "index_place_departments_on_place_id"
  end

  create_table "place_statuses", force: :cascade do |t|
    t.bigint "profile_id", null: false
    t.bigint "place_id", null: false
    t.integer "status", default: 0, null: false
    t.integer "priority", default: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["place_id"], name: "index_place_statuses_on_place_id"
    t.index ["profile_id", "place_id"], name: "index_place_statuses_on_profile_id_and_place_id", unique: true
    t.index ["profile_id"], name: "index_place_statuses_on_profile_id"
  end

  create_table "places", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.decimal "lat", precision: 9, scale: 6
    t.decimal "lng", precision: 9, scale: 6
    t.string "commune_insee"
    t.string "image_url"
    t.string "image_credit"
    t.string "wikidata_id"
    t.string "source"
    t.string "source_id"
    t.boolean "counts_in_progress"
    t.bigint "owner_household_id"
    t.jsonb "details", default: {}, null: false
    t.integer "monuments_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["commune_insee"], name: "index_places_on_commune_insee"
    t.index ["owner_household_id"], name: "index_places_on_owner_household_id"
    t.index ["source", "source_id"], name: "index_places_on_source_and_source_id", unique: true
    t.index ["wikidata_id"], name: "index_places_on_wikidata_id"
  end

  create_table "profiles", force: :cascade do |t|
    t.bigint "household_id", null: false
    t.string "name", null: false
    t.integer "kind", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["household_id"], name: "index_profiles_on_household_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "specialties", force: :cascade do |t|
    t.bigint "department_id", null: false
    t.string "name"
    t.string "kind"
    t.string "label"
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["department_id"], name: "index_specialties_on_department_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "household_id"
    t.boolean "admin", default: false, null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
    t.index ["household_id"], name: "index_users_on_household_id"
  end

  add_foreign_key "group_memberships", "profiles", column: "group_profile_id"
  add_foreign_key "group_memberships", "profiles", column: "member_profile_id"
  add_foreign_key "monuments", "places"
  add_foreign_key "place_categories", "categories"
  add_foreign_key "place_categories", "places"
  add_foreign_key "place_departments", "departments"
  add_foreign_key "place_departments", "places"
  add_foreign_key "place_statuses", "places"
  add_foreign_key "place_statuses", "profiles"
  add_foreign_key "places", "households", column: "owner_household_id"
  add_foreign_key "profiles", "households"
  add_foreign_key "sessions", "users"
  add_foreign_key "specialties", "departments"
  add_foreign_key "users", "households"
end
