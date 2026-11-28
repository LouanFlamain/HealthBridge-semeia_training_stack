class FileImport < ApplicationRecord
  belongs_to :healthcare_facility
  has_many :measurements, dependent: :restrict_with_error


  enum :status, {
    pending: "pending",
    processing: "processing",
    completed: "completed",
    failed: "failed"
  }, validate: true

  validates :filename, presence: true
  validates :checksum, presence: true, format: { with: /\A[0-9a-f]{64}\z/ }, uniqueness: { scope: :healthcare_facility_id }
  validates :reconciliation_attempts,
  numericality: {
    only_integer: true,
    greater_than_or_equal_to: 0
  }
end
