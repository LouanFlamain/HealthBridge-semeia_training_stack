class CreateFileImports < ActiveRecord::Migration[8.1]
  def change
    create_table :file_imports do |t|
      t.references :healthcare_facility, null: false, foreign_key: true
      t.string :filename, null: false
      t.string :checksum, null: false, limit: 64
      t.string :status, null: false, default: "pending"
      t.jsonb :payload
      t.text :error_message
      t.datetime :processed_at

      t.timestamps
    end

    add_index :file_imports, [ :healthcare_facility_id, :checksum ], unique: true

    add_index :file_imports, :status

    add_check_constraint :file_imports, "status IN ('pending', 'processing', 'completed', 'failed')", name: "file_imports_valid_status"
  end
end
