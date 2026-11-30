require "test_helper"

class DashboardNavigationTest < ActionDispatch::IntegrationTest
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
end
