require "test_helper"

class ProcessImportJobTest < ActiveJob::TestCase
  setup do
    facility = healthcare_facilities(:hospital_one)

    content = {
      facility_code: facility.code,
      measurements: [
        {
          patient_id: "PAT-JOB-001",
          heart_rate: 78,
          temperature: 37.2,
          oxygen_saturation: 98
        }
      ]
    }.to_json

    @file_import = Imports::Register.new(
      filename: "job_test.json",
      content: content
    ).call
  end

  test "should enqueue the job in the imports queue" do
    assert_enqueued_with(
      job: ProcessImportJob,
      args: [ @file_import.id ],
      queue: "imports"
    ) do
      ProcessImportJob.perform_later(@file_import.id)
    end
  end

  test "should process an import" do
    assert_difference("Measurement.count", 1) do
      ProcessImportJob.perform_now(@file_import.id)
    end

    assert @file_import.reload.completed?
    assert_equal 1, @file_import.measurements.count
  end

  test "should not process an import twice" do
    ProcessImportJob.perform_now(@file_import.id)

    assert_no_difference("Measurement.count") do
      ProcessImportJob.perform_now(@file_import.id)
    end
  end

  test "should discard the job when the import does not exist" do
    nonexistent_id = FileImport.maximum(:id) + 1

    assert_nothing_raised do
      ProcessImportJob.perform_now(nonexistent_id)
    end
  end

  test "should execute an enqueued job" do
    perform_enqueued_jobs do
      ProcessImportJob.perform_later(@file_import.id)
    end

    assert @file_import.reload.completed?
    assert_equal 1, @file_import.measurements.count
  end
end
