class HealthcareFacility < ApplicationRecord
  has_many :file_imports, dependent: :restrict_with_error
  validates :name, presence: true
  validates :code, presence: true, uniqueness: true
  validates :sftp_username, presence: true, uniqueness: true
  validates :active, inclusion: { in: [ true, false ] }
end
