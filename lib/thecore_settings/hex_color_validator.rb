module ThecoreSettings
  class HexColorValidator < ActiveModel::EachValidator
    def validate_each(record, attribute, value)
      return if value.blank? || self.class.matches?(value)

      record.errors.add(attribute, options[:message] || I18n.t('admin.settings.color_invalid'))
    end

    # Three or six hex digits, with an optional leading # (SET-036).
    def self.matches?(value)
      value.is_a?(String) && /\A#?(?:\h{3}){1,2}\z/.match?(value)
    end
  end
end
