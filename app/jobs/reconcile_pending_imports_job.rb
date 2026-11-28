class ReconcilePendingImportsJob < ApplicationJob
  queue_as :default

  BATCH_LIMIT = 100

  def perform
    cutoff = Imports::Enqueue::RECONCILIATION_DELAY.ago

    FileImport.pending
      .where(
        "COALESCE(last_enqueued_at, created_at) <= ?",
        cutoff
      )
      .where(
        "reconciliation_attempts < ?",
        Imports::Enqueue::MAX_RECONCILIATION_ATTEMPTS
      )
      .limit(BATCH_LIMIT)
      .find_each do |file_import|
        Imports::Enqueue.new(
          file_import: file_import,
          reconcile: true
        ).call
      end
  rescue Imports::Enqueue::Unavailable => error
    Rails.logger.warn(
      "Import reconciliation interrupted: #{error.message}"
    )
  end
end
