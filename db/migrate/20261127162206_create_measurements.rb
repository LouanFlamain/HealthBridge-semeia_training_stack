class CreateMeasurements < ActiveRecord::Migration[8.1]
  def change
    create_table :measurements do |t|
      t.references :file_import,
        null: false,
        foreign_key: true,
        index: false

      t.integer :source_row, null: false
      t.string :patient_identifier, null: false
      t.integer :heart_rate, null: false

      t.decimal :temperature,
        precision: 4,
        scale: 2,
        null: false

      t.integer :oxygen_saturation, null: false

      t.timestamps
    end

    add_index :measurements,
      [ :file_import_id, :source_row ],
      unique: true

    add_check_constraint :measurements,
      "source_row > 0",
      name: "measurements_source_row_check"

    add_check_constraint :measurements,
      "heart_rate BETWEEN 0 AND 300",
      name: "measurements_heart_rate_check"

    add_check_constraint :measurements,
      "temperature BETWEEN 0 AND 60",
      name: "measurements_temperature_check"

    add_check_constraint :measurements,
      "oxygen_saturation BETWEEN 0 AND 100",
      name: "measurements_oxygen_saturation_check"
  end
end
