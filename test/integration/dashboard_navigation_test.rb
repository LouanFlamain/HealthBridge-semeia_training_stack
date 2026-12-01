require "test_helper"

class DashboardNavigationTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    sign_in_as(users(:one))
  end
  test "should display dashboard" do
    get root_path

    assert_response :success
    assert_select "h1", "HealthBridge Dashboard"
  end

  test "should display imports" do
    get imports_path

    assert_response :success
    assert_select "h1", "File imports"
  end

  test "should filter imports by status" do
    completed = file_imports(:completed_import)
    pending = file_imports(:pending_import)

    get imports_path, params: { status: "completed" }

    assert_response :success

    assert_select "tr[data-import-id='#{completed.id}']", 1
    assert_select "tr[data-import-id='#{pending.id}']", 0
  end

  test "should reject invalid status" do
    get imports_path, params: { status: "unknown" }

    assert_response :bad_request
  end

  test "should display import details" do
    file_import = file_imports(:completed_import)

    get import_path(file_import)

    assert_response :success

    assert_select "h1", "Import ##{file_import.id}"
    assert_select "dd", text: file_import.filename
  end

  test "should display upload form" do
    get new_import_path

    assert_response :success
    assert_select "input[type='file']", 1
  end

  test "should register and enqueue uploaded file" do
    file = fixture_file_upload(
      "measurements.json",
      "application/json"
    )

    assert_difference("FileImport.count", 1) do
      assert_enqueued_jobs(1, only: ProcessImportJob) do
        post imports_path, params: { file: file }
      end
    end

    assert_response :see_other

    follow_redirect!

    assert_response :success
    assert_select ".flash--notice", "File successfully registered"
  end

  test "should reject upload without a file" do
    assert_no_difference("FileImport.count") do
      assert_no_enqueued_jobs do
        post imports_path
      end
    end

    assert_response 422
    assert_select ".flash--alert", "A file is required"
  end

  test "should retry a failed import" do
    file_import = file_imports(:failed_import)

    assert_enqueued_with(
      job: ProcessImportJob,
      args: [ file_import.id ]
    ) do
      post retry_import_path(file_import)
    end

    assert_redirected_to import_path(file_import)
    assert_response :see_other

    assert file_import.reload.pending?
    assert_nil file_import.error_message
  end

  test "should not retry a completed import" do
    file_import = file_imports(:completed_import)

    assert_no_enqueued_jobs do
      post retry_import_path(file_import)
    end

    assert_redirected_to import_path(file_import)

    assert file_import.reload.completed?
  end
end
