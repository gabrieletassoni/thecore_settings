require "test_helper"
require "pp"

# Secret settings (host ADR 0046 point 10, private ticket 6084): a setting whose key names a secret is
# write-only. Its value is still read by the code that needs it (SMTP, SQL Server, SMB, Web Push),
# but no serialization returns it, and saving it blank keeps the stored value.
class SecretSettingsTest < ActiveSupport::TestCase
  test "SET-001 keys that name a secret are secret, the others are not" do
    %w[password PASSWORD admin_password smtp_password passwd private_key vapid_private_key client_secret secret
       access_token api_key].each do |key|
      assert ThecoreSettings::Setting.secret_key?(key), "#{key} should be secret"
    end
    assert ThecoreSettings::Setting.secret_key?(:password), ":password should be secret"
    ["user_name", "username", "public_key", "address", "token_expiry", "password_confirmation", "passwords",
     "smtp.password", "contact_email", "max_messages_per_subscriber", nil].each do |key|
      refute ThecoreSettings::Setting.secret_key?(key), "#{key.inspect} should not be secret"
    end
  end

  test "SET-001 *_key except public_key is secret" do
    %w[secret_key access_key aws_secret_access_key encryption_key SECRET_KEY Access_Key].each do |key|
      assert ThecoreSettings::Setting.secret_key?(key), "#{key} should be secret"
    end
    %w[public_key PUBLIC_KEY vapid_public_key key keys key_id key_path].each do |key|
      refute ThecoreSettings::Setting.secret_key?(key), "#{key} should not be secret"
    end
  end

  test "SET-002 a blank save keeps a secret" do
    setting = ThecoreSettings::Setting.create!(ns: "smtp", key: "password", raw: "s3cret")

    setting.update!(raw: "")
    assert_equal "s3cret", setting.reload.raw

    setting.update!(raw: nil)
    assert_equal "s3cret", setting.reload.raw
  end

  test "SET-002 a blank save through the DSL keeps a secret" do
    Settings.ns(:smtp).password = "s3cret"

    Settings.ns(:smtp).password = ""

    Settings.unload!
    assert_equal "s3cret", Settings.ns(:smtp).password
  end

  test "SET-003 a new value replaces a secret" do
    setting = ThecoreSettings::Setting.create!(ns: "smtp", key: "password", raw: "s3cret")

    setting.update!(raw: "n3w")

    assert_equal "n3w", setting.reload.raw
  end

  test "SET-004 a blank save clears a non-secret" do
    setting = ThecoreSettings::Setting.create!(ns: "smtp", key: "user_name", raw: "mailer")

    setting.update!(raw: "")
    assert_equal "", setting.reload.raw
  end

  test "SET-005 a secret is never serialized" do
    secret = ThecoreSettings::Setting.create!(ns: "vapid", key: "private_key", raw: "PRIVATE-PEM")
    plain = ThecoreSettings::Setting.create!(ns: "vapid", key: "public_key", raw: "PUBLIC-PEM")
    relation = ThecoreSettings::Setting.where(ns: "vapid")

    [secret.to_json, secret.as_json(only: [:raw]).to_json, secret.as_json(except: [:id]).to_json,
     secret.as_json(methods: [:value, :attributes, :raw_was]).to_json, relation.to_json, relation.as_json.to_json].each do |json|
      assert_not_includes json, "PRIVATE-PEM"
    end
    assert_nil secret.as_json["raw"]
    assert_equal ["raw"], secret.as_json(only: [:raw]).keys
    assert_not_includes secret.as_json(methods: [:value, :raw_was]).keys, "value"
    assert_equal "PUBLIC-PEM", plain.as_json["raw"]
    assert_equal "PUBLIC-PEM", plain.as_json(methods: [:value])["value"]
  end

  test "SET-006 host code reads the secret" do
    Settings.ns(:smtp).password = "s3cret"
    Settings.unload!

    assert_equal "s3cret", Settings.ns(:smtp).password
    assert_equal "s3cret", Settings.ns(:smtp).get(:password).raw
    assert_equal "s3cret", Settings.ns(:smtp).get(:password).value
    assert_equal "s3cret", ThecoreSettings::Setting.find_by(ns: "smtp", key: "password").raw
    assert_equal ["s3cret"], ThecoreSettings::Setting.where(ns: "smtp", key: "password").pluck(:raw)
  end

  test "SET-006 a secret created blank stores blank" do
    setting = ThecoreSettings::Setting.create!(ns: "x", key: "api_key", raw: "")

    assert_equal "", setting.reload.raw
  end

  test "SET-010 clearing a secret means destroying its row" do
    Settings.set(:password, "s3cret", ns: "smtp")

    Settings.set(:password, "", ns: "smtp")
    assert_equal "s3cret", ThecoreSettings::Setting.find_by!(ns: "smtp", key: "password").raw

    ThecoreSettings::Setting.find_by!(ns: "smtp", key: "password").destroy!
    assert_not ThecoreSettings::Setting.exists?(ns: "smtp", key: "password")
  end

  test "SET-010 update_column skips the callback and clears a secret" do
    setting = ThecoreSettings::Setting.create!(ns: "smtp", key: "password", raw: "s3cret")

    setting.update_column(:raw, "") # rubocop:disable Rails/SkipsModelValidations -- SET-010: the bypass is the behaviour under test

    assert_equal "", setting.reload.raw
  end

  test "SET-047 a blank save keeps a non-string secret" do
    token = ThecoreSettings::Setting.create!(ns: "y", key: "token", kind: "integer", raw: "42")
    api_key = ThecoreSettings::Setting.create!(ns: "y", key: "api_key", kind: "boolean", raw: "true")

    token.update!(raw: "")
    api_key.update!(raw: nil)

    assert_equal "42", token.reload.raw
    assert_equal "true", api_key.reload.raw
  end

  test "SET-048 inspect of a secret row filters its value" do
    secret = ThecoreSettings::Setting.create!(ns: "smtp", key: "password", raw: "s3cret")

    [secret.inspect, secret.full_inspect, secret.pretty_inspect].each do |output|
      assert_not_includes output, "s3cret"
      assert_includes output, "raw: [FILTERED]"
    end
  end

  test "SET-048 inspect of a non-secret row shows its value" do
    plain = ThecoreSettings::Setting.create!(ns: "smtp", key: "host", raw: "mail.example.com")

    assert_includes plain.inspect, 'raw: "mail.example.com"'
  end
end
