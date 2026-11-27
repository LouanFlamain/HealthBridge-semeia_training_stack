require "test_helper"

module Imports
  class ProcessConcurrencyTest < ActiveSupport::TestCase
    self.use_transactional_tests = false

    setup do
      facility = healthcare_facilities(:hospital_one)

      content = {
        facility_code: facility.code,
        measurements: [
          {
            patient_id: "PAT-CONCURRENT-PROCESS-001",
            heart_rate: 78,
            temperature: 37.2,
            oxygen_saturation: 98
          },
          {
            patient_id: "PAT-CONCURRENT-PROCESS-002",
            heart_rate: 85,
            temperature: 37.5,
            oxygen_saturation: 97
          }
        ]
      }.to_json

      @file_import = Imports::Register.new(
        filename: "concurrent_process.json",
        content: content
      ).call
    end

    teardown do
      if @file_import
        Measurement.where(file_import_id: @file_import.id).delete_all
        FileImport.where(id: @file_import.id).delete_all
      end
    end

    test "should process the same import only once concurrently" do
      import_id = @file_import.id
      gate = Queue.new

      threads = 2.times.map do
        Thread.new do
          gate.pop

          ActiveRecord::Base.connection_pool.with_connection do
            Imports::Process.new(import_id: import_id).call
          end
        end
      end

      2.times { gate.push(true) }

      results = threads.map(&:value)

      @file_import.reload

      assert @file_import.completed?
      assert_equal 2, @file_import.measurements.count

      results.each do |result|
        assert_equal import_id, result.id
        assert result.completed?
      end
    end
  end
end
