require "test_helper"

class ApiAuthenticationTest < ActionDispatch::IntegrationTest
  setup do
    @record, @token = ApiToken.issue!(name: "Test client")

    @headers = {
      "Authorization" => "Bearer #{@token}"
    }
  end

  test "should reject requests without a token" do
    get api_v1_statistics_path

    assert_response :unauthorized
    assert_equal "Unauthorized", response.parsed_body["error"]
  end

  test "should reject unknown tokens" do
    get api_v1_statistics_path, headers: {
      "Authorization" => "Bearer hb_#{SecureRandom.hex(32)}"
    }

    assert_response :unauthorized
  end

  test "should accept valid tokens" do
    get api_v1_statistics_path, headers: @headers

    assert_response :ok
  end

  test "should reject revoked tokens" do
    @record.revoke!

    get api_v1_statistics_path, headers: @headers

    assert_response :unauthorized
  end

  test "should reject expired tokens" do
    @record.update!(expires_at: 1.day.ago)

    get api_v1_statistics_path, headers: @headers

    assert_response :unauthorized
  end

  test "should prevent unauthenticated writes" do
    assert_no_difference("HealthcareFacility.count") do
      post api_v1_facilities_create_path, params: {
        facility: {
          name: "Unauthorized hospital",
          code: "UNAUTHORIZED",
          sftp_username: "unauthorized",
          active: true
        }
      }, as: :json
    end

    assert_response :unauthorized
  end

  test "should expose healthchecks without a token" do
    get "/health/live"

    assert_response :ok
  end

  test "read only token should access statistics" do
    _, token = ApiToken.issue!(
      name: "Read only client",
      scopes: [ "read" ]
    )

    get api_v1_statistics_path, headers: {
      "Authorization" => "Bearer #{token}"
    }

    assert_response :ok
  end

  test "read only token should not create facilities" do
    _, token = ApiToken.issue!(
      name: "Read only client",
      scopes: [ "read" ]
    )

    assert_no_difference("HealthcareFacility.count") do
      post api_v1_facilities_create_path,
        params: {
          facility: {
            name: "Unauthorized hospital",
            code: "UNAUTHORIZED",
            sftp_username: "unauthorized",
            active: true
          }
        },
        headers: {
          "Authorization" => "Bearer #{token}"
        },
        as: :json
    end

    assert_response :forbidden

    assert_equal "write",
      response.parsed_body["required_scope"]
  end

  test "write only token should not read statistics" do
    _, token = ApiToken.issue!(
      name: "Write only client",
      scopes: [ "write" ]
    )

    get api_v1_statistics_path, headers: {
      "Authorization" => "Bearer #{token}"
    }

    assert_response :forbidden
  end
end
