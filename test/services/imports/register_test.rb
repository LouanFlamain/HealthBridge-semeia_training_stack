require "test_helper"
require "digest"

module Imports
  class RegisterTest < ActiveSupport::TestCase
    setup do
      @facility = healthcare_facilities(:hospital_one)

      @filename = "measurements.json"

      @payload = {
        facility_code: @facility.code,
        measurements: [
          {
            patient_id: "PAT-001",
            heart_rate: 78,
            temperature: 37.2,
            oxygen_saturation: 98
          }
        ]
      }

      @content = @payload.to_json
    end

    test "should register a valid file import" do
      service = Imports::Register.new(
        filename: @filename,
        content: @content
      )

      file_import = nil

      assert_difference "FileImport.count", 1 do
        file_import = service.call
      end

      assert file_import.persisted?

      assert_equal @facility.id,
        file_import.healthcare_facility_id

      assert_equal @filename, file_import.filename
      assert_equal "pending", file_import.status

      assert_equal Digest::SHA256.hexdigest(@content),
        file_import.checksum

      assert_equal JSON.parse(@content),
        file_import.payload
    end

    test "should detect duplicate content with a different filename" do
      first_import = Imports::Register.new(
        filename: "measurements.json",
        content: @content
      ).call

      second_import = nil

      assert_no_difference "FileImport.count" do
        second_import = Imports::Register.new(
          filename: "measurements_copy.json",
          content: @content
        ).call
      end

      assert_equal first_import.id, second_import.id
    end

    test "should register different content with the same filename" do
      first_import = Imports::Register.new(
        filename: @filename,
        content: @content
      ).call

      @payload[:measurements][0][:heart_rate] = 85

      second_content = @payload.to_json
      second_import = nil

      assert_difference "FileImport.count", 1 do
        second_import = Imports::Register.new(
          filename: @filename,
          content: second_content
        ).call
      end

      assert_not_equal first_import.id, second_import.id

      assert_not_equal first_import.checksum,
        second_import.checksum
    end

    test "should reject invalid JSON content" do
      service = Imports::Register.new(
        filename: @filename,
        content: "invalid json"
      )

      assert_no_difference "FileImport.count" do
        error = assert_raises(Imports::Register::InvalidPayload) do
          service.call
        end

        assert_equal "Invalid JSON format", error.message
      end
    end

    test "should reject a JSON payload that is not an object" do
      service = Imports::Register.new(
        filename: @filename,
        content: [ "HOSP-001", "HOSP-002" ].to_json
      )

      assert_no_difference "FileImport.count" do
        error = assert_raises(Imports::Register::InvalidPayload) do
          service.call
        end

        assert_equal "Payload must be a JSON object", error.message
      end
    end

    test "should reject a payload without a facility code" do
      @payload.delete(:facility_code)

      service = Imports::Register.new(
        filename: @filename,
        content: @payload.to_json
      )

      assert_no_difference "FileImport.count" do
        error = assert_raises(Imports::Register::InvalidPayload) do
          service.call
        end

        assert_equal "Healthcare facility not found", error.message
      end
    end

    test "should reject invalid facility codes" do
      invalid_codes = [ nil, "", "   ", 123, [], {} ]

      invalid_codes.each do |code|
        @payload[:facility_code] = code

        service = Imports::Register.new(
          filename: @filename,
          content: @payload.to_json
        )

        assert_no_difference "FileImport.count" do
          error = assert_raises(Imports::Register::InvalidPayload) do
            service.call
          end

          assert_equal "Healthcare facility not found", error.message
        end
      end
    end

    test "should reject an unknown healthcare facility" do
      @payload[:facility_code] = "UNKNOWN-FACILITY"

      service = Imports::Register.new(
        filename: @filename,
        content: @payload.to_json
      )

      assert_no_difference "FileImport.count" do
        error = assert_raises(Imports::Register::UnknownFacility) do
          service.call
        end

        assert_equal "Healthcare facility not found", error.message
      end
    end

    test "should reject an inactive healthcare facility" do
      inactive_facility = healthcare_facilities(:inactive_hospital)

      @payload[:facility_code] = inactive_facility.code

      service = Imports::Register.new(
        filename: @filename,
        content: @payload.to_json
      )

      assert_no_difference "FileImport.count" do
        error = assert_raises(Imports::Register::InactiveFacility) do
          service.call
        end

        assert_equal "Healthcare facility is inactive", error.message
      end
    end
  end
end
