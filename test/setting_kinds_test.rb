# frozen_string_literal: true

require 'test_helper'

# The file, image and address kinds needed Shrine and Geocoder, which this gem never loaded: no
# release/3 host used them, so they are gone with both dependencies (thecore_settings#25 follow-up).
# The phone and phones kinds parsed Russian numbers through russian_phone (no declared licence): no
# release/3 host used them either, so they went with that dependency (thecore_settings#24).
class SettingKindsTest < ActiveSupport::TestCase
  test 'file, image, address, phone and phones are not setting kinds' do
    %w[file image address phone phones].each do |kind|
      assert_not_includes ThecoreSettings.kinds, kind
    end
  end

  test 'a setting of a removed kind is invalid on kind, without raising' do
    %w[file image address phone phones].each do |kind|
      setting = ThecoreSettings::Setting.new(ns: 'removed', key: "#{kind}_setting", kind: kind)

      assert_not setting.valid?, "#{kind} should be rejected"
      assert setting.errors.added?(:kind, :inclusion, value: kind)
    end
  end

  test 'a leftover phone row reads as nil, without raising' do
    setting = ThecoreSettings::Setting.new(ns: 'removed', key: 'phone_setting', kind: 'phone', raw: '906 111 11 11')

    assert_nil setting.value
  end
end
