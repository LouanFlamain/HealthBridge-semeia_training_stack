require "fileutils"
require "securerandom"

module Sftp
  class Collect
    MAX_FILE_SIZE = 1.megabyte

    class InvalidFile < StandardError
    end

    def initialize(root:, username:)
      unless username.is_a?(String) &&
          username.match?(/\A[a-z_][a-z0-9_-]*\z/)
        raise ArgumentError, "Invalid SFTP username"
      end

      @username = username

      @incoming = File.join(root, username, "incoming")

      @workspace = File.join(
        root, ".collector", username
      )

      @processing = File.join(@workspace, "processing")
      @archived = File.join(@workspace, "archived")
      @rejected = File.join(@workspace, "rejected")
    end

    def call
      prepare_directories

      lock_path = File.join(@workspace, ".collect.lock")

      File.open(
        lock_path,
        File::RDWR | File::CREAT,
        0o600
      ) do |lock|
        next unless lock.flock(File::LOCK_EX | File::LOCK_NB)

        recover_processing_files
        collect_incoming_files
      end
    end

    private

    def prepare_directories
      FileUtils.mkdir_p(
        [ @processing, @archived, @rejected ],
        mode: 0o700
      )
    end

    def recover_processing_files
      Dir.children(@processing).sort.each do |entry|
        process_batch(File.join(@processing, entry))
      end
    end

    def collect_incoming_files
      Dir.children(@incoming).sort.each do |filename|
        next unless filename.end_with?(".json")

        batch = claim_file(filename)

        process_batch(batch) if batch
      end
    end

    def claim_file(filename)
      batch = File.join(@processing, SecureRandom.uuid)

      Dir.mkdir(batch, 0o700)

      File.rename(
        File.join(@incoming, filename),
        File.join(batch, filename)
      )

      batch
    rescue Errno::ENOENT
      Dir.rmdir(batch)
      nil
    end

    def process_batch(batch)
      entries = Dir.children(batch)

      if entries.empty?
        Dir.rmdir(batch)
        return
      end

      filename = entries.fetch(0)
      path = File.join(batch, filename)

      content = read_content(path)

      file_import = Imports::Register.new(
        filename: filename,
        content: content,
        expected_sftp_username: @username
      ).call

      begin
        Imports::Enqueue.new(
          file_import: file_import
        ).call
      rescue Imports::Enqueue::Unavailable
        Rails.logger.warn(
          "SFTP import awaiting reconciliation: " \
          "import_id=#{file_import.id}"
        )
      end

      move_batch(batch, @archived)

    rescue InvalidFile,
           Imports::Register::InvalidPayload,
           Imports::Register::UnknownFacility,
           Imports::Register::InactiveFacility => error

      Rails.logger.warn(
        "SFTP file rejected: " \
        "username=#{@username} " \
        "error=#{error.message}"
      )

      move_batch(batch, @rejected)
    end

    def read_content(path)
      unless File.lstat(path).file?
        raise InvalidFile, "Not a regular file"
      end

      flags = File::RDONLY |
        File::NOFOLLOW |
        File::NONBLOCK

      File.open(path, flags) do |file|
        file.binmode

        unless file.stat.file?
          raise InvalidFile, "Not a regular file"
        end

        content = file.read(MAX_FILE_SIZE + 1) || ""

        if content.bytesize > MAX_FILE_SIZE
          raise InvalidFile, "File is too large"
        end

        content
      end
    rescue Errno::ELOOP
      raise InvalidFile, "Symbolic links are forbidden"
    end

    def move_batch(batch, destination)
      File.rename(
        batch,
        File.join(destination, File.basename(batch))
      )
    end
  end
end
