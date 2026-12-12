facilities = JSON.parse($stdin.read)
changed_count = 0

HealthcareFacility.transaction do
  facilities.each do |attributes|
    facility = HealthcareFacility.find_or_initialize_by(
      code: attributes.fetch("code")
    )

    username = attributes.fetch("username")

    if facility.persisted? && facility.sftp_username != username
      raise "SFTP username mismatch for #{facility.code}"
    end

    facility.assign_attributes(
      name: attributes.fetch("name"),
      sftp_username: username,
      active: attributes.fetch("active")
    )

    next unless facility.new_record? || facility.changed?

    facility.save!
    changed_count += 1
  end
end

puts "SFTP_SYNC_CHANGED=#{changed_count}"
