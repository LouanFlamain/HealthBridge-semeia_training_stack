class CollectSftpFilesJob < ApplicationJob
  queue_as :sftp

  def perform(
    root: ENV.fetch("SFTP_ROOT"),
    usernames: ENV.fetch("SFTP_USERNAMES").split(",")
  )
    usernames.each do |username|
      Sftp::Collect.new(
        root: root,
        username: username.strip
      ).call
    end
  end
end
