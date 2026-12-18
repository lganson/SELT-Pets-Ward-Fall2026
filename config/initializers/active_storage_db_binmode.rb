# frozen_string_literal: true

# Liam's review on !70 (issue #196): on Windows, reopened multipart Tempfiles
# open in text mode, so ActiveStorage::Service::DBService#upload's `io.read`
# translates CRLF and stops at 0x1A (Ctrl-Z), raising ActiveStorage::IntegrityError.
# Switch the IO to binary mode before reading so the MD5 checksum always matches.
module ActiveStorageDBBinmodePatch
  def upload(key, io, checksum: nil, **options)
    io.binmode if io.respond_to?(:binmode)
    super
  end
end

Rails.application.config.after_initialize do
  require "active_storage/service/db_service"

  unless ActiveStorage::Service::DBService < ActiveStorageDBBinmodePatch
    ActiveStorage::Service::DBService.prepend(ActiveStorageDBBinmodePatch)
  end
end
