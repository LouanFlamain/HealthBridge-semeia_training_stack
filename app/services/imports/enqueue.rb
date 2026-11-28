module Imports
  class Enqueue
    RECONCILIATION_DELAY = 1.hour
    MAX_RECONCILIATION_ATTEMPTS = 3

    class Unavailable < StandardError
    end

    def initialize(file_import:, reconcile: false)
      @file_import = file_import
      @reconcile = reconcile
    end

    def call
      @file_import.with_lock do
        next unless @file_import.pending?

        if @reconcile
          next unless eligible_for_reconciliation?
        end

        job = ProcessImportJob.perform_later(@file_import.id)

        unless job
          raise Unavailable, "Unable to enqueue import"
        end

        @file_import.last_enqueued_at = Time.current

        if @reconcile
          @file_import.reconciliation_attempts += 1
        end

        @file_import.save!

        job
      end
    rescue RedisClient::Error => error
      Rails.logger.error(
        "Import enqueue failed: " \
        "import_id=#{@file_import.id} " \
        "error=#{error.class}"
      )

      raise Unavailable, "Unable to enqueue import"
    end

    private

    def eligible_for_reconciliation?
      last_activity = @file_import.last_enqueued_at ||
        @file_import.created_at

      last_activity <= RECONCILIATION_DELAY.ago &&
        @file_import.reconciliation_attempts <
          MAX_RECONCILIATION_ATTEMPTS
    end
  end
end
