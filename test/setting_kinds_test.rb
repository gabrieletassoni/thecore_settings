# frozen_string_literal: true

require 'test_helper'

# The file, image and address kinds needed Shrine and Geocoder, which this gem never loaded: no
# release/3 host used them, so they are gone with both dependencies (thecore_settings#25 follow-up).
class SettingKindsTest < ActiveSupport::TestCase
  test 'file, image and address are not setting kinds' do
    %w[file image address].each do |kind|
      assert_not_includes ThecoreSettings.kinds, kind
    end
  end

  test 'a setting of a removed kind is invalid on kind, without raising' do
    %w[file image address].each do |kind|
      setting = ThecoreSettings::Setting.new(ns: 'removed', key: "#{kind}_setting", kind: kind)

      assert_not setting.valid?, "#{kind} should be rejected"
      assert setting.errors.added?(:kind, :inclusion, value: kind)
    end
  end
end
