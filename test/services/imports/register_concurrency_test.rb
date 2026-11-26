require "test_helper"
require "digest"

module Imports
  class RegisterConcurrencyTest < ActiveSupport::TestCase
    # à désactiver car nous allons tester le fonctionnement de la concurence sur plusieurs thread (cf doc ruby_on_rails sur les tests de concurence)
    self.use_transactional_tests = false

    setup do
      @facility = healthcare_facilities(:hospital_one)

      @content = {
        facility_code: @facility.code,
        measurements: [
          {
            patient_id: "PAT-CONCURRENCY",
            heart_rate: 78,
            temperature: 37.2,
            oxygen_saturation: 98
          }
        ]
      }.to_json

      @checksum = Digest::SHA256.hexdigest(@content)
    end

    # nettoyage manuel qui est excute à la fin de chaques tests
    teardown do
      FileImport.where(
        healthcare_facility_id: @facility.id,
        checksum: @checksum
      ).delete_all
    end

    test "should register the same file only once concurrently" do
      # création de 2 threads
      threads = 2.times.map do
        Thread.new do
          ActiveRecord::Base.connection_pool.with_connection do
            Imports::Register.new(
              filename: "concurrent_measurements.json",
              content: @content
            ).call
          end
        end
      end

      imports = threads.map(&:value)

      assert_equal imports[0].id, imports[1].id

      assert_equal 1, FileImport.where(
        healthcare_facility_id: @facility.id,
        checksum: @checksum
      ).count
    end
  end
end
