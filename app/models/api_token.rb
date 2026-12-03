require "digest"
require "securerandom"

class ApiToken < ApplicationRecord
  TOKEN_FORMAT = /\Ahb_[0-9a-f]{64}\z/
  ALLOWED_SCOPES = %w[read write].freeze

  validates :name, presence: true

  validates :token_digest,
    presence: true,
    uniqueness: true,
    format: { with: /\A[0-9a-f]{64}\z/ }

  validates :expires_at, presence: true

  validates :scopes, presence: true

  validate :validate_scopes

  scope :active, -> {
    where(revoked_at: nil)
      .where("expires_at > ?", Time.current)
  }

  def self.issue!(
    name:,
    expires_at: 90.days.from_now,
    scopes: [ "read" ]
  )
    token = "hb_#{SecureRandom.hex(32)}"

    record = create!(
      name: name,
      token_digest: Digest::SHA256.hexdigest(token),
      expires_at: expires_at,
      scopes: scopes
    )

    [ record, token ]
  end

  def self.authenticate(token)
    return unless token.is_a?(String)
    return unless token.match?(TOKEN_FORMAT)

    active.find_by(
      token_digest: Digest::SHA256.hexdigest(token)
    )
  end

  def allows?(scope)
    scopes.include?(scope.to_s)
  end

  def revoke!
    update!(revoked_at: Time.current)
  end

  def revoked?
    revoked_at.present?
  end

  def expired?
    expires_at <= Time.current
  end

  private

  def validate_scopes
    invalid_scopes = Array(scopes) - ALLOWED_SCOPES

    if invalid_scopes.any?
      errors.add(:scopes, "contains invalid permissions")
    end
  end
end
