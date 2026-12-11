module ThecoreSettings
  module Validation
    class << self
      def included(base)
        base.before_validation do
          self.raw = default_serializable_value if raw.blank?
        end
        base.before_validation :preprocess_value, if: :preprocessed_kind?
        base.validates_presence_of :key
        base.validates_uniqueness_of :key, scope: :ns
        base.validates_inclusion_of :kind, in: ThecoreSettings.kinds
        base.before_validation(if: :integer_kind?) { self.raw = raw.strip if raw.is_a?(String) }
        base.validates_numericality_of :raw, only_integer: true, if: :integer_kind?
        base.validates_numericality_of :raw, if: :float_kind?
        base.validates_inclusion_of :raw, in: %w[true false], if: :boolean_kind?

        add_validators(base)
      end

      def add_validators(base)
        add_color_validator(base)
        add_email_validator(base)
        add_url_validator(base)
        add_yaml_validator(base)
        add_json_validator(base)
      end

      def add_color_validator(base)
        base.validates_with(ThecoreSettings::HexColorValidator, attributes: :raw, if: :color_kind?)
      end

      def add_email_validator(base)
        base.validate if: :email_kind? do
          require_validates_email_format_of do
            errors.add(:raw, I18n.t('admin.settings.email_invalid')) unless raw.blank? || ValidatesEmailFormatOf.validate_email_format(raw).nil?
          end
        end
      end

      # url is stored with its scheme, domain as its host; an unparseable value is invalid (SET-037).
      def add_url_validator(base)
        base.before_validation if: -> { url_kind? || domain_kind? } do
          @unparseable_uri = false
          next if raw.blank?

          require_addressable do
            uri = Addressable::URI.heuristic_parse(raw)
            self.raw = url_kind? ? uri.to_s : uri.host
          rescue Addressable::URI::InvalidURIError
            @unparseable_uri = true
          end
        end

        base.validate if: -> { (url_kind? || domain_kind?) && @unparseable_uri } do
          errors.add(:raw, :invalid)
        end
      end

      def add_yaml_validator(base)
        base.validate if: :yaml_kind? do
          unless raw.blank?
            begin
              Psych.safe_load(raw)
            rescue Psych::Exception
              errors.add(:raw, I18n.t('admin.settings.yaml_invalid'))
            end
          end
        end
      end

      def add_json_validator(base)
        base.validate if: :json_kind? do
          unless raw.blank?
            begin
              JSON.load(raw)
            rescue JSON::ParserError => e
              errors.add(:raw, I18n.t('admin.settings.json_invalid'))
            end
          end
        end
      end
    end
  end
end
