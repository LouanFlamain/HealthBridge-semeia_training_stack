require "digest"

module Imports
  class Register
    class InvalidPayload < StandardError
    end
    class UnknownFacility < StandardError
    end
    class InactiveFacility < StandardError
    end

    def initialize(filename:, content:)
      @filename = filename
      @content = content
    end

    def call
      payload = parse_content
      facility = find_facility(payload)

      checksum = Digest::SHA256.hexdigest(@content)
      existing_import = FileImport.find_by(healthcare_facility_id: facility.id, checksum: checksum)

      return existing_import if existing_import

      FileImport.create!(
        healthcare_facility: facility,
        filename: @filename,
        checksum: checksum,
        payload: payload,
        status: :pending
      )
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
        raise InvalidPayload, "Healthcare facility not found"
      end

      facility = HealthcareFacility.find_by(code: facility_code)

      unless facility
        raise UnknownFacility, "Healthcare facility not found"
      end

      unless facility.active?
        raise InactiveFacility, "Healthcare facility is inactive"
      end

      facility
    end
  end
end
