require "test_helper"

class HealthTest < ActionDispatch::IntegrationTest
  test "should report application as alive" do
    get "/health/live"

    assert_response :ok

    assert_equal(
      { "status" => "alive" },
      response.parsed_body
    )
  end

  test "should report application as ready" do
    get "/health/ready"

    assert_response :ok

    assert_equal(
      {
        "status" => "ready",
        "checks" => {
          "postgresql" => "up",
          "redis" => "up"
        }
      },
      response.parsed_body
    )
  end

  test "should disable healthcheck caching" do
    get "/health/live"

    assert_includes response.headers["Cache-Control"], "no-store"
  end
end
