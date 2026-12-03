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

ActiveRecord::Schema[8.1].define(version: 2026_12_03_131541) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "api_tokens", force: :cascade do |t|
    t.string "name", null: false
    t.string "token_digest", limit: 64, null: false
    t.datetime "expires_at", null: false
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "scopes", default: ["read"], null: false, array: true
    t.index ["token_digest"], name: "index_api_tokens_on_token_digest", unique: true
    t.check_constraint "cardinality(scopes) > 0 AND scopes <@ ARRAY['read'::character varying, 'write'::character varying] AND array_position(scopes, NULL::character varying) IS NULL", name: "api_tokens_scopes_check"
  end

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
    t.datetime "last_enqueued_at"
    t.integer "reconciliation_attempts", default: 0, null: false
    t.index ["healthcare_facility_id", "checksum"], name: "index_file_imports_on_healthcare_facility_id_and_checksum", unique: true
    t.index ["healthcare_facility_id"], name: "index_file_imports_on_healthcare_facility_id"
    t.index ["status"], name: "index_file_imports_on_status"
    t.check_constraint "reconciliation_attempts >= 0", name: "file_imports_reconciliation_attempts_positive"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'processing'::character varying::text, 'completed'::character varying::text, 'failed'::character varying::text])", name: "file_imports_valid_status"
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

  create_table "measurements", force: :cascade do |t|
    t.bigint "file_import_id", null: false
    t.integer "source_row", null: false
    t.string "patient_identifier", null: false
    t.integer "heart_rate", null: false
    t.decimal "temperature", precision: 4, scale: 2, null: false
    t.integer "oxygen_saturation", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["file_import_id", "source_row"], name: "index_measurements_on_file_import_id_and_source_row", unique: true
    t.check_constraint "heart_rate >= 0 AND heart_rate <= 300", name: "measurements_heart_rate_check"
    t.check_constraint "oxygen_saturation >= 0 AND oxygen_saturation <= 100", name: "measurements_oxygen_saturation_check"
    t.check_constraint "source_row > 0", name: "measurements_source_row_check"
    t.check_constraint "temperature >= 0::numeric AND temperature <= 60::numeric", name: "measurements_temperature_check"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "role", default: "viewer", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
    t.check_constraint "role::text = ANY (ARRAY['admin'::character varying, 'viewer'::character varying]::text[])", name: "users_role_check"
  end

  add_foreign_key "file_imports", "healthcare_facilities"
  add_foreign_key "measurements", "file_imports"
  add_foreign_key "sessions", "users"
end
