# frozen_string_literal: true

require 'test_helper'
require 'open3'

# Engine hooks (Behaviour inventory seam "Engine hooks"): what loading the gem does to a host.
class EngineHooksTest < ActiveSupport::TestCase
  ENGINE_MIGRATIONS = File.expand_path('../db/migrate', __dir__)

  def add_to_migrations
    ThecoreSettings::Engine.instance.initializers.find { |i| i.name == 'ThecoreSettings.add_to_migrations' }
  end

  test 'SET-054 a host outside the gem gets the engine migrations appended' do
    Dir.mktmpdir do |host_root|
      paths = Rails::Paths::Root.new(host_root)
      paths.add 'db/migrate'
      host = Struct.new(:root, :config).new(Pathname.new(host_root), Struct.new(:paths).new(paths))

      add_to_migrations.run(host)

      assert_equal [File.join(host_root, 'db/migrate'), ENGINE_MIGRATIONS], paths['db/migrate'].expanded
    end
  end

  test 'SET-054 the Dummy app inside the gem gets nothing appended' do
    assert_equal [File.expand_path('dummy/db/migrate', __dir__)], Rails.application.config.paths['db/migrate'].expanded
  end

  def run_action(base)
    Class.new(base) { def index = head(:ok) }.action(:index).call(Rack::MockRequest.env_for('/'))
  end

  test 'SET-057 an ActionController::Base request ends with no memoized namespace' do
    [:d, :c, :m].each { |name| Settings.ns(name).load! }

    run_action(ActionController::Base)

    assert_empty Settings.namespaces
  end

  test 'SET-057 an ActionController::API request ends with no memoized namespace' do
    Settings.ns(:m).load!

    run_action(ActionController::API)

    assert_empty Settings.namespaces
  end

  test 'SET-057 a request refused by a before_action leaves the next request fresh' do
    Settings.ns(:m).load!
    refusing = Class.new(ActionController::API) do
      before_action { Settings.ns(:x).load! && head(:unauthorized) }
      def index = head(:ok)
    end
    seen = nil
    probe = Class.new(ActionController::API) { define_method(:index) { (seen = Settings.namespaces.keys) && head(:ok) } }

    refusing.action(:index).call(Rack::MockRequest.env_for('/'))
    probe.action(:index).call(Rack::MockRequest.env_for('/'))

    assert_empty seen
  end

  # [name, type, null allowed, default]
  COLUMNS = [
    ['id', :integer, false, nil], ['enabled', :boolean, true, 'true'], ['kind', :string, false, 'string'],
    ['ns', :string, true, 'main'], ['key', :string, false, nil], ['raw', :text, true, nil],
    ['label', :string, true, nil], ['created_at', :datetime, false, nil], ['updated_at', :datetime, false, nil]
  ].freeze

  test 'SET-055 the thecore_settings table has its columns and indexes' do
    connection = ActiveRecord::Base.connection
    columns = connection.columns('thecore_settings').map { |c| [c.name, c.type, c.null, c.default] }
    indexes = connection.indexes('thecore_settings').map { |i| [i.columns, i.unique] }.sort_by { |cols, _| cols.size }

    assert_equal COLUMNS, columns
    assert_equal [[['key'], false], [%w[ns key], true]], indexes
  end

  test 'SET-060 re-running the create migration on an existing table changes nothing' do
    require File.join(ENGINE_MIGRATIONS, '20161227101955_create_thecore_settings.rb')
    ThecoreSettings::Setting.create!(ns: 'rerun', key: 'kept', raw: 'v')

    ActiveRecord::Migration.suppress_messages { CreateThecoreSettings.new.migrate(:up) }

    connection = ActiveRecord::Base.connection
    assert_equal 2, connection.indexes('thecore_settings').size
    assert_equal 'v', ThecoreSettings::Setting.find_by!(ns: 'rerun', key: 'kept').raw
  end
end

# SET-058: what happens when a host boots, run in a separate process of the Dummy app.
class EngineBootTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  DUMMY = File.expand_path('dummy', __dir__)

  # The script's value is printed as RESULT=<inspect>: under the ATOM CI line, SimpleCov runs in the
  # subprocess too and prints its own summary at exit.
  def boot(script, env = {})
    runner = "puts \"RESULT=\#{(#{script}).inspect}\""
    Open3.capture2e({ 'RAILS_ENV' => 'test' }.merge(env), 'bin/rails', 'runner', runner, chdir: DUMMY)
  end

  def result(output)
    output[/^RESULT=(.*)$/, 1]
  end

  def database_url(name)
    config = ActiveRecord::Base.connection_db_config.configuration_hash
    "postgres://#{config[:username]}:#{config[:password]}@#{config[:host]}:#{config[:port] || 5432}/#{name}"
  end

  test 'SET-058 booting defines an ns_ scope for each namespace already in the table' do
    ThecoreSettings::Setting.create!(ns: 'boot-ns', key: 'a')
    ThecoreSettings::Setting.create!(ns: 'main', key: 'b')

    output, status = boot('ThecoreSettings::Setting.methods.grep(/\\Ans_/).sort')

    assert status.success?, output
    assert_equal '[:ns_boot_ns, :ns_main]', result(output)
  ensure
    ThecoreSettings::Setting.delete_all
  end

  test 'SET-058 a missing database boots as no table' do
    output, status = boot('Settings.table_exists?',
                          'RAILS_ENV' => 'nodb', 'DATABASE_URL' => database_url('nodb'), 'SECRET_KEY_BASE_DUMMY' => '1')

    assert status.success?, output
    assert_equal 'false', result(output)
  end

  test 'SET-058 an unreachable database server fails the boot' do
    output, status = boot(':booted', 'DATABASE_URL' => 'postgres://nobody:none@127.0.0.1:1/thecore_settings_test')

    assert_not status.success?
    assert output.include?('(ActiveRecord::DatabaseConnectionError)'), output.lines.first(2).join
    assert_nil result(output), 'the runner script ran'
  end
end
