require "test_helper"
require "tmpdir"
require "fileutils"

class CollectSftpFilesJobTest < ActiveJob::TestCase
  test "should enqueue imports from multiple facilities" do
    facilities = [
      healthcare_facilities(:hospital_one),
      healthcare_facilities(:hospital_two)
    ]

    Dir.mktmpdir("sftp-job-") do |root|
      facilities.each do |facility|
        incoming = File.join(
          root,
          facility.sftp_username,
          "incoming"
        )

        FileUtils.mkdir_p(incoming)

        content = {
          facility_code: facility.code,
          measurements: [
            {
              patient_id: "PAT-SFTP-JOB",
              heart_rate: 78,
              temperature: 37.2,
              oxygen_saturation: 98
            }
          ]
        }.to_json

        File.write(
          File.join(incoming, "measurements.json"),
          content
        )
      end

      assert_difference("FileImport.count", 2) do
        assert_enqueued_jobs(2, only: ProcessImportJob) do
          CollectSftpFilesJob.perform_now(
            root: root,
            usernames: facilities.map(&:sftp_username)
          )
        end
      end
    end
  end
end
