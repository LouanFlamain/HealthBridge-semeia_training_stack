require "test_helper"

class Api::V1::FacilitiesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @api_token, token = ApiToken.issue!(name: "Test client", scopes: [ "read", "write" ])
    @api_headers = {
      "Authorization" => "Bearer #{token}"
    }
    @facility = healthcare_facilities(:hospital_one)

    @valid_attributes = {
      name: "New hospital",
      code: "HOSP-NEW",
      sftp_username: "new_hospital",
      active: true
    }
  end

  test "should get all facilities" do
    get api_v1_facilities_index_url, headers: @api_headers
    body = JSON.parse(response.body)

    assert_response :ok
    assert_equal HealthcareFacility.count, body.length
  end
  test "should only expose public facility attributes" do
    get api_v1_facilities_index_url, headers: @api_headers
    body = JSON.parse(response.body)

    body.each do |facility|
      assert_equal %w[id name code active].sort, facility.keys.sort
    end
  end

  test "should get a facility by id" do
    get api_v1_facilities_show_url(@facility.id), headers: @api_headers
    body = JSON.parse(response.body)

    assert_response :ok
    assert_equal @facility.id, body["id"]
    assert_equal @facility.code, body["code"]
    assert_equal @facility.name, body["name"]
    assert_equal @facility.active, body["active"]
  end

  test "should return not found for an unknown facility" do
    get api_v1_facilities_show_url(0), headers: @api_headers
    body = JSON.parse(response.body)

    assert_response :not_found
    assert_equal "Ressource not found", body["error"]
  end

  test "should create a facility" do
    assert_difference "HealthcareFacility.count", 1 do
      post api_v1_facilities_create_url,
        params: { facility: @valid_attributes }, headers: @api_headers,
        as: :json

      puts response.status
      puts response.body
    end

    assert_response :created
    assert_empty response.body
  end

  test "should not create a facility with invalid attributes" do
    @valid_attributes[:name] = nil

    assert_no_difference "HealthcareFacility.count" do
      post api_v1_facilities_create_url,
        params: { facility: @valid_attributes }, headers: @api_headers,
        as: :json

      assert_response :unprocessable_content
    end

    body = JSON.parse(response.body)

    assert_not_empty body["errors"]
  end

  test "should not create a facility with a duplicate code" do
    @valid_attributes[:code] = @facility.code

    assert_no_difference "HealthcareFacility.count" do
      post api_v1_facilities_create_url,
        params: { facility: @valid_attributes }, headers: @api_headers,
        as: :json

      assert_response :unprocessable_content
    end

    body = JSON.parse(response.body)

    assert_includes body["errors"], "Code has already been taken"
  end

  test "should not create a facility without parameters" do
    assert_no_difference "HealthcareFacility.count" do
      post api_v1_facilities_create_url,
        params: {}, headers: @api_headers,
        as: :json

      assert_response :bad_request
    end

    body = JSON.parse(response.body)

    assert_equal "Invalid request parameters", body["error"]
  end

  test "should update a facility" do
    assert_changes -> { @facility.reload.name },
      to: "Updated hospital" do
      patch api_v1_facilities_update_url(@facility.id),
        params: {
          facility: {
            name: "Updated hospital",
            active: false
          }
        }, headers: @api_headers,
        as: :json

      assert_response :no_content
    end

    assert_empty response.body
    assert_equal false, @facility.reload.active
  end

  test "should not update a facility with invalid attributes" do
    assert_no_changes -> { @facility.reload.name } do
      patch api_v1_facilities_update_url(@facility.id),
        params: {
          facility: {
            name: nil
          }
        }, headers: @api_headers,
        as: :json

      assert_response :unprocessable_content
    end

    body = JSON.parse(response.body)

    assert_not_empty body["errors"]
  end

  test "should return not found when updating an unknown facility" do
    patch api_v1_facilities_update_url(0),
      params: {
        facility: {
          active: false
        }
      }, headers: @api_headers,
      as: :json

    assert_response :not_found

    body = JSON.parse(response.body)

    assert_equal "Ressource not found", body["error"]
  end

  test "should not allow updating the facility id" do
    original_id = @facility.id

    patch api_v1_facilities_update_url(@facility.id),
      params: {
        facility: {
          id: 999999,
          name: "Updated hospital"
        }
      }, headers: @api_headers,
      as: :json

    assert_response :no_content

    @facility.reload

    assert_equal original_id, @facility.id
    assert_equal "Updated hospital", @facility.name

    assert_not HealthcareFacility.exists?(999999)
  end

  test "should not update a facility without parameters" do
    assert_no_changes -> { @facility.reload.attributes } do
      patch api_v1_facilities_update_url(@facility.id),
        params: {}, headers: @api_headers,
        as: :json

      assert_response :bad_request
    end

    body = JSON.parse(response.body)

    assert_equal "Invalid request parameters", body["error"]
  end
end
