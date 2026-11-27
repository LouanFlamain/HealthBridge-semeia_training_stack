require "test_helper"

module Imports
  class ProcessTest < ActiveSupport::TestCase
    setup do
      @facility = healthcare_facilities(:hospital_one)

      @payload = {
        "facility_code" => @facility.code,
        "measurements" => [
          {
            "patient_id" => "PAT-PROCESS-001",
            "heart_rate" => 78,
            "temperature" => 37.2,
            "oxygen_saturation" => 98
          },
          {
            "patient_id" => "PAT-PROCESS-002",
            "heart_rate" => 85,
            "temperature" => 37.5,
            "oxygen_saturation" => 97
          }
        ]
      }
    end

    test "should process a valid import" do
      file_import = register_import
      result = nil

      assert_difference("Measurement.count", 2) do
        result = process_import(file_import)
      end

      file_import.reload

      assert_equal file_import.id, result.id
      assert file_import.completed?
      assert_not_nil file_import.processed_at
      assert_nil file_import.error_message
      assert_equal 2, file_import.measurements.count
    end

    test "should correctly map measurement attributes" do
      file_import = register_import

      process_import(file_import)

      measurement = file_import.measurements.find_by!(source_row: 1)

      assert_equal file_import.id, measurement.file_import_id
      assert_equal 1, measurement.source_row
      assert_equal "PAT-PROCESS-001", measurement.patient_identifier
      assert_equal 78, measurement.heart_rate
      assert_equal BigDecimal("37.2"), measurement.temperature
      assert_equal 98, measurement.oxygen_saturation
    end

    test "should assign sequential source rows" do
      file_import = register_import

      process_import(file_import)

      source_rows = file_import.measurements
        .order(:source_row)
        .pluck(:source_row)

      assert_equal [ 1, 2 ], source_rows
    end

    test "should not process the same import twice" do
      file_import = register_import

      process_import(file_import)

      file_import.reload
      processed_at = file_import.processed_at

      assert_no_difference("Measurement.count") do
        process_import(file_import)
      end

      file_import.reload

      assert file_import.completed?
      assert_equal 2, file_import.measurements.count
      assert_equal processed_at, file_import.processed_at
    end

    %i[processing completed failed].each do |status|
      test "should ignore an import with #{status} status" do
        file_import = register_import

        file_import.update!(status: status)

        original_attributes = file_import.reload.attributes

        assert_no_difference("Measurement.count") do
          process_import(file_import)
        end

        assert_equal original_attributes, file_import.reload.attributes
      end
    end

    test "should reject a payload without measurements" do
      @payload.delete("measurements")

      file_import = register_import

      assert_no_difference("Measurement.count") do
        process_import(file_import)
      end

      file_import.reload

      assert file_import.failed?
      assert_equal "Measurements must be a non-empty array",
        file_import.error_message
      assert_nil file_import.processed_at
    end

    test "should reject a measurement that is not an object" do
      @payload["measurements"][0] = "invalid"

      file_import = register_import

      assert_no_difference("Measurement.count") do
        process_import(file_import)
      end

      assert file_import.reload.failed?
      assert_equal "Row 1: must be an object",
        file_import.error_message
    end

    test "should rollback all measurements when a later measurement is invalid" do
      @payload["measurements"][1]["oxygen_saturation"] = 150

      file_import = register_import

      assert_no_difference("Measurement.count") do
        process_import(file_import)
      end

      file_import.reload

      assert file_import.failed?
      assert_equal "Row 2: invalid oxygen_saturation",
        file_import.error_message
      assert_nil file_import.processed_at

      assert_equal 0, Measurement.where(
        file_import_id: file_import.id
      ).count
    end

    test "should rollback and propagate technical errors" do
      file_import = register_import

      failing_service = Class.new(Imports::Process) do
        private

        def process_measurements(file_import)
          super

          raise IOError, "Simulated technical failure"
        end
      end

      error = assert_raises(IOError) do
        FileImport.transaction(requires_new: true) do
          failing_service.new(import_id: file_import.id).call
        end
      end

      file_import.reload

      assert_equal "Simulated technical failure", error.message
      assert file_import.pending?
      assert_nil file_import.error_message
      assert_nil file_import.processed_at
      assert_equal 0, file_import.measurements.count
    end

    test "should raise an error when the import does not exist" do
      nonexistent_id = FileImport.maximum(:id) + 1

      assert_raises(ActiveRecord::RecordNotFound) do
        Imports::Process.new(
          import_id: nonexistent_id
        ).call
      end
    end

    private

    def register_import(payload = @payload)
      Imports::Register.new(
        filename: "process_test.json",
        content: payload.to_json
      ).call
    end

    def process_import(file_import)
      Imports::Process.new(import_id: file_import.id).call
    end
  end
end
