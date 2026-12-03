require "test_helper"
require "tempfile"
include ActiveJob::TestHelper

class Api::V1::ImportsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @api_token, token = ApiToken.issue!(name: "Test client", scopes: [ "read", "write" ])
    @api_headers = {
      "Authorization" => "Bearer #{token}"
    }
    @facility = healthcare_facilities(:hospital_one)
    @file_import = file_imports(:pending_import)
  end

  # index
  test "should get all imports" do
    get api_v1_imports_index_url, headers: @api_headers

    assert_response :ok

    body = JSON.parse(response.body)

    assert_equal FileImport.count, body.length
  end

  test "should only expose public import attributes" do
    get api_v1_imports_index_url, headers: @api_headers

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

  # index
  test "should filter imports by status" do
    get api_v1_imports_index_url,
      params: { status: "failed" },
      headers: @api_headers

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
      params: { facility_id: @facility.id },
      headers: @api_headers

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
      },
      headers: @api_headers

    assert_response :ok

    body = JSON.parse(response.body)

    assert_equal 1, body.length
    assert_equal @file_import.id, body.first["id"]
  end

  test "should reject an invalid status filter" do
    get api_v1_imports_index_url,
      params: { status: "unknown" },
      headers: @api_headers

    assert_response :bad_request

    body = JSON.parse(response.body)

    assert_equal "Invalid status", body["error"]
  end

  test "should reject an invalid facility id filter" do
    get api_v1_imports_index_url,
      params: { facility_id: "abc" },
      headers: @api_headers

    assert_response :bad_request

    body = JSON.parse(response.body)

    assert_equal "Invalid facility id", body["error"]
  end

  test "should return an empty list without matching imports" do
    get api_v1_imports_index_url,
      params: { status: "processing" },
      headers: @api_headers

    assert_response :ok

    body = JSON.parse(response.body)

    assert_equal [], body
  end

  # show
  test "should get a file import by id" do
    get api_v1_imports_show_url(@file_import.id),
    headers: @api_headers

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
    get api_v1_imports_show_url(@file_import.id),
    headers: @api_headers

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
    get api_v1_imports_show_url(0),
    headers: @api_headers

    assert_response :not_found

    body = JSON.parse(response.body)

    assert_equal "Ressource not found", body["error"]
  end

  # create
  test "should register an uploaded JSON file" do
    file = fixture_file_upload(
      "measurements.json",
      "application/json"
    )

    assert_difference "FileImport.count", 1 do
      post api_v1_imports_create_url,
        params: { file: file }, headers: @api_headers

      assert_response :ok
    end

    body = JSON.parse(response.body)

    assert_equal "measurements.json", body["filename"]
    assert_equal "pending", body["status"]

    assert_equal @facility.id,
      body["healthcare_facility_id"]

    file_import = FileImport.find(body["id"])

    assert_equal "measurements.json", file_import.filename
    assert_equal "pending", file_import.status

    assert_equal @facility.id,
      file_import.healthcare_facility_id

    assert_equal JSON.parse(file_fixture("measurements.json").read),
      file_import.payload
  end

  test "should not register the same uploaded file twice" do
    post api_v1_imports_create_url,
      params: {
        file: fixture_file_upload(
          "measurements.json",
          "application/json"
        )
      }, headers: @api_headers

    assert_response :ok

    first_body = JSON.parse(response.body)

    assert_no_difference "FileImport.count" do
      post api_v1_imports_create_url,
        params: {
          file: fixture_file_upload(
            "measurements.json",
            "application/json"
          )
        }, headers: @api_headers

      assert_response :ok
    end

    second_body = JSON.parse(response.body)

    assert_equal first_body["id"], second_body["id"]
  end

  test "should reject a request without a file" do
    assert_no_difference "FileImport.count" do
      post api_v1_imports_create_url,
        params: {}, headers: @api_headers

      assert_response :bad_request
    end

    body = JSON.parse(response.body)

    assert_equal "Invalid request parameters",
      body["error"]
  end

  test "should reject a non-file parameter" do
    assert_no_difference "FileImport.count" do
      post api_v1_imports_create_url,
        params: { file: "hello" },
        headers: @api_headers,
        as: :json

      assert_response :bad_request
    end

    body = JSON.parse(response.body)

    assert_equal "A file is required", body["error"]
  end

  test "should reject an uploaded file with invalid JSON" do
    file = fixture_file_upload(
      "invalid.json",
      "application/json"
    )

    assert_no_difference "FileImport.count" do
      post api_v1_imports_create_url,
        params: { file: file }, headers: @api_headers

      assert_response :unprocessable_content
    end

    body = JSON.parse(response.body)

    assert_equal "Invalid JSON format", body["error"]
  end

  test "should reject an oversized file" do
    Tempfile.create([ "oversized", ".json" ]) do |temp_file|
      temp_file.write("a" * (1.megabytes + 1))

      file = Rack::Test::UploadedFile.new(
        temp_file.path,
        "application/json"
      )

      assert_no_difference "FileImport.count" do
        post api_v1_imports_create_url,
          params: { file: file }, headers: @api_headers

        assert_response 413
      end

      body = JSON.parse(response.body)

      assert_equal "File is too large", body["error"]
    end
  end

  test "should reject a file from an unknown facility" do
    file = fixture_file_upload(
      "unknown_facility.json",
      "application/json"
    )

    assert_no_difference "FileImport.count" do
      post api_v1_imports_create_url,
        params: { file: file }, headers: @api_headers

      assert_response :unprocessable_content
    end

    body = JSON.parse(response.body)

    assert_equal "Healthcare facility not found",
      body["error"]
  end

  test "should reject a file from an inactive facility" do
    file = fixture_file_upload(
      "inactive_facility.json",
      "application/json"
    )

    assert_no_difference "FileImport.count" do
      post api_v1_imports_create_url,
        params: { file: file }, headers: @api_headers

      assert_response :conflict
    end

    body = JSON.parse(response.body)

    assert_equal "Healthcare facility is inactive",
      body["error"]
  end

  test "should enqueue an import processing job after upload" do
    file = fixture_file_upload(
      "measurements.json",
      "application/json"
    )

    assert_enqueued_jobs(1, only: ProcessImportJob) do
      post api_v1_imports_create_url,
        params: { file: file }, headers: @api_headers
    end

    assert_response :ok

    response_body = JSON.parse(response.body)

    assert_enqueued_with(
      job: ProcessImportJob,
      args: [ response_body["id"] ],
      queue: "imports"
    )

    assert FileImport.find(response_body["id"]).pending?
  end

  test "should not enqueue a job for invalid JSON" do
    file = fixture_file_upload(
      "invalid.json",
      "application/json"
    )

    assert_no_enqueued_jobs(only: ProcessImportJob) do
      post api_v1_imports_create_url,
        params: { file: file }, headers: @api_headers
    end

    assert_response :unprocessable_content
  end

  test "should retry a failed import" do
    file_import = file_imports(:failed_import)

    assert_enqueued_with(
      job: ProcessImportJob,
      args: [ file_import.id ],
      queue: "imports"
    ) do
      post api_v1_imports_retry_url(id: file_import.id), headers: @api_headers
    end

    assert_response :accepted

    file_import.reload

    assert file_import.pending?
    assert_nil file_import.error_message
    assert_nil file_import.processed_at
    assert_not_nil file_import.last_enqueued_at
    assert_equal 0, file_import.reconciliation_attempts
  end

  test "should retry a pending import" do
    file_import = file_imports(:pending_import)

    assert_enqueued_with(
      job: ProcessImportJob,
      args: [ file_import.id ]
    ) do
      post api_v1_imports_retry_url(id: file_import.id), headers: @api_headers
    end

    assert_response :accepted
  end

  test "should not retry a completed import" do
    file_import = file_imports(:completed_import)

    assert_no_enqueued_jobs(only: ProcessImportJob) do
      post api_v1_imports_retry_url(id: file_import.id), headers: @api_headers
    end

    assert_response :conflict
    assert file_import.reload.completed?
  end

  test "should not retry a processing import" do
    file_import = file_imports(:pending_import)
    file_import.update!(status: :processing)

    assert_no_enqueued_jobs(only: ProcessImportJob) do
      post api_v1_imports_retry_url(id: file_import.id), headers: @api_headers
    end

    assert_response :conflict
  end

  test "should return not found when retrying an unknown import" do
    nonexistent_id = FileImport.maximum(:id) + 1

    post api_v1_imports_retry_url(id: nonexistent_id), headers: @api_headers

    assert_response :not_found
  end
end
