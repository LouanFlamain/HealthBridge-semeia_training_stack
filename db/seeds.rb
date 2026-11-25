# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end
#
#
# Prod Security
return unless Rails.env.development?

# Healthcare Facility
facilities = [
  {
    name: "Hôpital de démonstration",
    code: "HOSP-001",
    sftp_username: "hospital_001",
    active: true
  },
  {
    name: "Clinique des Lilas",
    code: "HOSP-002",
    sftp_username: "hospital_002",
    active: true
  },
  {
    name: "Centre médical Horizon",
    code: "HOSP-003",
    sftp_username: "hospital_003",
    active: false
  }
]

facilities.each do |attributes|
  HealthcareFacility.find_or_create_by!(
    code: attributes[:code]
  ) do |facility|
    facility.assign_attributes(attributes)
  end
end

puts "Healthcare facilities initialized."


# File Imports
require "digest"

facility = HealthcareFacility.find_by!(code: "HOSP-002")

payload = {
  facility_code: facility.code,
  measurements: [
    {
      patient_id: "PAT-002",
      heart_rate: 82,
      temperature: 36.8,
      oxygen_saturation: 99
    }
  ]
}

checksum = Digest::SHA256.hexdigest(payload.to_json)

facility.file_imports.find_or_create_by!(
  checksum: checksum
) do |file_import|
  file_import.assign_attributes(
    filename: "measurements_demo.json",
    payload: payload,
    status: :completed,
    processed_at: Time.current
  )
end

puts "File imports initialized."
