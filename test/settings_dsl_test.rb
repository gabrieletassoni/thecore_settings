# frozen_string_literal: true

require 'test_helper'
require 'minitest/mock'

# The Settings DSL (Behaviour inventory seam "Settings DSL"): Settings.ns(...) and the per-namespace
# reads and writes host code uses. The table is observed directly, as hosts read it.
class SettingsDslTest < ActiveSupport::TestCase
  test 'SET-011 an unnamed namespace is main' do
    assert_equal 'main', Settings.ns(nil).name
    assert_equal 'main', Settings.ns(:main).name
    assert_equal 'main', Settings.ns('main').name

    Settings.title = 'Hello'

    assert ThecoreSettings::Setting.exists?(ns: 'main', key: 'title', raw: 'Hello')
  end

  test 'SET-011 the same key in two namespaces holds two independent values' do
    Settings.ns(:a).color_name = 'red'
    Settings.ns(:b).color_name = 'blue'
    Settings.unload!

    assert_equal 'red', Settings.ns(:a).color_name
    assert_equal 'blue', Settings.ns(:b).color_name
  end

  test 'SET-012 a setter stores one string row in its namespace' do
    Settings.ns(:smtp).host = 'mail.example.com'

    rows = ThecoreSettings::Setting.where(ns: 'smtp', key: 'host')
    assert_equal [['mail.example.com', 'string']], rows.pluck(:raw, :kind)
  end

  test 'SET-012 a setter with a kind stores and keeps it' do
    assert_equal 7, Settings.ns(:d).__send__(:'num=', '7', kind: 'integer')
    assert_equal 'integer', ThecoreSettings::Setting.find_by!(ns: 'd', key: 'num').kind

    Settings.ns(:d).num = '8'

    assert_equal ['8', 'integer'], ThecoreSettings::Setting.where(ns: 'd', key: 'num').pick(:raw, :kind)
  end

  test 'SET-012 []= writes and [] returns the row' do
    Settings.ns(:d)[:sq] = 'v'

    row = Settings.ns(:d)[:sq]
    assert_instance_of ThecoreSettings::Setting, row
    assert_equal 'v', row.raw
    assert_equal 'v', ThecoreSettings::Setting.find_by!(ns: 'd', key: 'sq').raw
  end

  test 'SET-013 reading a missing key returns an empty string and writes nothing' do
    assert_equal '', Settings.ns(:d).nokey

    assert_not ThecoreSettings::Setting.exists?(ns: 'd', key: 'nokey')
  end

  test 'SET-013 reading a missing key with a default returns it processed by its kind and writes nothing' do
    assert_equal 5, Settings.ns(:d).timeout(kind: 'integer', default: '5')
    assert_equal 30, Settings.ns(:d).get(:retry, kind: 'integer', default: '30').value

    assert_not ThecoreSettings::Setting.exists?(ns: 'd')
  end

  test 'SET-013 a stored value wins over the default' do
    Settings.ns(:d).set(:timeout, '5', kind: 'integer')

    assert_equal 5, Settings.ns(:d).timeout(kind: 'integer', default: '9')
  end

  test 'SET-014 the enabled flag of a missing key is true and writes nothing' do
    assert Settings.ns(:d).flag_enabled?
    assert Settings.ns(:d).enabled?(:flag)

    assert_not ThecoreSettings::Setting.exists?(ns: 'd', key: 'flag')
  end

  test 'SET-014 setting the enabled flag saves it and disables the value' do
    assert_equal false, (Settings.ns(:d).flag_enabled = false)

    assert_equal false, ThecoreSettings::Setting.find_by!(ns: 'd', key: 'flag').enabled
    assert_equal false, Settings.ns(:d).flag_enabled?
    assert_equal false, Settings.ns(:d).enabled?(:flag)
    assert_equal '', Settings.ns(:d).flag
  end

  test 'SET-015 the DSL memoizes a namespace until Settings.unload!' do
    Settings.ns(:cache).value_name = 'old'
    ThecoreSettings::Setting.find_by!(ns: 'cache', key: 'value_name').update!(raw: 'new')

    assert_equal 'old', Settings.ns(:cache).value_name

    Settings.unload!
    assert_equal 'new', Settings.ns(:cache).value_name
  end
end

# Writes through the DSL: invalid values, YAML values, create conflicts, deleting.
class SettingsDslWritesTest < ActiveSupport::TestCase
  test 'SET-022 an invalid value on create raises RecordInvalid, a StandardError, and stores nothing' do
    error = begin
      Settings.ns(:bad).set(:count, 'abc', kind: 'integer')
      nil
    rescue StandardError => e
      e
    end

    assert_instance_of ActiveRecord::RecordInvalid, error
    assert_equal 'Validation failed: Value is not a number', error.message
    assert_raises(ActiveRecord::RecordInvalid) { Settings.ns(:bad).set(:to, 'not an email', kind: 'email') }
    assert_not ThecoreSettings::Setting.exists?(ns: 'bad')
  end

  test 'SET-022 an invalid value on update raises RecordInvalid and keeps the stored value' do
    Settings.ns(:bad).set(:count, '5', kind: 'integer')

    error = assert_raises(ActiveRecord::RecordInvalid) { Settings.ns(:bad).set(:count, 'abc') }

    assert_equal 'Validation failed: Value is not a number', error.message
    assert_equal '5', ThecoreSettings::Setting.find_by!(ns: 'bad', key: 'count').raw
  end

  test 'SET-022 an unknown option raises UnknownAttributeError' do
    assert_raises(ActiveModel::UnknownAttributeError) { Settings.ns(:bad).set(:opt, 'v', foo: 1) }
    assert_raises(ActiveModel::UnknownAttributeError) { Settings.ns(:bad).set(:opt, 'v', type: 'string') }
  end

  test 'SET-023 a Hash or Array with kind yaml is stored as YAML and reads back equal' do
    Settings.ns(:y).set(:yh, { 'a' => 1 }, kind: 'yaml')
    Settings.ns(:y).set(:ya, %w[a b], kind: 'yaml')
    Settings.unload!

    assert_equal "---\na: 1\n", ThecoreSettings::Setting.find_by!(ns: 'y', key: 'yh').raw
    assert_equal "---\n- a\n- b\n", ThecoreSettings::Setting.find_by!(ns: 'y', key: 'ya').raw
    assert_equal({ 'a' => 1 }, Settings.ns(:y).yh)
    assert_equal %w[a b], Settings.ns(:y).ya
  end

  test 'SET-023 a Hash written to a stored yaml row without kind is stored as YAML' do
    Settings.ns(:y).set(:yh, { 'a' => 1 }, kind: 'yaml')

    Settings.ns(:y).yh = { 'b' => 2 }
    Settings.unload!

    assert_equal({ 'b' => 2 }, Settings.ns(:y).yh)
  end

  test 'SET-023 a String with kind yaml is stored as given' do
    Settings.ns(:y).set(:ys, "a: 1\n", kind: 'yaml')

    assert_equal "a: 1\n", ThecoreSettings::Setting.find_by!(ns: 'y', key: 'ys').raw
  end

  test 'SET-024 a create conflict writes to the row of the same namespace and key' do
    Settings.ns(:c).other_key = 'loaded'
    ThecoreSettings::Setting.create!(ns: 'other', key: 'dup', raw: 'OTHER')
    ThecoreSettings::Setting.create!(ns: 'c', key: 'dup', raw: 'MINE')

    row = Settings.ns(:c).set(:dup, 'NEW')

    assert_equal %w[c dup NEW], [row.ns, row.key, row.raw]
    assert_equal 'NEW', ThecoreSettings::Setting.find_by!(ns: 'c', key: 'dup').raw
    Settings.ns(:c).set(:dup, 'NEWER')
    assert_equal 'NEWER', ThecoreSettings::Setting.find_by!(ns: 'c', key: 'dup').raw
    assert_equal 'OTHER', ThecoreSettings::Setting.find_by!(ns: 'other', key: 'dup').raw
  end

  test 'SET-025 destroy! deletes one key of one namespace' do
    Settings.ns(:s).ow = 'a'
    Settings.ns(:s).keep = 'b'
    Settings.ns(:t).ow = 'c'

    Settings.ns(:s).destroy!(:ow)

    assert_equal [['s', 'keep'], ['t', 'ow']], ThecoreSettings::Setting.order(:ns, :key).pluck(:ns, :key)
  end

  test "SET-025 a namespace's destroy_all! deletes only its rows" do
    Settings.ns(:s).one = '1'
    Settings.ns(:s).two = '2'
    Settings.ns(:t).one = '3'

    Settings.ns(:s).destroy_all!

    assert_equal [['t', 'one']], ThecoreSettings::Setting.order(:ns, :key).pluck(:ns, :key)
  end

  test 'SET-025 Settings.destroy_all! deletes every row and the memo' do
    Settings.ns(:s).one = '1'
    Settings.ns(:t).two = '2'

    Settings.destroy_all!

    assert_equal 0, ThecoreSettings::Setting.count
    assert_equal '', Settings.ns(:s).one
  end

  test 'SET-025 table_exists? is true with the table, false without a database' do
    assert Settings.table_exists?

    ThecoreSettings::Setting.stub(:table_exists?, -> { raise ActiveRecord::NoDatabaseError }) do
      assert_equal false, Settings.table_exists?
    end
  end

  test 'SET-025 root_file_path is the app root' do
    assert_equal Rails.root, Settings.root_file_path
  end

  test 'SET-061 a write never goes through a row deleted outside the DSL' do
    Settings.ns(:c).set(:gone, 'OLD')
    ThecoreSettings::Setting.where(ns: 'c', key: 'gone').delete_all

    Settings.ns(:c).set(:gone, 'NEW')

    assert_equal ['NEW'], ThecoreSettings::Setting.where(ns: 'c', key: 'gone').pluck(:raw)
    assert_equal 'NEW', Settings.ns(:c).gone
  end
end
