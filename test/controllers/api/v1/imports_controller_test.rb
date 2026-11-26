require "test_helper"

class Api::V1::ImportsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @facility = healthcare_facilities(:hospital_one)
    @file_import = file_imports(:pending_import)
  end

  # index
  test "should get all imports" do
    get api_v1_imports_index_url

    assert_response :ok

    body = JSON.parse(response.body)

    assert_equal FileImport.count, body.length
  end

  test "should only expose public import attributes" do
    get api_v1_imports_index_url

    assert_response :ok

    body = JSON.parse(response.body)

    expected_keys = [
      "id",
      "healthcare_facility_id",
      "filename",
      "status",
      "processed_at",
      "created_at",
      "healthcare_facility"
    ]

    expected_facility_keys = [
      "id",
      "name",
      "code"
    ]

    assert_not_empty body

    body.each do |file_import|
      assert_equal expected_keys.sort, file_import.keys.sort
      assert_equal expected_facility_keys.sort, file_import["healthcare_facility"].keys.sort
    end
  end

  test "should filter imports by status" do
    get api_v1_imports_index_url,
      params: { status: "failed" }

    assert_response :ok

    body = JSON.parse(response.body)

    assert_not_empty body

    assert_equal FileImport.where(status: "failed").count, body.length

    body.each do |file_import|
      assert_equal "failed", file_import["status"]
    end
  end

  test "should filter imports by facility" do
    get api_v1_imports_index_url,
      params: { facility_id: @facility.id }

    assert_response :ok

    body = JSON.parse(response.body)

    assert_not_empty body

    assert_equal @facility.file_imports.count, body.length

    body.each do |file_import|
      assert_equal @facility.id, file_import["healthcare_facility_id"]
    end
  end

  test "should filter imports by status and facility" do
    get api_v1_imports_index_url,
      params: {
        status: "pending",
        facility_id: @facility.id
      }

    assert_response :ok

    body = JSON.parse(response.body)

    assert_equal 1, body.length
    assert_equal @file_import.id, body.first["id"]
  end

  test "should reject an invalid status filter" do
    get api_v1_imports_index_url,
      params: { status: "unknown" }

    assert_response :bad_request

    body = JSON.parse(response.body)

    assert_equal "Invalid status", body["error"]
  end

  test "should reject an invalid facility id filter" do
    get api_v1_imports_index_url,
      params: { facility_id: "abc" }

    assert_response :bad_request

    body = JSON.parse(response.body)

    assert_equal "Invalid facility id", body["error"]
  end

  test "should return an empty list without matching imports" do
    get api_v1_imports_index_url,
      params: { status: "processing" }

    assert_response :ok

    body = JSON.parse(response.body)

    assert_equal [], body
  end

  # show
  test "should get a file import by id" do
    get api_v1_imports_show_url(@file_import.id)

    assert_response :ok

    body = JSON.parse(response.body)

    assert_equal @file_import.id, body["id"]
    assert_equal @file_import.filename, body["filename"]
    assert_equal @file_import.status, body["status"]

    assert_equal @file_import.healthcare_facility_id,
      body["healthcare_facility_id"]

    assert_equal @facility.id,
      body["healthcare_facility"]["id"]

    assert_equal @facility.name,
      body["healthcare_facility"]["name"]

    assert_equal @facility.code,
      body["healthcare_facility"]["code"]
  end

  test "should only expose public import details" do
    get api_v1_imports_show_url(@file_import.id)

    assert_response :ok

    body = JSON.parse(response.body)

    expected_keys = [
      "id",
      "healthcare_facility_id",
      "filename",
      "status",
      "processed_at",
      "created_at",
      "healthcare_facility"
    ]

    expected_facility_keys = [
      "id",
      "name",
      "code"
    ]

    assert_equal expected_keys.sort,
      body.keys.sort

    assert_equal expected_facility_keys.sort,
      body["healthcare_facility"].keys.sort
  end

  test "should return not found for an unknown import" do
    get api_v1_imports_show_url(0)

    assert_response :not_found

    body = JSON.parse(response.body)

    assert_equal "Ressource not found", body["error"]
  end
end
