require "test_helper"

module Statistics
  class OverviewTest < ActiveSupport::TestCase
    test "should return facilities statistics" do
      statistics = Overview.new.call

      assert_equal HealthcareFacility.count,
        statistics[:facilities][:total]

      assert_equal HealthcareFacility.where(active: true).count,
        statistics[:facilities][:active]

      assert_equal HealthcareFacility.where(active: false).count,
        statistics[:facilities][:inactive]
    end

    test "should return imports statistics" do
      statistics = Overview.new.call

      assert_equal FileImport.count,
        statistics[:imports][:total]

      FileImport.statuses.each_key do |status|
        assert_equal FileImport.where(status: status).count,
          statistics[:imports][status.to_sym]
      end
    end

    test "should return measurements statistics" do
      statistics = Overview.new.call

      assert_equal Measurement.count,
        statistics[:measurements][:total]
    end
  end
end
