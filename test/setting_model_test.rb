# frozen_string_literal: true

require 'test_helper'

# The Setting model (Behaviour inventory seam "Setting model"): ThecoreSettings::Setting rows, their
# kinds, validation and how each kind reads back.
module SettingModelHelpers
  KINDS = %w[string text integer float boolean sanitized yaml email url domain color strip_tags
             sanitize sanitize_code simple_format json].freeze

  def setting(attributes)
    ThecoreSettings::Setting.new({ ns: 'model', key: 'k' }.merge(attributes))
  end
end

# The record: kinds, uniqueness, unknown kinds, disabled rows, the scrubber, YAML isolation.
class SettingModelTest < ActiveSupport::TestCase
  include SettingModelHelpers

  test 'SET-026 the kinds are exactly the sixteen names, in order' do
    assert_equal KINDS, ThecoreSettings.kinds
    assert_equal KINDS, ThecoreSettings.types
  end

  test 'SET-026 each kind has its _kind? and _type? predicates' do
    KINDS.each do |kind|
      row = setting(kind: kind)
      assert row.public_send(:"#{kind}_kind?"), "#{kind}_kind?"
      assert row.public_send(:"#{kind}_type?"), "#{kind}_type?"
    end
    assert_not setting(kind: 'json').string_kind?
  end

  test 'SET-026 the removed kinds are not kinds' do
    %w[file image address phone phones html code simple_format_raw].each do |kind|
      assert_not_includes ThecoreSettings.kinds, kind
    end
  end

  test 'SET-027 a new row defaults to a string in main, enabled' do
    row = ThecoreSettings::Setting.new(key: 'z')

    assert_equal ['string', 'main', true], [row.kind, row.ns, row.enabled]
  end

  test 'SET-027 a nil or blank key is a validation error and nothing reaches the database' do
    [{}, { key: '' }].each do |key|
      row = ThecoreSettings::Setting.create({ ns: 'm', raw: 'x' }.merge(key))

      assert_not row.persisted?, key.inspect
      assert row.errors.added?(:key, :blank), key.inspect
      assert_equal ["Key can't be blank"], row.errors.full_messages
    end
    assert_not ThecoreSettings::Setting.exists?(ns: 'm')
  end

  test 'SET-028 a second row with the same namespace and key is invalid' do
    ThecoreSettings::Setting.create!(ns: 'm', key: 'u')

    duplicate = ThecoreSettings::Setting.create(ns: 'm', key: 'u')

    assert_not duplicate.persisted?
    assert_equal ['Key has already been taken'], duplicate.errors.full_messages
  end

  test 'SET-028 keys are case-sensitive' do
    ThecoreSettings::Setting.create!(ns: 'm', key: 'u')

    assert ThecoreSettings::Setting.create(ns: 'm', key: 'U').persisted?
  end

  test 'SET-029 an unknown or removed kind is invalid on kind' do
    %w[nope file phone html code simple_format_raw].each do |kind|
      row = setting(kind: kind, raw: '1')

      assert_not row.valid?, kind
      assert row.errors.added?(:kind, :inclusion, value: kind), kind
    end
  end

  test 'SET-029 a leftover row of a removed kind reads nil and says so, without raising' do
    leftovers = { 'phone' => '906 111 11 11', 'html' => '<b>x</b>', 'code' => '<i>x</i>', 'simple_format_raw' => 'x' }
    leftovers.each do |kind, raw|
      row = setting(kind: kind, raw: raw)

      assert_output("[thecore_settings] Unknown field kind: #{kind}\n") { assert_nil row.value }
      assert_output("[thecore_settings] Unknown field kind: #{kind}\n") { assert_nil row.to_s }
    end
  end

  test 'SET-041 a disabled row reads its kind\'s empty value' do
    row = setting(kind: 'integer', raw: '5', enabled: false)

    assert_equal 0, row.value
    assert row.blank?
    assert_equal '5', row.to_s
  end

  test 'SET-041 enabled nil counts as disabled' do
    row = setting(raw: 'on', enabled: nil)

    assert_nil row.enabled?
    assert row.disabled?
    assert_equal '', row.value
  end

  NO_RAILS = '[thecore_settings] sanitize, simple_format and strip_tags types require Rails, ' \
             'please add this gem after Rails in your Gemfile'

  test 'SET-044 with Rails loaded first the scrubber is the Rails safe list' do
    assert_instance_of Rails::HTML4::SafeListSanitizer, ThecoreSettings.scrubber
  end

  test 'SET-044 without a scrubber the cleaning and formatting kinds raise NoRailsError' do
    scrubber = ThecoreSettings.scrubber
    ThecoreSettings.scrubber = nil

    %w[sanitize sanitize_code strip_tags].each do |kind|
      error = assert_raises(ThecoreSettings::NoRailsError, kind) { setting(kind: kind, raw: '<b>x</b>').valid? }
      assert_equal NO_RAILS, error.message
    end
    error = assert_raises(ThecoreSettings::NoRailsError) { setting(kind: 'simple_format', raw: 'x').value }
    assert_equal NO_RAILS, error.message
  ensure
    ThecoreSettings.scrubber = scrubber
  end

  test 'SET-045 saving a yaml setting leaves YAML.load_file with options working' do
    ThecoreSettings::Setting.create!(ns: 'typed', key: 'hosts', kind: 'yaml', raw: "- a\n- b\n")

    loaded = YAML.load_file(file_fixture('yaml_isolation.yml').to_s, symbolize_names: true)

    assert_equal({ main: { site_name: { value: 'Thecore' } } }, loaded)
  end
end

# How each kind validates and reads back its value.
class SettingValuesByKindTest < ActiveSupport::TestCase
  include SettingModelHelpers

  # kind => [raw after validation, value, html-safe]
  BLANK = {
    'integer' => ['0', 0, false], 'float' => ['0', 0.0, false], 'boolean' => ['false', false, false],
    'yaml' => [nil, nil, false], 'json' => [nil, nil, false],
    'sanitized' => ['', '', true],
    'strip_tags' => ['', '', true], 'sanitize' => ['', '', true], 'sanitize_code' => ['', '', true],
    'simple_format' => ['', '', true],
    'string' => ['', '', false], 'text' => ['', '', false], 'email' => ['', '', false],
    'url' => ['', '', false], 'domain' => ['', '', false], 'color' => ['', '', false]
  }.freeze

  test 'SET-030 a blank value becomes each kind\'s empty value' do
    assert_equal KINDS.sort, BLANK.keys.sort
    BLANK.each do |kind, (raw, value, html_safe)|
      row = setting(kind: kind, raw: '')
      row.valid?

      raw.nil? ? assert_nil(row.raw, kind) : assert_equal(raw, row.raw, kind)
      value.nil? ? assert_nil(row.value, kind) : assert_equal(value, row.value, kind)
      assert_kind_of value.class, row.value, kind unless value.nil?
      assert_equal html_safe, row.value.html_safe?, kind if value.is_a?(String)
    end
  end

  test 'SET-031 an integer setting reads whole numbers, spaces trimmed' do
    { '12' => 12, ' 12 ' => 12, '3' => 3 }.each do |raw, value|
      row = setting(kind: 'integer', raw: raw)

      assert row.valid?, raw.inspect
      assert_equal value, row.value, raw.inspect
    end
  end

  test 'SET-031 an integer setting refuses decimals and text' do
    { '12.5' => 'Value must be an integer', 'abc' => 'Value is not a number' }.each do |raw, message|
      row = setting(kind: 'integer', raw: raw)

      assert_not row.valid?, raw
      assert_equal [message], row.errors.full_messages
    end
  end

  test 'SET-031 a float setting reads decimals and exponents' do
    assert_in_delta 0.5, setting(kind: 'float', raw: '0.5').value
    assert_in_delta 1000.0, setting(kind: 'float', raw: '1e3').value
  end

  test 'SET-032 a boolean setting reads true or false' do
    assert_equal true, setting(kind: 'boolean', raw: 'true').value
    assert_equal false, setting(kind: 'boolean', raw: 'false').value
    assert setting(kind: 'boolean', raw: 'true').valid?
    assert setting(kind: 'boolean', raw: 'false').valid?
  end

  test 'SET-032 a boolean setting refuses any other text' do
    %w[TRUE 1 yes on t x].each do |raw|
      row = setting(kind: 'boolean', raw: raw)

      assert_not row.valid?, raw
      assert_equal ['Value is not included in the list'], row.errors.full_messages
    end
  end
end

# How the structured kinds (yaml, json) validate and read back.
class SettingStructuredValuesTest < ActiveSupport::TestCase
  include SettingModelHelpers

  test 'SET-033 a yaml value reads back parsed' do
    row = setting(kind: 'yaml', raw: "a: 1\nb: [x]")

    assert row.valid?
    assert_equal({ 'a' => 1, 'b' => ['x'] }, row.value)
  end

  REFUSED_YAML = ['a: [1', ':sym', 'd: 2020-01-01', "--- !ruby/object:OpenStruct\na: 1", "a: &x 1\nb: *x"].freeze

  test 'SET-033 refused yaml is a validation error, never an exception' do
    REFUSED_YAML.each do |raw|
      row = setting(kind: 'yaml', raw: raw)

      assert_not row.valid?, raw.inspect
      assert_equal ['Value Incorrect YAML'], row.errors.full_messages
    end
  end

  test 'SET-033 a stored refused yaml value reads nil' do
    REFUSED_YAML.each do |raw|
      assert_nil setting(kind: 'yaml', raw: raw).value, raw.inspect
    end
  end

  test 'SET-034 a json value reads back parsed' do
    assert_equal({ 'a' => [1, 2] }, setting(kind: 'json', raw: '{"a":[1,2]}').value)
  end

  test 'SET-034 invalid json is refused' do
    row = setting(kind: 'json', raw: '{a:')

    assert_not row.valid?
    assert_equal ['Value Incorrect JSON'], row.errors.full_messages
  end

  test 'SET-034 NaN is accepted' do
    row = setting(kind: 'json', raw: '[NaN]')

    assert row.valid?
    assert row.value.first.nan?
  end

  test 'SET-034 json_class creates no object' do
    row = setting(kind: 'json', raw: '{"json_class":"Range","a":[1,3,false]}')

    assert row.valid?
    assert_equal({ 'json_class' => 'Range', 'a' => [1, 3, false] }, row.value)
  end
end

# How the text kinds with a format (email, colour, url, domain, markup) validate and read back.
class SettingFormattedTextTest < ActiveSupport::TestCase
  include SettingModelHelpers

  test 'SET-035 an email setting accepts an address and a blank value' do
    assert setting(kind: 'email', raw: 'a@b.it').valid?
    assert setting(kind: 'email', raw: '').valid?
  end

  test 'SET-035 an email setting refuses a malformed address' do
    row = setting(kind: 'email', raw: 'a@')

    assert_not row.valid?
    assert_equal ['Value Incorrect email'], row.errors.full_messages
  end

  test 'SET-036 a colour setting accepts three or six hex digits, with or without #, and blank' do
    ['fff', '#fff', 'ffffff', '#FFFFFF', ''].each do |raw|
      assert setting(kind: 'color', raw: raw).valid?, raw.inspect
    end
  end

  test 'SET-036 a colour setting refuses anything else' do
    ['zzz', 'ffff', "fff\nxx", '##fff'].each do |raw|
      row = setting(kind: 'color', raw: raw)

      assert_not row.valid?, raw.inspect
      assert_equal ['Value Incorrect color'], row.errors.full_messages
    end
  end

  test 'SET-037 a url is stored with its scheme, a domain as its host' do
    {
      ['url', 'example.com/a?b=1'] => 'http://example.com/a?b=1',
      ['domain', 'https://www.example.com/path'] => 'www.example.com',
      ['domain', 'example.com'] => 'example.com'
    }.each do |(kind, raw), stored|
      row = ThecoreSettings::Setting.create!(ns: 'net', key: kind + raw, kind: kind, raw: raw)

      assert_equal stored, row.reload.raw, raw
    end
  end

  test 'SET-037 an unparseable url or domain is a validation error, never an exception' do
    %w[url domain].each do |kind|
      row = setting(kind: kind, raw: 'ht tp://%%%')

      assert_not row.valid?, kind
      assert_equal ['Value is invalid'], row.errors.full_messages
    end
  end

  DIRTY_HTML = '<b>hi</b><script>alert(1)</script><a href="javascript:x" onclick="y">l</a>'

  test 'SET-039 the cleaning kinds clean the markup when it is saved' do
    {
      'sanitize' => '<b>hi</b>alert(1)<a>l</a>',
      'sanitize_code' => '<b>hi</b>alert(1)<a>l</a>',
      'strip_tags' => 'hialert(1)l',
      'sanitized' => '<b>hi</b><a>l</a>'
    }.each do |kind, clean|
      row = ThecoreSettings::Setting.create!(ns: 'html', key: kind, kind: kind, raw: DIRTY_HTML)

      assert_equal clean, row.reload.raw, kind
      assert_equal clean, row.value, kind
      assert row.value.html_safe?, kind
    end
  end
  test 'SET-040 a text setting keeps markup as plain text, never html-safe' do
    row = ThecoreSettings::Setting.create!(ns: 'html', key: 'text', kind: 'text', raw: DIRTY_HTML)

    assert_equal DIRTY_HTML, row.reload.value
    assert_not row.value.html_safe?
  end

  test 'SET-040 a simple_format setting is sanitized when read' do
    row = ThecoreSettings::Setting.create!(ns: 'html', key: 'sf', kind: 'simple_format', raw: "#{DIRTY_HTML}\n\nline2")

    assert_equal "#{DIRTY_HTML}\n\nline2", row.reload.raw
    assert_equal "<p><b>hi</b>alert(1)<a>l</a></p>\n\n<p>line2</p>", row.value
    assert row.value.html_safe?
  end
end
