require "test_helper"

class HealthcareFacilityTest < ActiveSupport::TestCase
  test "should have associated file import" do
    facility = healthcare_facilities(:hospital_one)

    assert_equal 2, facility.file_imports.count
  end
end
