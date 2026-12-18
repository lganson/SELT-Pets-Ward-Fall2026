# frozen_string_literal: true

require "rails_helper"
require "digest"
require "active_storage/service/db_service"

# Liam's review on !70 (issue #196): verifies DBService#upload puts IO into binary
# mode before reading so binary uploads with CRLF / 0x1A never fail MD5 checks on Windows.
RSpec.describe ActiveStorageDBBinmodePatch do
  it "prepends onto ActiveStorage::Service::DBService" do
    expect(ActiveStorage::Service::DBService.ancestors).to include(described_class)
  end

  it "calls binmode on the IO before reading bytes and validating the checksum" do
    binary_bytes = "\xFF\xD8\xFF\xE0\r\n\x1Abinary-payload".b
    checksum = Digest::MD5.base64digest(binary_bytes)
    io = StringIO.new(binary_bytes)
    binmode_called = false

    io.define_singleton_method(:binmode) do
      binmode_called = true
      self
    end

    service = ActiveStorage::Service::DBService.new
    key = "binmode-test-#{SecureRandom.hex(8)}"

    expect { service.upload(key, io, checksum: checksum) }.not_to raise_error
    expect(binmode_called).to be(true)
    expect(ActiveStorageDB::File.find_by!(ref: key).data).to eq(binary_bytes)
  end
end
