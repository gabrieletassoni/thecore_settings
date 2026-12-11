module ThecoreSettings
  class Setting < ActiveRecord::Base
  end
end

module ThecoreSettings
  class Setting
    self.table_name = "thecore_settings"

    scope :enabled, -> { where(enabled: true) }
    scope :ns, ->(ns) { where(ns: ns) }

    include ThecoreSettings::RequireHelpers
    include ThecoreSettings::Processing
    include ThecoreSettings::Validation

    # A key that names a secret (smtp.password, sql.password, the SMB shares' password,
    # vapid.private_key, s3.secret_key, ...): the whole key or its last underscore-separated part
    # is password, passwd, secret or token, or the key ends in _key and is not (*_)public_key
    # (SET-001, thecore_settings#21).
    SECRET_KEY = /(\A|_)(password|passwd|secret|token)\z|(?<!\Apublic|_public)_key\z/i

    def self.secret_key?(key)
      SECRET_KEY.match?(key.to_s)
    end

    # A Secret setting is write-only (host ADR 0046 point 10): the code reads raw, nothing
    # serializes it, and a blank save (the masked RailsAdmin field left empty) keeps the stored
    # value. To clear one, destroy the row (the seeds recreate it empty).
    def secret?
      self.class.secret_key?(key)
    end

    # Before the kind's blank default is filled in, so a blank save keeps a secret of any kind
    # (SET-047); again before saving, for save(validate: false).
    before_validation :keep_secret_when_blank, if: :secret?, prepend: true
    before_save :keep_secret_when_blank, if: :secret?

    # No `methods:` for a secret, whose value could come back through any of them (value,
    # attributes, raw_was...), and raw always nil.
    def serializable_hash(options = nil)
      return super unless secret?

      options = (options || {}).to_h.symbolize_keys.except(:methods)
      super(options).tap { |hash| hash["raw"] = nil if hash.key?("raw") }
    end

    # inspect, full_inspect and pp show a secret's raw as [FILTERED] (SET-048).
    def attribute_for_inspect(attr_name)
      return ActiveSupport::ParameterFilter::FILTERED if secret? && attr_name.to_s == "raw"

      super
    end

    def disabled?
      !enabled
    end

    def enabled?
      enabled
    end

    def name
      label.blank? ? key : label
    end

    def type
      kind
    end

    private def keep_secret_when_blank
      self.raw = raw_in_database if raw.blank? && raw_in_database.present?
    end

    # t = {_all: 'Все'}
    if ::Settings.table_exists?
      ::ThecoreSettings::Setting.pluck(:ns).uniq.each do |c|
         s = "ns_#{c.gsub('-', '_')}".to_sym
         scope s, -> { where(ns: c) }
         # t[s] = c
       end
     end
     # I18n.backend.store_translations(:ru, {admin: {scopes: {'thecore_settings/setting': t}}})
  end
end
