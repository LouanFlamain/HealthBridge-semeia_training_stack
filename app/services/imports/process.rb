module Imports
  class Process
    class InvalidPayload < StandardError
    end

    def initialize(import_id:)
      @import_id = import_id
    end

    def call
      file_import = FileImport.find(@import_id)

      file_import.with_lock do
        next file_import unless file_import.pending?

        file_import.update!(status: :processing)

        begin
          FileImport.transaction(requires_new: true) do
            process_measurements(file_import)

            file_import.update!(
              status: :completed,
              processed_at: Time.current,
              error_message: nil
            )
          end
        rescue InvalidPayload => error
          file_import.reload

          file_import.update!(
            status: :failed,
            error_message: error.message,
            processed_at: nil
          )
        end

        file_import
      end
    end

    private

    def process_measurements(file_import)
      payload = file_import.payload

      unless payload.is_a?(Hash)
        raise InvalidPayload, "Payload must be a JSON object"
      end

      measurements = payload["measurements"]

      unless measurements.is_a?(Array) && measurements.any?
        raise InvalidPayload, "Measurements must be a non-empty array"
      end

      measurements.each.with_index(1) do |measurement, source_row|
        validate_measurement!(measurement, source_row)

      Measurement.create!(
        file_import_id: file_import.id,
        source_row: source_row,
        patient_identifier: measurement["patient_id"],
        heart_rate: measurement["heart_rate"],
        temperature: measurement["temperature"],
        oxygen_saturation: measurement["oxygen_saturation"]
      )
      end
    end

    def validate_measurement!(measurement, source_row)
      unless measurement.is_a?(Hash)
        raise InvalidPayload, "Row #{source_row}: must be an object"
      end

      patient_id = measurement["patient_id"]
      heart_rate = measurement["heart_rate"]
      temperature = measurement["temperature"]
      oxygen_saturation = measurement["oxygen_saturation"]

      unless patient_id.is_a?(String) && patient_id.present?
        raise InvalidPayload, "Row #{source_row}: invalid patient_id"
      end

      unless heart_rate.is_a?(Integer) && heart_rate.between?(0, 300)
        raise InvalidPayload, "Row #{source_row}: invalid heart_rate"
      end

      unless temperature.is_a?(Numeric) && temperature.between?(0, 60)
        raise InvalidPayload, "Row #{source_row}: invalid temperature"
      end

      unless oxygen_saturation.is_a?(Integer) && oxygen_saturation.between?(0, 100)
        raise InvalidPayload, "Row #{source_row}: invalid oxygen_saturation"
      end
    end
  end
end
