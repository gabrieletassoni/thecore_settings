module ThecoreSettings
  module Uploads
    autoload :ShrineUploader, "thecore_settings/storage/shrine_uploader"

    # Shrine is the only upload engine (Paperclip, CarrierWave and Mongoid were dropped at the ATOM
    # test standard adoption, thecore ADR 0014 kind D). It is a runtime dependency, but this gem
    # never requires it: the host (or an ATOM loaded before) does.
    def self.included(base)
      if defined?(Shrine)
        Settings.file_uploads_supported = true
        Settings.file_uploads_engine = :shrine
        base.send(:include, ShrineUploader::Attachment(:file))
      end
    end
  end
end
