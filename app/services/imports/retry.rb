module Imports
  class Retry
    class InvalidStatus < StandardError
    end

    def initialize(file_import:)
      @file_import = file_import
    end

    def call
      @file_import.with_lock do
        unless @file_import.failed? || @file_import.pending?
          raise InvalidStatus, "Import cannot be retried"
        end

        @file_import.update!(
          status: :pending,
          error_message: nil,
          processed_at: nil,
          last_enqueued_at: nil,
          reconciliation_attempts: 0
        )
      end

      Imports::Enqueue.new(file_import: @file_import).call

      @file_import.reload
    end
  end
end
