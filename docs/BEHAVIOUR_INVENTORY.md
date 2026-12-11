# Behaviour inventory: thecore_settings

- **ATOM**: thecore_settings, release line 3 (3.7.2)
- **Last full audit**: 2026-12-11 (3.5.0)
- **Seams**: [Settings DSL](#settings-dsl) · [Setting model](#setting-model) · [Secret settings](#secret-settings) · [Engine hooks](#engine-hooks)

The functional description of this ATOM and its test backlog (thecore ADR 0013). Entries are
drafted and confirmed seam by seam with the `behaviour-inventory` skill (thecore-skills plugin);
only `confirmed` entries drive `/tdd`, and test names start with the entry id (prefix `SET-`).
Inventory, tests and code change in the same commit.

Full audit drafted and confirmed seam by seam with the maintainer on 2026-12-11, on 3.5.0. Every value below was probed in the Dummy app on
PostgreSQL (Rails 8.1, json 3.2.0), unless an entry says read-only. SET-007 and SET-008 (RailsAdmin
display of a secret) moved to thecore_ui_rails_admin's inventory in 3.5.0; their ids are not reused
here. The Defaults and dump seam (`apply_defaults!`, `ThecoreSettings::Dumper`, `Setting#as_yaml`, the
`settings:*` rake tasks; SET-009, SET-049..SET-053) was removed in 3.6.0
([#44](https://github.com/gabrieletassoni/thecore_settings/issues/44)); its ids are not reused. How hosts use this ATOM (release/3, 2026-12-11): they read and seed rows directly
(`ThecoreSettings::Setting.where` / `find_by` / `create!` / `find_or_initialize_by`). The DSL is read
only for `Settings.app_name`, `models_in_dashboard` and `datawedge_*` keys, in thecore_ui_commons and
thecore_ui_rails_admin views. No host or ATOM called `apply_defaults!`, `save_default`,
`create_setting`, `ns_fallback`, `fallback:`, `ThecoreSettings.migrate!` or a `settings:*` rake task:
they were removed in 3.6.0.

## Settings DSL

The `Settings` class (`lib/thecore_settings/settings.rb`), the per-namespace object it returns
(`ThecoreSettings::Namespaced`, `lib/thecore_settings/namespaced.rb`). Entry points: `Settings.ns(name)`,
`Settings.<key>` / `<key>=` / `<key>_enabled?` / `<key>_enabled=` (method_missing), `Settings.get` /
`set` / `unload!` / `destroy_all!` / `table_exists?` / `root_file_path`, and on a namespace `get`,
`set`, `[]`, `[]=`, `enabled?`, `load!`, `unload!`, `destroy!`, `destroy_all!`. The default namespace
is always `"main"`. Internal: the mutexes, `inspect` / `pretty_inspect` / `nil?`, and
`write_to_database`. Removed in 3.6.0 as unused
on release/3 ([#29](https://github.com/gabrieletassoni/thecore_settings/issues/29)): `save_default`,
`create_setting`, the `fallback:` option with `ThecoreSettings::Fallback`, `ns_fallback` and
`getnc`, and `ns_default=`; their ids SET-016..SET-020 are not reused.

| id | risk | status | test |
| --- | --- | --- | --- |
| SET-011 | host contract | confirmed | `test/settings_dsl_test.rb` |
| SET-012 | data integrity | confirmed | `test/settings_dsl_test.rb` |
| SET-013 | data integrity | confirmed | `test/settings_dsl_test.rb` |
| SET-014 | other | confirmed | `test/settings_dsl_test.rb` |
| SET-015 | host contract | confirmed | `test/settings_dsl_test.rb` |
| SET-021 | other | confirmed |  |
| SET-022 | data integrity | confirmed | `test/settings_dsl_test.rb` |
| SET-023 | data integrity | confirmed | `test/settings_dsl_test.rb` |
| SET-024 | data integrity | confirmed | `test/settings_dsl_test.rb` |
| SET-025 | data integrity | confirmed | `test/settings_dsl_test.rb` |
| SET-061 | data integrity | confirmed | `test/settings_dsl_test.rb` |

**SET-011 Namespace names.** Given no namespace option, when `Settings.ns(nil)`, `Settings.ns(:main)`
or `Settings.ns("main")` is called, then the namespace name is `"main"`; `Settings.title = "Hello"`
writes the row `ns: "main", key: "title"`; the same key in `ns(:a)` and `ns(:b)` holds two
independent values (`"red"`, `"blue"`).

**SET-012 Writing through the DSL.** Given no row, when `Settings.ns(:smtp).host =
"mail.example.com"` is called, then one row `ns: "smtp", key: "host", raw: "mail.example.com", kind:
"string"` exists. `Settings.ns(:d).__send__(:"num=", "7", kind: "integer")` returns `7` and stores
`kind: "integer"`; a later `Settings.ns(:d).num = "8"` keeps `kind: "integer"`. `Settings.ns(:d)[:sq]
= "v"` stores `"v"`; `Settings.ns(:d)[:sq]` returns the `ThecoreSettings::Setting` row.

**SET-013 Reading a missing key writes nothing.** Given no row `d/nokey`, when `Settings.ns(:d).nokey`
is read, then it returns `""` and no row is created. `Settings.ns(:d).timeout(kind: "integer",
default: "5")` returns `5` and `get(:retry, kind: "integer", default: "30").value` returns `30`, still
writing nothing (`get` returns an unsaved row); once `d/timeout` is stored as `5`, `timeout(kind:
"integer", default: "9")` returns `5`. Rows are written only by setters, `set` and `[]=`. Fixed in
3.7.0 ([#30](https://github.com/gabrieletassoni/thecore_settings/issues/30)): before it, every read
of a missing key inserted it.

**SET-014 The enabled flag through the DSL.** Given no row `d/flag`, when `Settings.ns(:d).flag_enabled?`
or `enabled?(:flag)` is read, then it returns `true` and creates no row. `Settings.ns(:d).flag_enabled =
false` saves the row with `enabled: false` and returns `false`; then `flag_enabled?` and
`enabled?(:flag)` return `false` and `Settings.ns(:d).flag` returns `""`. Fixed in 3.7.0
([#30](https://github.com/gabrieletassoni/thecore_settings/issues/30)): before it, reading the flag
of a missing key inserted the row.

**SET-015 The DSL memoizes a namespace.** Given `cache/value_name = "old"` read through the DSL, when
the row is updated to `"new"` directly, then `Settings.ns(:cache).value_name` still returns `"old"`
until `Settings.unload!`, and `"new"` after it.

**SET-021 `Settings.get` / `Settings.set` with `ns:`.** Given `Settings.set(:gk, "gv", ns: "gns")`,
when `Settings.get(:gk, ns: "gns")` is called, then it returns the row with `raw: "gv"`;
`Settings.set` returns the `ThecoreSettings::Setting`.

**SET-022 Invalid values.** Given no `bad/count`, when `Settings.ns(:bad).set(:count, "abc", kind:
"integer")` runs, then it raises `ActiveRecord::RecordInvalid` ("Validation failed: Value is not a
number"), which a plain `rescue => e` catches, and stores nothing; an invalid email raises the same.
On an existing valid `integer` row (`"5"`), setting `"abc"` raises the same `ActiveRecord::RecordInvalid`
and `raw` stays `"5"`. An unknown option (`foo: 1`, or `type:` on a namespace's `set`) raises
`ActiveModel::UnknownAttributeError`. Fixed in 3.6.0 ([#31](https://github.com/gabrieletassoni/thecore_settings/issues/31)):
before it, a create raised `ThecoreSettings::PersistenceException`, an `Exception` that a plain
`rescue` missed; that class is removed.

**SET-023 YAML values through the DSL.** Given `kind: "yaml"`, when `set(:yh, {"a" => 1}, kind:
"yaml")` or `set(:ya, ["a", "b"], kind: "yaml")` runs, then `raw` is the value's YAML (`"---\na:
1\n"`, `"---\n- a\n- b\n"`) and it reads back equal (`{"a" => 1}`, `["a", "b"]`). A non-String value
written to a stored `yaml` row without `kind:` (`Settings.ns(:y).yh = {"b" => 2}`) is stored the same
way; a String is stored as given. Fixed in 3.7.0
([#32](https://github.com/gabrieletassoni/thecore_settings/issues/32)): before it, the value was
stored as its Ruby `inspect`, so a Hash was refused ("Value Incorrect YAML"), and `to_yaml` ran only
for the dead `type: "yaml"` option of a namespace's `set`.

**SET-024 A create conflict writes to its own row.** Given namespace `c` already loaded, then rows
`other/dup = "OTHER"` and `c/dup = "MINE"` created outside the DSL, when `Settings.ns(:c).set(:dup,
"NEW")` runs, then it returns the `c/dup` row, now `"NEW"`; a second `set(:dup, "NEWER")` stores
`"NEWER"`, and `other/dup` stays `"OTHER"`. Fixed in 3.7.0
([#33](https://github.com/gabrieletassoni/thecore_settings/issues/33)): before it, the row was looked
up by `key` alone, so the first `set` returned `other/dup` unchanged and the second raised "Key has
already been taken".

**SET-025 Deleting.** Given rows in namespace `s`, when `Settings.ns(:s).destroy!(:ow)` runs, then
that row is gone; `Settings.ns(:s).destroy_all!` deletes every row of `s`; `Settings.destroy_all!`
deletes every row of every namespace and unloads. `Settings.table_exists?` is `true` with the table,
`false` on `ActiveRecord::NoDatabaseError`; `Settings.root_file_path` is `Rails.root`.

**SET-061 A write never goes through a deleted row.** Given namespace `c` memoized with `gone =
"OLD"`, then its row deleted outside the DSL (another process, a rolled-back transaction,
`Thecore::Seed.delete_setting`), when `Settings.ns(:c).set(:gone, "NEW")`, then the database holds
one row `c/gone = "NEW"` and `Settings.ns(:c).gone` reads `"NEW"`: every write looks the row up in
the database, never reuses the memoized one. Fixed in 3.7.2 (host myapp-acme, private ticket 7139): before
it, the write went through the memoized row, so `update!` wrote nothing and raised nothing.

## Setting model

`ThecoreSettings::Setting` (`app/models/thecore_settings/setting.rb`, table `thecore_settings`)
with its kinds (`lib/thecore_settings/kinds.rb`), value processing
(`lib/thecore_settings/processing.rb`), validations (`lib/thecore_settings/validation.rb`,
`hex_color_validator.rb`), the `require_*` helpers (`require_helpers.rb`), the HTML scrubber
(`ThecoreSettings.scrubber`, `lib/thecore_settings.rb`) and the validation messages
(`config/locales/{en,it,pt-BR,ru}.yml`). The secret-key behaviour of the same class is its own seam.
Internal: `default_serializable_value`, `process_html_types`, `load_yaml` / `load_json`, the
`LoadError` rescues of the `require_*` helpers (their gems are all in the gemspec), and the
`mongoid:` YAML anchor in the locales.

| id | risk | status | test |
| --- | --- | --- | --- |
| SET-026 | host contract | confirmed | `test/setting_model_test.rb` |
| SET-027 | data integrity | confirmed | `test/setting_model_test.rb` |
| SET-028 | data integrity | confirmed | `test/setting_model_test.rb` |
| SET-029 | data integrity | confirmed | `test/setting_model_test.rb` |
| SET-030 | data integrity | confirmed | `test/setting_model_test.rb` |
| SET-031 | data integrity | confirmed | `test/setting_model_test.rb` |
| SET-032 | data integrity | confirmed | `test/setting_model_test.rb` |
| SET-033 | data integrity | confirmed | `test/setting_model_test.rb` |
| SET-034 | security | confirmed | `test/setting_model_test.rb` |
| SET-035 | data integrity | confirmed | `test/setting_model_test.rb` |
| SET-036 | data integrity | confirmed | `test/setting_model_test.rb` |
| SET-037 | data integrity | confirmed | `test/setting_model_test.rb` |
| SET-038 | other | confirmed |  |
| SET-039 | security | confirmed | `test/setting_model_test.rb` |
| SET-040 | security | confirmed | `test/setting_model_test.rb` |
| SET-041 | data integrity | confirmed | `test/setting_model_test.rb` |
| SET-042 | other | confirmed | |
| SET-043 | other | confirmed | |
| SET-044 | host contract | confirmed | `test/setting_model_test.rb` |
| SET-045 | host contract | confirmed | `test/setting_model_test.rb` |
| SET-046 | other | confirmed | |

**SET-026 Kinds.** Given the gem loaded, when `ThecoreSettings.kinds` is called, then it returns
exactly `string, text, integer, float, boolean, sanitized, yaml, email, url, domain, color,
strip_tags, sanitize, sanitize_code, simple_format, json` in that order; `ThecoreSettings.types` is
the same list; each kind has `<kind>_kind?` and `<kind>_type?`; `file`, `image`, `address`, `phone`,
`phones`, `html`, `code` and `simple_format_raw` are not kinds.

**SET-027 New row defaults and the key column.** Given `Setting.new(key: "z")`, then `kind` is
`"string"`, `ns` is `"main"` and `enabled` is `true`. An explicit `ns: nil` is stored as `nil`.
`Setting.create(ns: "m", raw: "x")` with no key, or with `key: ""`, is invalid on `key` ("Key can't
be blank") and nothing reaches the database. Fixed in 3.7.0 ([#35](https://github.com/gabrieletassoni/thecore_settings/issues/35)):
before it, a nil key raised `ActiveRecord::NotNullViolation` and a blank key was saved.

**SET-028 One row per namespace and key.** Given `m/u`, when another `m/u` is created, then it is
invalid with "Key has already been taken"; `m/U` is a different key and is saved.

**SET-029 Unknown and removed kinds.** Given `kind: "nope"` (or a removed kind such as `"file"`,
`"phone"` or `"html"`), when validated, then it is invalid on `kind` (`:inclusion`); a leftover row of such a kind
reads `value` and `to_s` as `nil` and prints `[thecore_settings] Unknown field kind: <kind>` to
stdout, without raising.

**SET-030 Blank values per kind.** Given `raw: ""`, when the row is validated, then `raw` becomes
`"0"` for `integer` and `float`, `"false"` for `boolean`, `nil` for `yaml` and `json`, and stays `""`
otherwise; `value` is `0`, `0.0`, `false`, `nil`, `nil` respectively, `""` as an html-safe string for
`sanitized, strip_tags, sanitize, sanitize_code, simple_format`, and
`""` for `string, text, email, url, domain, color`.

**SET-031 Numbers.** Given `kind: "integer"`, when `raw` is `"12"` or `" 12 "`, then it is valid and
reads `12` (the spaces are trimmed before saving); `"12.5"` is invalid with "Value must be an
integer" and `"abc"` with "Value is not a number". `kind: "float"` with `"0.5"` reads `0.5` and
`"1e3"` reads `1000.0`. Fixed in 3.7.0 ([#36](https://github.com/gabrieletassoni/thecore_settings/issues/36)):
before it, an integer setting accepted `"12.5"` and read `12`.

**SET-032 Booleans.** Given `kind: "boolean"`, when `raw` is `"true"`, then it reads `true`; `"false"`
reads `false`, and blank becomes `"false"` (SET-030). Any other text (`"TRUE"`, `"1"`, `"yes"`,
`"on"`, `"t"`, `"x"`) is invalid with "Value is not included in the list". Fixed in 3.7.0
([#37](https://github.com/gabrieletassoni/thecore_settings/issues/37)): before it, any text was
valid and read `false`. Checked before the release (2026-12-11): no boolean setting exists in the
11 Labs databases or in this ATOM's dependants' code.

**SET-033 YAML.** Given `kind: "yaml"`, when `raw` is `"a: 1\nb: [x]"`, then it reads `{"a" => 1, "b"
=> ["x"]}`. Every refused YAML (a syntax error `"a: [1"`, a disallowed class `":sym"` or `"d:
2020-01-01"`, an object tag `"--- !ruby/object:OpenStruct\na: 1"`, an alias `"a: &x 1\nb: *x"`) is
invalid with "Value Incorrect YAML", and a stored one reads `nil`; neither `valid?` nor `value`
raises. Fixed in 3.7.0 ([#38](https://github.com/gabrieletassoni/thecore_settings/issues/38)): before it,
all but the syntax error raised `Psych::DisallowedClass` or `Psych::AliasesNotEnabled`.

**SET-034 JSON.** Given `kind: "json"`, when `raw` is `'{"a":[1,2]}'`, then it reads `{"a" => [1,
2]}`; `"{a:"` is invalid with "Value Incorrect JSON"; `"[NaN]"` is valid and reads `[NaN]`;
`'{"json_class":"Range","a":[1,3,false]}'` reads as a plain `Hash` (no object is created).

**SET-035 Email.** Given `kind: "email"`, when `raw` is `"a@b.it"`, then it is valid; `"a@"` is
invalid with "Value Incorrect email"; blank is valid.

**SET-036 Colour.** Given `kind: "color"`, when `raw` is three or six hex digits with an optional
leading `#` (`"fff"`, `"#fff"`, `"ffffff"`, `"#FFFFFF"`) or blank, then it is valid; anything else
(`"zzz"`, `"ffff"`, `"fff\nxx"`, `"##fff"`) is invalid with "Value Incorrect color". Fixed in 3.7.0
([#39](https://github.com/gabrieletassoni/thecore_settings/issues/39)): before it, the validator
appended to `errors[attribute]`, which Rails ≥ 6.1 ignores, so every value was valid.

**SET-037 URL and domain.** Given `kind: "url"`, when `raw` is `"example.com/a?b=1"`, then it is
stored as `"http://example.com/a?b=1"`. Given `kind: "domain"`, `"https://www.example.com/path"` is
stored as `"www.example.com"` and `"example.com"` as `"example.com"`. An unparseable value (`"ht
tp://%%%"`) of either kind is invalid with "Value is invalid"; nothing raises. Fixed in 3.7.0
([#40](https://github.com/gabrieletassoni/thecore_settings/issues/40)): before it, `valid?` raised
`Addressable::URI::InvalidURIError`.

**SET-038 Year placeholders.** Given a text kind, when `raw` is `"(c) {{year}}"`, then it reads `"(c)
2026"` in 2026; `"(c) {{year|2020}}"` reads `"(c) 2020-2026"`; `"(c) {{year|2026}}"` reads `"(c) 2026"`.

**SET-039 HTML cleaned on save.** Given `raw` `<b>hi</b><script>alert(1)</script><a
href="javascript:x" onclick="y">l</a>`, when it is saved, then `raw` becomes `<b>hi</b>alert(1)<a>l</a>`
for `sanitize` and `sanitize_code` (Rails safe list), `hialert(1)l` for `strip_tags`, and
`<b>hi</b><a>l</a>` for `sanitized` (Sanitize RELAXED); each reads back html-safe.

**SET-040 Markup kinds that stay.** Given `raw` `<b>hi</b><script>alert(1)</script><a
href="javascript:x" onclick="y">l</a>`, when it is saved as `text`, then `raw` and `value` keep it
unchanged and `value` is not html-safe. Saved as `simple_format` with `"\n\nline2"` appended, `raw`
keeps it and `value` is sanitized at read: `<p><b>hi</b>alert(1)<a>l</a></p>\n\n<p>line2</p>`,
html-safe. Removed in 3.7.0 ([#41](https://github.com/gabrieletassoni/thecore_settings/issues/41)):
the `html`, `code` and `simple_format_raw` kinds, which returned that markup unchanged and
html-safe (`<script>`, `javascript:` and `onclick` included). A leftover row of those kinds behaves as
in SET-029; no release/3 host or ATOM defined or stored one (checked 2026-12-11: code, seeds and the
11 Labs databases).

**SET-041 Disabled rows.** Given `kind: "integer", raw: "5", enabled: false`, when read, then `value`
is `0`, `blank?` is `true` and `to_s` is `"5"`. `enabled: nil` counts as disabled (`enabled?` is
`nil`, `disabled?` is `true`).

**SET-042 `to_s`.** Given a row, when `to_s` is called, then it returns `raw` for `integer`, `float`,
`yaml` and `json` (`"5"`, `"a: 1"`) and `value` otherwise (`true` for a `"true"` boolean,
`"2026"` for `"{{year}}"`).

**SET-043 Accessors and scopes.** Given a row, then `val` is `value`; `name` is `label`, or `key` when
the label is blank; `type` is `kind`; `Setting.enabled` and `Setting.ns("sc")` filter by `enabled:
true` and namespace. At class load, one `ns_<namespace>` scope (`-` → `_`) is defined for each
namespace already in the table; none when the table is empty or missing.

**SET-044 The HTML scrubber must exist.** Given `ThecoreSettings.scrubber` is `nil` (the gem was
required before `rails-html-sanitizer`), when a `sanitize`, `sanitize_code` or `strip_tags` row is
saved, or a `simple_format` row is read, then it raises
`ThecoreSettings::NoRailsError` ("[thecore_settings] sanitize, simple_format and strip_tags types
require Rails, please add this gem after Rails in your Gemfile"). With Rails 8.1 loaded first, the
scrubber is a `Rails::HTML4::SafeListSanitizer`.

**SET-045 Saving YAML leaves YAML alone.** Given a `yaml` setting saved, when the process later calls
`YAML.load_file(path, symbolize_names: true)`, then it works (the gem parses through `Psych.safe_load`
only and never redefines `YAML.load_file`, which would break I18n).

**SET-046 Localized messages.** Given the engine loaded, when a validation fails, then the message
comes from `admin.settings.*` in `en`, `it`, `pt-BR` or `ru` (`yaml_invalid`: "Incorrect YAML", "YAML
non valido", "YAML incorreto", "Неверный синтаксис YAML"); the attribute `raw` is named "Value".
`admin.settings.secret_set` ("Set: leave empty to keep it") is used by thecore_ui_rails_admin.

## Secret settings

`ThecoreSettings::Setting` with a key that names a secret (`Setting::SECRET_KEY`, `secret_key?`,
`secret?`, the `keep_secret_when_blank` `before_save` and `serializable_hash`, in
`app/models/thecore_settings/setting.rb`), as host code, serialization and the DSL see it. Its
RailsAdmin display (SET-007, SET-008) is in thecore_ui_rails_admin.

| id | risk | status | test |
| --- | --- | --- | --- |
| SET-001 | security | confirmed | `test/secret_settings_test.rb` |
| SET-002 | data integrity | confirmed | `test/secret_settings_test.rb` |
| SET-003 | data integrity | confirmed | `test/secret_settings_test.rb` |
| SET-004 | data integrity | confirmed | `test/secret_settings_test.rb` |
| SET-005 | security | confirmed | `test/secret_settings_test.rb` |
| SET-006 | host contract | confirmed | `test/secret_settings_test.rb` |
| SET-010 | data integrity | confirmed | `test/secret_settings_test.rb` |
| SET-047 | data integrity | confirmed | `test/secret_settings_test.rb` |
| SET-048 | security | confirmed | `test/secret_settings_test.rb` |

**SET-001 Which keys are secret.** Given a setting key (the namespace is ignored), when
`Setting.secret_key?(key)` is called, then it is `true`, case-insensitively, when the whole key, or
its last underscore-separated part, is `password`, `passwd`, `secret` or `token`, or when the key
ends in `_key` and is neither `public_key` nor `*_public_key`: `password`, `PASSWORD`, `:password`,
`smtp_password`, `passwd`, `client_secret`, `access_token`, `api_key`, `vapid_private_key`,
`secret_key`, `access_key`, `aws_secret_access_key` → `true`; `public_key`, `vapid_public_key`,
`key`, `keys`, `key_id`, `token_expiry`, `password_confirmation`, `passwords`, `user_name`,
`smtp.password`, `nil` → `false`. Fixed in 3.5.1 ([#21](https://github.com/gabrieletassoni/thecore_settings/issues/21)):
before it, `secret_key`, `access_key` and every other `*_key` but `private_key` and `api_key` were
serialized in clear.

**SET-002 A blank save keeps a secret.** Given a stored `smtp/password = "s3cret"`, when it is saved
with `raw` `""` or `nil` (`update!`, or `Settings.ns(:smtp).password = ""`), then the stored value
stays `"s3cret"`.

**SET-003 A new value replaces a secret.** Given a stored secret `"s3cret"`, when it is saved with
`"n3w"`, then the stored value is `"n3w"`.

**SET-004 A blank save clears a non-secret.** Given `smtp/user_name = "mailer"`, when it is saved with
`""`, then the stored value is `""`.

**SET-005 A secret is never serialized.** Given `vapid/private_key = "PRIVATE-PEM"`, when it is
serialized (`to_json`, `as_json` with any `only:`, `except:` or `methods:`, a relation's `to_json` or
`as_json`), then the output never contains `PRIVATE-PEM`, its `raw` key is `nil` and `methods:` are
dropped; `vapid/public_key = "PUBLIC-PEM"` serializes its `raw` unchanged.

**SET-006 Host code reads the secret.** Given a stored `smtp/password = "s3cret"`, when host code reads
`Settings.ns(:smtp).password`, `Settings.ns(:smtp).get(:password).raw` or `.value`,
`Setting.find_by(ns: "smtp", key: "password").raw` or `pluck(:raw)`, then it gets `"s3cret"`. A
secret created with `raw: ""` stores `""`.

**SET-010 Clearing a secret.** Given a stored secret, when it must become empty, then the way is to
destroy the row (the host's seeds recreate it empty); `Settings.set(key, "")` keeps the old value
(SET-002). `update_column(:raw, "")` skips the callback and clears it.

**SET-047 A blank save of a non-string secret.** Given `y/token` with `kind: "integer", raw: "42"`,
when it is saved with `raw: ""`, then `"42"` stays; `y/api_key` with `kind: "boolean", raw: "true"`
saved with `nil` keeps `"true"`. The stored secret is restored before the kind's blank default is
filled in. Fixed in 3.7.0 ([#26](https://github.com/gabrieletassoni/thecore_settings/issues/26)):
before it, they became `"0"` and `"false"`.

**SET-048 `inspect` filters a secret.** Given a stored `smtp/password = "s3cret"`, when `inspect`,
`full_inspect` or `pretty_inspect` is called on the row (Rails console, logs, error reports), then
the output shows `raw: [FILTERED]` and never `s3cret`; a non-secret row (`smtp/host`) shows its
`raw` as usual. Fixed in 3.7.0 ([#27](https://github.com/gabrieletassoni/thecore_settings/issues/27)):
before it, `inspect` printed the secret in clear (`Setting.filter_attributes` was `[]` and the
host's `filter_parameters` don't match a column named `raw`).

## Engine hooks

What loading the gem does to a host: `ThecoreSettings::Engine` (`lib/thecore_settings/engine.rb`:
initializers `ThecoreSettings.add_to_migrations` and `ThecoreSettings.install_after_action`), the
create migration (`db/migrate/`) and the load-time branch of `lib/thecore_settings.rb`. The
`rails_admin_settings` data migration (SET-056) and `ThecoreSettings.migrate!` (SET-059) were removed
in 3.6.0 ([#46](https://github.com/gabrieletassoni/thecore_settings/issues/46)): every release/3 host
had already run the migration, and its `schema_migrations` row stays, harmless. Their ids are not
reused. Internal: `version.rb`, the empty
`lib/tasks/thecore_settings_tasks.rake`, and the `else` branch of `lib/thecore_settings.rb` that loads
the model without Rails (dead: `rails` is a dependency).

| id | risk | status | test |
| --- | --- | --- | --- |
| SET-054 | host contract | confirmed | `test/engine_hooks_test.rb` |
| SET-055 | data integrity | confirmed | `test/engine_hooks_test.rb` |
| SET-057 | host contract | confirmed | `test/engine_hooks_test.rb` |
| SET-058 | host contract | confirmed | `test/engine_hooks_test.rb` |
| SET-060 | data integrity | confirmed | `test/engine_hooks_test.rb` |

**SET-054 The engine's migrations join the host's.** Given a host whose root path does not match the
engine's root, when the app boots, then the engine's `db/migrate` is appended to the host's
`db/migrate` paths, so `rails db:migrate` creates the table. When the host root does match (the Dummy
app inside the gem), nothing is appended: the Dummy app has only `test/dummy/db/migrate`, and
`test/test_helper.rb` migrates the engine's path itself.

**SET-055 The table.** Given the migrations run, then `thecore_settings` has `enabled` (boolean,
default `true`), `kind` (string, not null, default `"string"`), `ns` (string, default `"main"`), `key`
(string, not null), `raw` (text), `label` (string) and timestamps, an index on `key` and a unique index
on `(ns, key)`. A re-run of the create migration is SET-060.

**SET-057 Each Rails request starts fresh.** Given namespaces `d`, `c` and `m` memoized, when any
`ActionController::Base` or `ActionController::API` request starts (model_driven_api's `Api::V2::*`
controllers are API ones), then `Settings.unload!` runs before any callback of the host, and again
when the action finishes: no namespace is memoized. A request a `before_action` refuses (`head
:unauthorized`) leaves the next request fresh too. Installed through the `action_controller_base`
and `action_controller_api` load hooks (`prepend_before_action` and `after_action`). Fixed in 3.7.0
([#45](https://github.com/gabrieletassoni/thecore_settings/issues/45)): before it, only
`ActionController::Base` had it, so after an API action the memo survived until the process
restarted. Fixed in 3.7.1 ([#49](https://github.com/gabrieletassoni/thecore_settings/issues/49)):
before it, a request a `before_action` refused kept every memoized namespace (`["m", "x"]`) for the
next request.

**SET-058 The model loads at boot and queries the table.** (read-only for the connection-error case)
Given the app boots, when `ThecoreSettings.install_after_action` runs, then it loads the model, which
calls `Settings.table_exists?` and, when the table exists, reads the distinct namespaces to define
the `ns_*` scopes (SET-043); `ActiveRecord::NoDatabaseError` is treated as no table, and other
connection errors are not rescued.

**SET-060 Re-running the create migration.** Given the `thecore_settings` table, its indexes and its
rows, when the create migration runs again, then nothing changes: `create_table` and both
`add_index` are `if_not_exists: true`, so the two indexes and the rows stay as they were. Fixed in
3.7.0 ([#48](https://github.com/gabrieletassoni/thecore_settings/issues/48)): before it, `add_index`
raised `ActiveRecord::StatementInvalid` (`PG::DuplicateTable`).

## Optional integrations

Every guard on a constant outside the gemspec's dependency closure, classified at the ATOM test
standard adoption (thecore_settings#25, 2026-12-05) per thecore ADR 0014. "No host loads it" was
checked against the release/3 host lockfiles (MyApp, MyStore, MyShop, MyLabel, MyFleet, MySensor
and the SPOT builders).

| guard | seam | kind | action |
| --- | --- | --- | --- |
| `app/models/thecore_settings/setting.rb:80` `Object.const_defined?('RailsAdmin')` | RailsAdmin config | A | moved in 3.5.0 to thecore_ui_rails_admin (its `ThecoreUiRailsAdminSettingsConcern` and `_setting_value.html.erb` partial, with entries SET-007 and SET-008 and their tests), thecore_ui_rails_admin#23, released as a pair: thecore_ui_rails_admin 3.10.0 requires thecore_settings >= 3.5.0 |
| `lib/thecore_settings/rails_admin_config.rb:4` `base.respond_to?(:rails_admin)` | RailsAdmin config | A | moved with the file above |
| `rails_admin_config.rb` `!defined?(Shrine)`, `Settings.file_uploads_supported` (file/image list rendering and upload field) | RailsAdmin config | D | deleted in 3.3.0 with the file and image kinds |
| Mongoid (`ThecoreSettings::Mongoid`, `orm`, `mongoid?`, `active_record?`, Mongoid branches in `migrate!`, `Namespaced`, `Settings.table_exists?`, `Validation`, `ShrineUploader`) | Setting model | D | deleted |
| Paperclip / CarrierWave (`Uploads`, `CarrierWaveUploader`, the create migration's `file` column) | File uploads | D | deleted |
| PaperTrail, Mongoid::History, Mongoid::Userstamp (`ThecoreSettings.track_history!`) | Setting model | D | deleted |
| Rich, ckeditor (`form.respond_to?(:cktext_area)`) in `_setting_value.html.erb` | RailsAdmin config | D | deleted |
| `RailsAdminToggleable` in `rails_admin_config.rb` | RailsAdmin config | D | deleted |
| RSpec `spec/` (Mongoid, never run) | all | D | deleted |
| Shrine (`Uploads`, `ShrineUploader`, `determine_mime_type.rb`, `Settings.file_uploads_supported`/`_engine`, the `file` and `image` kinds) | File uploads | D | deleted in 3.3.0 with the `shrine` dependency |
| Geocoder (`Validation#add_geo_validator`, `require_geocoder`, the create migration's `latitude`/`longitude`, the `address` kind) | Setting model | D | deleted in 3.3.0 with the `geocoder` dependency |
| russian_phone (`Validation#add_phone_validator`, `require_russian_phone`, `load_phone`/`load_phones`, the `phone` and `phones` kinds, their translations and RailsAdmin field) | Setting model | D | deleted in 3.4.0 with the `russian_phone` dependency |

**Full audit 2026-12-11**: the seams drafted above have no guard on a constant outside the
gemspec's closure. Not integrations (Rails, Ruby standard library or gemspec dependencies):
`defined?(Rails::Html::WhiteListSanitizer)` (`lib/thecore_settings.rb:4`, rails-html-sanitizer via
Rails), `Object.const_defined?('Rails')` (`lib/thecore_settings.rb:22`), `defined?(Rails)` in
`Settings.root_file_path` and `require_rails`, and the `LoadError` rescues of `require_sanitize`, `require_validates_email_format_of` and
`require_addressable` (`require_helpers.rb`), whose gems are all in the gemspec. No gem is used without
being in the gemspec.

**Settled** (2026-12-11, maintainer decision, [#42](https://github.com/gabrieletassoni/thecore_settings/issues/42)):
`safe_yaml` was a gemspec dependency nothing called (`require_safe_yaml` required `safe_yaml/load` and
then used Psych's `YAML.safe_load`). It was removed in 3.6.0 with `require_safe_yaml` and the
`defined?(Psych)` fallback: YAML goes through `Psych.safe_load` only. SET-045 guards that
`YAML.load_file` with options keeps working.

**Settled** (2026-12-05, maintainer decision, thecore_settings#25 follow-up): `shrine` and
`geocoder` were runtime dependencies this gem never required, so the `file`, `image` and `address`
kinds worked only if something else had loaded them (and Shrine's `file_data` column was never
created). No release/3 host or ATOM used those kinds, `Settings.file_uploads_*` or this gem's
Shrine/Geocoder (MySensor declares and requires geocoder itself for its own models), so both
dependencies, the three kinds and `determine_mime_type.rb` were removed in 3.3.0. A leftover row of a
removed kind is invalid on `kind` and its value reads as `nil`.

**Settled** (2026-12-06, maintainer decision, thecore_settings#24): `russian_phone` (no declared
licence, Russian-format only, a rails_admin_settings legacy) backed only the `phone` and `phones`
kinds. No release/3 host or ATOM defined a setting of those kinds (code, seeds, config and defaults
checked in all 11 hosts and every ATOM they resolve; local databases hold only `string` settings), so
the dependency and both kinds were removed in 3.4.0, with the same leftover-row behaviour as 3.3.0.
`mini_magick`, declared but never used here, went in the same release: hosts that use it declare it.
