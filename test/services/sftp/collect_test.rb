require "test_helper"
require "tmpdir"
require "fileutils"

module Sftp
  class CollectTest < ActiveSupport::TestCase
    include ActiveJob::TestHelper

    setup do
      @facility = healthcare_facilities(:hospital_one)

      @root = Dir.mktmpdir("healthbridge-sftp-")

      @incoming = File.join(
        @root,
        @facility.sftp_username,
        "incoming"
      )

      @workspace = File.join(
        @root,
        ".collector",
        @facility.sftp_username
      )

      FileUtils.mkdir_p(@incoming)

      @payload = {
        facility_code: @facility.code,
        measurements: [
          {
            patient_id: "PAT-SFTP-TEST",
            heart_rate: 78,
            temperature: 37.2,
            oxygen_saturation: 98
          }
        ]
      }
    end

    teardown do
      FileUtils.remove_entry(@root)
    end

    test "should collect and archive a valid file" do
      write_file("measurements.json", @payload.to_json)

      assert_difference("FileImport.count", 1) do
        assert_enqueued_jobs(1, only: ProcessImportJob) do
          collect
        end
      end

      assert_empty Dir.children(@incoming)

      assert_equal 1, archived_files.count
    end

    test "should ignore incomplete files" do
      write_file("measurements.json.part", @payload.to_json)

      assert_no_difference("FileImport.count") do
        assert_no_enqueued_jobs do
          collect
        end
      end

      assert File.exist?(
        File.join(@incoming, "measurements.json.part")
      )
    end

    test "should reject invalid JSON" do
      write_file("invalid.json", "{invalid")

      assert_no_difference("FileImport.count") do
        assert_no_enqueued_jobs do
          collect
        end
      end

      assert_empty Dir.children(@incoming)

      assert_equal 1, rejected_files.count
    end

    test "should reject a file from another facility" do
      other_facility = healthcare_facilities(:hospital_two)

      @payload[:facility_code] = other_facility.code

      write_file("spoofed.json", @payload.to_json)

      assert_no_difference("FileImport.count") do
        assert_no_enqueued_jobs do
          collect
        end
      end

      assert_equal 1, rejected_files.count
    end

    test "should not register duplicate files" do
      write_file("measurements.json", @payload.to_json)

      collect

      write_file("duplicate.json", @payload.to_json)

      assert_no_difference("FileImport.count") do
        collect
      end

      assert_equal 2, archived_files.count
    end

    private

    def write_file(filename, content)
      File.write(
        File.join(@incoming, filename),
        content
      )
    end

    def collect
      Sftp::Collect.new(
        root: @root,
        username: @facility.sftp_username
      ).call
    end

    def archived_files
      Dir.glob(
        File.join(@workspace, "archived", "**", "*.json")
      )
    end

    def rejected_files
      Dir.glob(
        File.join(@workspace, "rejected", "**", "*.json")
      )
    end
  end
end
