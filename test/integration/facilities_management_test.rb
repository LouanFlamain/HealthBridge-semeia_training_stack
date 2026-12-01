require "test_helper"

class FacilitiesManagementTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as(users(:one))
  end
  test "should display facilities" do
    get facilities_path

    assert_response :success
    assert_select "h1", "Healthcare facilities"
  end

  test "should display creation form" do
    get new_facility_path

    assert_response :success
    assert_select "form.resource-form", 1
  end

  test "should create facility" do
    assert_difference("HealthcareFacility.count", 1) do
      post facilities_path, params: {
        healthcare_facility: {
          name: "Hospital 4",
          code: "HOSP-TEST-004",
          sftp_username: "hospital_test_004",
          active: true
        }
      }
    end

    assert_redirected_to facilities_path
    assert_response :see_other
  end

  test "should reject duplicate facility code" do
    facility = healthcare_facilities(:hospital_one)

    assert_no_difference("HealthcareFacility.count") do
      post facilities_path, params: {
        healthcare_facility: {
          name: "Another hospital",
          code: facility.code,
          sftp_username: "another_hospital",
          active: true
        }
      }
    end

    assert_response 422
    assert_select ".form-errors", 1
  end

  test "should display edit form" do
    facility = healthcare_facilities(:hospital_one)

    get edit_facility_path(facility)

    assert_response :success
    assert_select "h1", "Edit healthcare facility"
  end

  test "should update facility" do
    facility = healthcare_facilities(:hospital_one)

    patch facility_path(facility), params: {
      healthcare_facility: {
        name: "Updated hospital"
      }
    }

    assert_redirected_to facilities_path
    assert_equal "Updated hospital", facility.reload.name
  end

  test "should deactivate facility" do
    facility = healthcare_facilities(:hospital_one)

    patch facility_path(facility), params: {
      healthcare_facility: {
        active: false
      }
    }

    assert_redirected_to facilities_path
    assert_not facility.reload.active?
  end
end
