require "test_helper"

module Api
  module V1
    class StatisticsTest < ActionDispatch::IntegrationTest
      test "should return global statistics" do
        get "/api/v1/statistics#show"

        assert_response :ok

        statistics = response.parsed_body

        assert_equal HealthcareFacility.count,
          statistics["facilities"]["total"]

        assert_equal FileImport.count,
          statistics["imports"]["total"]

        assert_equal Measurement.count,
          statistics["measurements"]["total"]

        assert_equal(
          %w[total pending processing completed failed].sort,
          statistics["imports"].keys.sort
        )
      end
    end
  end
end
