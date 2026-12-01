require "test_helper"

class AuthenticationAccessTest < ActionDispatch::IntegrationTest
  test "should protect web pages" do
    [
      root_path,
      imports_path,
      facilities_path,
      new_import_path
    ].each do |path|
      get path

      assert_redirected_to new_session_path
    end
  end

  test "should prevent unauthenticated facility creation" do
    assert_no_difference("HealthcareFacility.count") do
      post facilities_path, params: {
        healthcare_facility: {
          name: "Unauthorized facility",
          code: "UNAUTHORIZED",
          sftp_username: "unauthorized",
          active: true
        }
      }
    end

    assert_redirected_to new_session_path
  end

  test "should allow access after authentication" do
    sign_in_as(users(:one))

    get root_path

    assert_response :success
  end

  test "should remove access after logout" do
    sign_in_as(users(:one))

    delete session_path

    assert_redirected_to new_session_path

    get root_path

    assert_redirected_to new_session_path
  end

  test "should expose liveness without authentication" do
    get "/health/live"

    assert_response :ok
  end
end
