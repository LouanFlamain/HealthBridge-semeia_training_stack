require "test_helper"
require "digest"

class FileImportTest < ActiveSupport::TestCase
  setup do
    @facility = healthcare_facilities(:hospital_one)

    @file_import = FileImport.new(
      healthcare_facility: @facility,
      filename: "test_measurements.json",
      checksum: Digest::SHA256.hexdigest("test content"),
      status: "pending"
    )
  end

  test "should be valid with valid attributes" do
    assert @file_import.valid?
  end

  test "should not be valid without healthcare_facility" do
    @file_import.healthcare_facility = nil

    assert_not @file_import.valid?
    assert @file_import.errors.of_kind?(:healthcare_facility, :blank)
  end

  test "should not be valid without filename" do
    @file_import.filename = nil

    assert_not @file_import.valid?
    assert @file_import.errors.of_kind?(:filename, :blank)
  end

  test "should not be valid without checksum" do
    @file_import.checksum = nil

    assert_not @file_import.valid?
    assert @file_import.errors.of_kind?(:checksum, :blank)
  end

  test "should not be valid with an invalid checksum length" do
    @file_import.checksum = "a" * 63

    assert_not @file_import.valid?
    assert @file_import.errors.of_kind?(:checksum, :invalid)
  end

  test "should not be valid with a checksum longer than 64 characters" do
    @file_import.checksum = "a" * 65

    assert_not @file_import.valid?
    assert @file_import.errors.of_kind?(:checksum, :invalid)
  end

  test "should not be valid with non hexadecimal characters" do
    @file_import.checksum = "z" * 64

    assert_not @file_import.valid?
    assert @file_import.errors.of_kind?(:checksum, :invalid)
  end

  test "should not be valid with duplicate checksum for the same healthcare_facility" do
    existing_file_import = file_imports(:pending_import)
    @file_import.healthcare_facility = existing_file_import.healthcare_facility
    @file_import.checksum = existing_file_import.checksum

    assert_not @file_import.valid?
    assert @file_import.errors.of_kind?(:checksum, :taken)
  end

  test "should be valid with all allowed statuses" do
    %i[pending processing completed failed].each do |status|
      @file_import.status = status

      assert @file_import.valid?, "Status #{status} should be valid"
    end
  end

  test "should not be valid with an invalid status" do
    @file_import.status = "unknown"

    assert_not @file_import.valid?
    assert @file_import.errors.of_kind?(:status, :inclusion)
  end

  test "should not be valid without a status" do
    @file_import.status = nil

    assert_not @file_import.valid?
    assert @file_import.errors.of_kind?(:status, :inclusion)
  end

  test "should be pending by default" do
    file_import = FileImport.new

    assert_equal "pending", file_import.status
    assert file_import.pending?
  end

  test "should create a file import" do
    assert_difference "FileImport.count", 1 do
      @file_import.save!
    end

    assert @file_import.persisted?
    assert_equal @facility.id, @file_import.reload.healthcare_facility_id
  end

  test "should have many measurements" do
    file_import = file_imports(:completed_import)

    assert_includes file_import.measurements,
      measurements(:measurement_one)
  end

  test "should restrict deletion when measurements exist" do
    file_import = file_imports(:completed_import)

    assert_no_difference("FileImport.count") do
      assert_not file_import.destroy
    end

    assert file_import.errors[:base].present?
    assert FileImport.exists?(file_import.id)
  end

  test "should allow deletion when no measurements exist" do
    file_import = file_imports(:pending_import)

    assert_difference("FileImport.count", -1) do
      file_import.destroy!
    end
  end
end
