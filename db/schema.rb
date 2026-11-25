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

ActiveRecord::Schema[8.1].define(version: 2026_11_25_172634) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "file_imports", force: :cascade do |t|
    t.bigint "healthcare_facility_id", null: false
    t.string "filename", null: false
    t.string "checksum", limit: 64, null: false
    t.string "status", default: "pending", null: false
    t.jsonb "payload"
    t.text "error_message"
    t.datetime "processed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["healthcare_facility_id", "checksum"], name: "index_file_imports_on_healthcare_facility_id_and_checksum", unique: true
    t.index ["healthcare_facility_id"], name: "index_file_imports_on_healthcare_facility_id"
    t.index ["status"], name: "index_file_imports_on_status"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'processing'::character varying, 'completed'::character varying, 'failed'::character varying]::text[])", name: "file_imports_valid_status"
  end

  create_table "healthcare_facilities", force: :cascade do |t|
    t.string "name", null: false
    t.string "code", null: false
    t.string "sftp_username", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_healthcare_facilities_on_code", unique: true
    t.index ["sftp_username"], name: "index_healthcare_facilities_on_sftp_username", unique: true
  end

  add_foreign_key "file_imports", "healthcare_facilities"
end
