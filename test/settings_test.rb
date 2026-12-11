require "test_helper"

# The Settings.ns(...) DSL every Thecore app reads its runtime configuration through.
class SettingsTest < ActiveSupport::TestCase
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
end
