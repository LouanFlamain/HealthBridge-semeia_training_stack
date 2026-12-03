require "test_helper"

class ApiRateLimitingTest < ActionDispatch::IntegrationTest
  setup do
    _, token = ApiToken.issue!(name: "Rate limit test")

    @headers = {
      "Authorization" => "Bearer #{token}"
    }
  end

  test "should limit requests across API controllers" do
    60.times do
      get api_v1_statistics_path, headers: @headers

      assert_response :ok
    end

    get api_v1_facilities_index_path, headers: @headers

    assert_response 429
    assert_equal "Too many requests",
      response.parsed_body["error"]

    assert_equal "60", response.headers["Retry-After"]
  end

  test "should reset rate limit after expiration" do
    60.times do
      get api_v1_statistics_path, headers: @headers
    end

    get api_v1_statistics_path, headers: @headers

    assert_response 429

    travel 61.seconds do
      get api_v1_statistics_path, headers: @headers

      assert_response :ok
    end
  end

  test "should limit unauthenticated requests by IP" do
    120.times do
      get api_v1_statistics_path

      assert_response :unauthorized
    end

    get api_v1_statistics_path

    assert_response 429
  end
end
