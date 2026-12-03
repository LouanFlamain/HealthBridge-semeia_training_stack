require "test_helper"

class ApiTokenTest < ActiveSupport::TestCase
  test "should issue a secure token" do
    record, token = ApiToken.issue!(name: "Test client")

    assert_match ApiToken::TOKEN_FORMAT, token

    assert_equal Digest::SHA256.hexdigest(token),
      record.token_digest

    assert_not_equal token, record.token_digest
  end

  test "should authenticate a valid token" do
    record, token = ApiToken.issue!(name: "Test client")

    assert_equal record, ApiToken.authenticate(token)
  end

  test "should reject an unknown token" do
    token = "hb_#{SecureRandom.hex(32)}"

    assert_nil ApiToken.authenticate(token)
  end

  test "should reject a malformed token" do
    assert_nil ApiToken.authenticate("invalid")
    assert_nil ApiToken.authenticate(nil)
  end

  test "should reject a revoked token" do
    record, token = ApiToken.issue!(name: "Test client")

    record.revoke!

    assert record.revoked?
    assert_nil ApiToken.authenticate(token)
  end

  test "should reject an expired token" do
    record, token = ApiToken.issue!(
      name: "Test client",
      expires_at: 1.day.ago
    )

    assert record.expired?
    assert_nil ApiToken.authenticate(token)
  end

  test "should grant read permission by default" do
    record, = ApiToken.issue!(name: "Test client")

    assert record.allows?(:read)
    assert_not record.allows?(:write)
  end

  test "should reject invalid scopes" do
    assert_raises ActiveRecord::RecordInvalid do
      ApiToken.issue!(
        name: "Test client",
        scopes: [ "invalid" ]
      )
    end
  end
end
