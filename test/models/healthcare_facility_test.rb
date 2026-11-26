require "test_helper"

class HealthcareFacilityTest < ActiveSupport::TestCase
  setup do
    @facility = HealthcareFacility.new(
      name: "Test Hospital",
      code: "HOSP-NEW",
      sftp_username: "new_hospital",
      active: true
    )
  end
  test "should have associated file import" do
    facility = healthcare_facilities(:hospital_one)

    assert_equal 2, facility.file_imports.count
  end

  test "should be valid with valid attributes" do
    assert @facility.valid?
  end

  test "should not be valid without a code" do
    @facility.code = nil

    assert_not @facility.valid?
    assert @facility.errors.added?(:code, :blank)
  end

  test "should not be valid with duplicate code" do
    existing_facility = healthcare_facilities(:hospital_one)
    @facility.code = existing_facility.code

    assert_not @facility.valid?
    assert @facility.errors.added?(:code, :taken, value: existing_facility.code)
  end

  test "should not be valid without a sftp_username" do
    @facility.sftp_username = nil

    assert_not @facility.valid?
    assert @facility.errors.added?(:sftp_username, :blank)
  end

  test "should not be valid with duplicate sftp_username" do
    existing_facility = healthcare_facilities(:hospital_one)
    @facility.sftp_username = existing_facility.sftp_username

    assert_not @facility.valid?
    assert @facility.errors.added?(:sftp_username, :taken, value: existing_facility.sftp_username)
  end

  test "should be valid when active is true" do
    @facility.active = true

    assert @facility.valid?
  end

  test "should be valid when active is false" do
    @facility.active = false

    assert @facility.valid?
  end
end
