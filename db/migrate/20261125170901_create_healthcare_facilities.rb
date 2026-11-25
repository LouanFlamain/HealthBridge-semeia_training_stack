class CreateHealthcareFacilities < ActiveRecord::Migration[8.1]
  def change
    create_table :healthcare_facilities do |t|
      t.string :name, null: false
      t.string :code, null: false
      t.string :sftp_username, null: false
      t.boolean :active, null: false, default: true

      t.timestamps
    end

    add_index :healthcare_facilities, :code, unique: true
    add_index :healthcare_facilities, :sftp_username, unique: true
  end
end
