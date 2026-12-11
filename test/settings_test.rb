require "test_helper"

# The Settings.ns(...) DSL every Thecore app reads its runtime configuration through.
class SettingsTest < ActiveSupport::TestCase
  test "reading a missing key creates it with the given default" do
    assert_equal 30, Settings.ns(:jobs).get(:timeout, kind: "integer", default: "30").value
    assert ThecoreSettings::Setting.exists?(ns: "jobs", key: "timeout", kind: "integer")
  end

  test "integer, float, boolean and yaml values come back typed" do
    ns = Settings.ns(:typed)
    ns.set(:retries, "3", kind: "integer")
    ns.set(:ratio, "0.5", kind: "float")
    ns.set(:active, "true", kind: "boolean")
    ns.set(:hosts, ["a", "b"], kind: "yaml")
    Settings.unload!

    ns = Settings.ns(:typed)
    assert_equal 3, ns.retries
    assert_in_delta 0.5, ns.ratio
    assert_equal true, ns.active
    assert_equal ["a", "b"], ns.hosts
  end

  test "an invalid value is refused and not stored" do
    assert_raises(ThecoreSettings::PersistenceException) { Settings.ns(:bad).set(:count, "abc", kind: "integer") }
    assert_raises(ThecoreSettings::PersistenceException) { Settings.ns(:bad).set(:to, "not an email", kind: "email") }

    assert_not ThecoreSettings::Setting.exists?(ns: "bad")
  end

  test "apply_defaults! loads a YAML file without overwriting values already set" do
    Settings.ns(:main).set(:site_name, "Customised")
    Settings.unload!

    Settings.apply_defaults!(file_fixture("defaults.yml").to_s)
    Settings.unload!

    assert_equal "Customised", Settings.site_name
    assert_equal 25, Settings.page_size
    assert_equal "noreply@example.com", Settings.ns(:mail).from_address
  end
end
