require "digest"

module Imports
  class Register
    class InvalidPayload < StandardError
    end
    class UnknownFacility < StandardError
    end
    class InactiveFacility < StandardError
    end
    class FacilityMismatch < InvalidPayload
    end

    def initialize(filename:, content:, expected_sftp_username: nil)
      @filename = filename
      @content = content
      @expected_sftp_username = expected_sftp_username
    end

  def call
    payload = parse_content
    facility = find_facility(payload)

    checksum = Digest::SHA256.hexdigest(@content)

    facility.with_lock do
      if @expected_sftp_username &&
      facility.sftp_username != @expected_sftp_username
      raise FacilityMismatch,
      "Facility does not match SFTP sender"
      end

      unless facility.active?
        raise InactiveFacility, "Healthcare facility is inactive"
      end

      existing_import = FileImport.find_by(
        healthcare_facility_id: facility.id,
        checksum: checksum
      )

      if existing_import
        existing_import
      else
        FileImport.create!(
          healthcare_facility: facility,
          filename: @filename,
          checksum: checksum,
          payload: payload,
          status: :pending
        )
      end
    end
  end

    private
    def parse_content
      payload = JSON.parse(@content)

      unless payload.is_a?(Hash)
        raise InvalidPayload, "Payload must be a JSON object"
      end

      payload
    rescue JSON::ParserError
        raise InvalidPayload, "Invalid JSON format"
    end

    def find_facility(payload)
      facility_code = payload["facility_code"]

      unless facility_code.is_a?(String) && facility_code.present?
        raise InvalidPayload, "Facility code is required"
      end

      facility = HealthcareFacility.find_by(code: facility_code)

      unless facility
        raise UnknownFacility, "Healthcare facility not found"
      end

      facility
    end
  end
end
