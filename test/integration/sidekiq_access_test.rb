require "test_helper"

class SidekiqAccessTest < ActionDispatch::IntegrationTest
  test "guest should not access sidekiq" do
    get "/sidekiq/"

    assert_response :not_found
  end

  test "viewer should not access sidekiq" do
    sign_in_as(users(:two))

    get "/sidekiq/"

    assert_response :not_found
  end

  test "admin should access sidekiq" do
    sign_in_as(users(:one))

    get "/sidekiq/"

    assert_response :ok
  end

  test "viewer should not access nested sidekiq routes" do
    sign_in_as(users(:two))

    get "/sidekiq/retries"

    assert_response :not_found
  end

  test "admin should lose access after logout" do
    sign_in_as(users(:one))

    delete session_path

    get "/sidekiq/"

    assert_response :not_found
  end

  test "admin should lose access after role downgrade" do
    user = users(:one)

    sign_in_as(user)

    user.viewer!

    get "/sidekiq/"

    assert_response :not_found
  end
end
