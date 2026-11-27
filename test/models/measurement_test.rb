require "test_helper"

class MeasurementTest < ActiveSupport::TestCase
  setup do
    @file_import = file_imports(:pending_import)

    @measurement = Measurement.new(
      file_import: @file_import,
      source_row: 1,
      patient_identifier: "PAT-TEST-002",
      heart_rate: 82,
      temperature: 37.25,
      oxygen_saturation: 98
    )
  end

  test "should be valid with valid attributes" do
    assert @measurement.valid?
  end

  test "should persist a valid measurement" do
    assert_difference("Measurement.count", 1) do
      @measurement.save!
    end

    assert @measurement.persisted?
  end

  test "should belong to a file import" do
    assert_equal @file_import, @measurement.file_import
  end

  test "should require a file import" do
    @measurement.file_import = nil

    assert_not @measurement.valid?
    assert @measurement.errors.of_kind?(:file_import, :blank)
  end

  test "should require a patient identifier" do
    @measurement.patient_identifier = nil

    assert_not @measurement.valid?
    assert @measurement.errors.of_kind?(:patient_identifier, :blank)
  end

  test "should reject a blank patient identifier" do
    @measurement.patient_identifier = "   "

    assert_not @measurement.valid?
    assert @measurement.errors.of_kind?(:patient_identifier, :blank)
  end

  [ :source_row, :heart_rate, :temperature, :oxygen_saturation ].each do |attribute|
    test "should require #{attribute}" do
      @measurement[attribute] = nil

      assert_not @measurement.valid?
      assert @measurement.errors.of_kind?(attribute, :not_a_number)
    end
  end

  [ :source_row, :heart_rate, :oxygen_saturation ].each do |attribute|
    test "should require #{attribute} to be an integer" do
      @measurement[attribute] = 12.5

      assert_not @measurement.valid?
      assert @measurement.errors.of_kind?(attribute, :not_an_integer)
    end
  end

  [ :source_row, :heart_rate, :temperature, :oxygen_saturation ].each do |attribute|
    test "should reject non-numeric #{attribute}" do
      @measurement[attribute] = "invalid"

      assert_not @measurement.valid?
      assert @measurement.errors.of_kind?(attribute, :not_a_number)
    end
  end

  test "should accept a decimal temperature" do
    @measurement.temperature = 37.25

    assert @measurement.valid?
    assert_equal BigDecimal("37.25"), @measurement.temperature
  end

  test "should accept heart rate boundaries" do
    [ 0, 300 ].each do |value|
      @measurement.heart_rate = value

      assert @measurement.valid?, "Heart rate #{value} should be valid"
    end
  end

  test "should reject heart rate outside boundaries" do
    [ -1, 301 ].each do |value|
      @measurement.heart_rate = value

      assert_not @measurement.valid?
      assert @measurement.errors.of_kind?(:heart_rate, :in)
    end
  end

test "should accept temperature boundaries" do
  [ 0, 60 ].each do |value|
    @measurement.temperature = value

    assert @measurement.valid?, "Temperature #{value} should be valid"
  end
end

  test "should reject temperature outside boundaries" do
    [ -0.01, 60.01 ].each do |value|
      @measurement.temperature = value

      assert_not @measurement.valid?
      assert @measurement.errors.of_kind?(:temperature, :in)
    end
  end

test "should accept oxygen saturation boundaries" do
  [ 0, 100 ].each do |value|
    @measurement.oxygen_saturation = value

    assert @measurement.valid?, "Oxygen saturation #{value} should be valid"
  end
end

  test "should reject oxygen saturation outside boundaries" do
    [ -1, 101 ].each do |value|
      @measurement.oxygen_saturation = value

      assert_not @measurement.valid?
      assert @measurement.errors.of_kind?(:oxygen_saturation, :in)
    end
  end

  test "should require a positive source row" do
    [ 0, -1 ].each do |value|
      @measurement.source_row = value

      assert_not @measurement.valid?
      assert @measurement.errors.of_kind?(:source_row, :greater_than)
    end
  end

  test "should reject duplicate source row within the same import" do
    existing_measurement = measurements(:measurement_one)

    @measurement.file_import = existing_measurement.file_import
    @measurement.source_row = existing_measurement.source_row

    assert_not @measurement.valid?
    assert @measurement.errors.of_kind?(:source_row, :taken)
  end

  test "should allow the same source row in different imports" do
    existing_measurement = measurements(:measurement_one)

    @measurement.source_row = existing_measurement.source_row

    assert_not_equal existing_measurement.file_import, @measurement.file_import
    assert @measurement.valid?
  end

  test "should allow different source rows within the same import" do
    existing_measurement = measurements(:measurement_one)

    @measurement.file_import = existing_measurement.file_import
    @measurement.source_row = existing_measurement.source_row + 1

    assert @measurement.valid?
  end

  test "should allow multiple measurements for the same patient" do
    existing_measurement = measurements(:measurement_one)

    @measurement.file_import = existing_measurement.file_import
    @measurement.patient_identifier = existing_measurement.patient_identifier
    @measurement.source_row = existing_measurement.source_row + 1

    assert @measurement.valid?
  end

  test "should enforce source row uniqueness at database level" do
    existing_measurement = measurements(:measurement_one)

    duplicate = existing_measurement.dup

    assert_raises(ActiveRecord::RecordNotUnique) do
      Measurement.transaction(requires_new: true) do
        duplicate.save!(validate: false)
      end
    end
  end

  [
    :file_import_id,
    :source_row,
    :patient_identifier,
    :heart_rate,
    :temperature,
    :oxygen_saturation
  ].each do |attribute|
    test "should enforce #{attribute} not null constraint" do
      measurement = measurements(:measurement_one)

      assert_raises(ActiveRecord::NotNullViolation) do
        Measurement.transaction(requires_new: true) do
          measurement.update_columns(attribute => nil)
        end
      end
    end
  end

  test "should enforce file import foreign key" do
    measurement = measurements(:measurement_one)

    nonexistent_id = FileImport.maximum(:id) + 1

    assert_raises(ActiveRecord::InvalidForeignKey) do
      Measurement.transaction(requires_new: true) do
        measurement.update_columns(file_import_id: nonexistent_id)
      end
    end
  end
end
