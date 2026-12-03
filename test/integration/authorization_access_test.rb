require "test_helper"

class AuthorizationAccessTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as(users(:two))
  end

  test "viewer should access dashboard" do
    get root_path

    assert_response :ok
  end

  test "viewer should access imports" do
    get imports_path

    assert_response :ok
  end

  test "viewer should access facilities" do
    get facilities_path

    assert_response :ok
  end

  test "viewer should not access upload form" do
    get new_import_path

    assert_response :forbidden
  end

  test "viewer should not create facilities" do
    assert_no_difference("HealthcareFacility.count") do
      post facilities_path, params: {
        healthcare_facility: {
          name: "Unauthorized hospital",
          code: "UNAUTHORIZED",
          sftp_username: "unauthorized",
          active: true
        }
      }
    end

    assert_response :forbidden
  end

  test "viewer should not update facilities" do
    facility = healthcare_facilities(:hospital_one)
    original_name = facility.name

    patch facility_path(facility), params: {
      healthcare_facility: {
        name: "Unauthorized update"
      }
    }

    assert_response :forbidden
    assert_equal original_name, facility.reload.name
  end

  test "viewer should not retry imports" do
    file_import = file_imports(:failed_import)

    post retry_import_path(file_import)

    assert_response :forbidden
    assert file_import.reload.failed?
  end

  test "viewer should not upload files" do
    assert_no_difference("FileImport.count") do
      post imports_path
    end

    assert_response :forbidden
  end
end
