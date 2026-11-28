class ProcessImportJob < ApplicationJob
  queue_as :imports

  self.enqueue_after_transaction_commit = false

  discard_on ActiveRecord::RecordNotFound

  def perform(import_id)
    Imports::Process.new(import_id: import_id).call
  end
end
