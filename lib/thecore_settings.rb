# require "thecore_settings/version"

module ThecoreSettings
  if defined?(Rails) && defined?(Rails::Html) && defined?(Rails::Html::WhiteListSanitizer)
    @@scrubber = Rails::Html::WhiteListSanitizer.new
  end
  cattr_accessor :scrubber

  class PersistenceException < Exception
  end

  autoload :Namespaced,        "thecore_settings/namespaced"
  autoload :Processing,        "thecore_settings/processing"
  autoload :Validation,        "thecore_settings/validation"
  autoload :RequireHelpers,    "thecore_settings/require_helpers"
  autoload :HexColorValidator, "thecore_settings/hex_color_validator"
end

require "thecore_settings/kinds"
require "thecore_settings/settings"

if Object.const_defined?('Rails')
  require "thecore_settings/engine"
else
  require File.dirname(__FILE__) + '/../app/models/thecore_settings/setting.rb'
end
