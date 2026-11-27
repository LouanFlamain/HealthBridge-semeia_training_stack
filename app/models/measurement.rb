class Measurement < ApplicationRecord
  belongs_to :file_import

  validates :patient_identifier, presence: true

  validates :source_row,
    numericality: {
      only_integer: true,
      greater_than: 0
    },
    uniqueness: {
      scope: :file_import_id
    }

  validates :heart_rate,
    numericality: {
      only_integer: true,
      in: 0..300
    }

  validates :temperature,
    numericality: {
      in: 0..60
    }

  validates :oxygen_saturation,
    numericality: {
      only_integer: true,
      in: 0..100
    }
end
