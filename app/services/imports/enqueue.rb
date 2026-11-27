module Imports
  class Enqueue
    class Unavailable < StandardError
    end

    def initialize(file_import:)
      @file_import = file_import
    end

    def call
      return unless @file_import.pending?

      job = ProcessImportJob.perform_later(@file_import.id)

      unless job
        raise Unavailable, "Unable to enqueue import"
      end

      job
    rescue RedisClient::Error => error
      Rails.logger.error(
        "Import enqueue failed: " \
        "import_id=#{@file_import.id} " \
        "error=#{error.class}"
      )

      raise Unavailable, "Unable to enqueue import"
    end
  end
end
