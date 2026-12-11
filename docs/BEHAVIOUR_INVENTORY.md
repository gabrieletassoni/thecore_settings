# Behaviour inventory: thecore_settings

- **ATOM**: thecore_settings, release line 3 (3.5.0)
- **Last full audit**: 2026-12-11 (3.5.0)
- **Seams**: [Settings DSL](#settings-dsl) · [Setting model](#setting-model) · [Secret settings](#secret-settings) · [Defaults and dump](#defaults-and-dump) · [Engine hooks](#engine-hooks)

The functional description of this ATOM and its test backlog (thecore ADR 0013). Entries are
drafted and confirmed seam by seam with the `behaviour-inventory` skill (thecore-skills plugin);
only `confirmed` entries drive `/tdd`, and test names start with the entry id (prefix `SET-`).
Inventory, tests and code change in the same commit.

Full audit drafted and confirmed seam by seam with the maintainer on 2026-12-11, on 3.5.0. Every value below was probed in the Dummy app on
PostgreSQL (Rails 8.1, json 3.2.0), unless an entry says read-only. SET-007 and SET-008 (RailsAdmin
display of a secret) moved to thecore_ui_rails_admin's inventory in 3.5.0; their ids are not reused
here. How hosts use this ATOM (release/3, 2026-12-11): they read and seed rows directly
(`ThecoreSettings::Setting.where` / `find_by` / `create!` / `find_or_initialize_by`). The DSL is read
only for `Settings.app_name`, `models_in_dashboard` and `datawedge_*` keys, in thecore_ui_commons and
thecore_ui_rails_admin views. No host or ATOM calls `apply_defaults!`, `save_default`,
`create_setting`, `ns_fallback`, `fallback:`, `ThecoreSettings.migrate!` or a `settings:*` rake task.

## Settings DSL

The `Settings` class (`lib/thecore_settings/settings.rb`), the per-namespace object it returns
(`ThecoreSettings::Namespaced`, `lib/thecore_settings/namespaced.rb`) wrapped in
`ThecoreSettings::Fallback` (`lib/thecore_settings/fallback.rb`), and
`ThecoreSettings::PersistenceException` (`lib/thecore_settings.rb`). Entry points: `Settings.ns(name,
fallback:)`, `Settings.<key>` / `<key>=` / `<key>_enabled?` / `<key>_enabled=` (method_missing),
`Settings.get` / `set` / `save_default` / `create_setting` / `unload!` / `destroy_all!` /
`table_exists?` / `root_file_path`, `ns_default` / `ns_fallback`, and on a namespace `get`, `getnc`,
`set`, `[]`, `[]=`, `enabled?`, `load!`, `unload!`, `destroy!`, `destroy_all!`. Internal: the mutexes,
`inspect` / `pretty_inspect` / `nil?`, `get_default_ns`, and `write_to_database`'s
`update_attributes!` branch (dead on Rails ≥ 6.1).

| id | risk | status | test |
| --- | --- | --- | --- |
| SET-011 | host contract | confirmed | `test/settings_dsl_test.rb` |
| SET-012 | data integrity | confirmed | `test/settings_dsl_test.rb` |
| SET-013 | data integrity | disputed: [#30](https://github.com/gabrieletassoni/thecore_settings/issues/30) | existing, not id-named: `test/settings_test.rb` |
| SET-014 | other | disputed: [#30](https://github.com/gabrieletassoni/thecore_settings/issues/30) | |
| SET-015 | host contract | confirmed | `test/settings_dsl_test.rb` |
| SET-016 | host contract | disputed: [#29](https://github.com/gabrieletassoni/thecore_settings/issues/29) | |
| SET-017 | other | disputed: [#29](https://github.com/gabrieletassoni/thecore_settings/issues/29) | |
| SET-018 | other | disputed: [#29](https://github.com/gabrieletassoni/thecore_settings/issues/29) | |
| SET-019 | data integrity | disputed: [#29](https://github.com/gabrieletassoni/thecore_settings/issues/29) | |
| SET-020 | other | disputed: [#29](https://github.com/gabrieletassoni/thecore_settings/issues/29) | |
| SET-021 | other | confirmed |  |
| SET-022 | data integrity | disputed: [#31](https://github.com/gabrieletassoni/thecore_settings/issues/31) | existing, not id-named: `test/settings_test.rb` |
| SET-023 | data integrity | disputed: [#32](https://github.com/gabrieletassoni/thecore_settings/issues/32) | existing, not id-named: `test/settings_test.rb` |
| SET-024 | data integrity | disputed: [#33](https://github.com/gabrieletassoni/thecore_settings/issues/33) | |
| SET-025 | data integrity | confirmed | `test/settings_dsl_test.rb` |

**SET-011 Namespace names.** Given no namespace option, when `Settings.ns(nil)`, `Settings.ns(:main)`
or `Settings.ns("main")` is called, then the namespace name is `"main"`; `Settings.title = "Hello"`
writes the row `ns: "main", key: "title"`; the same key in `ns(:a)` and `ns(:b)` holds two
independent values (`"red"`, `"blue"`).

**SET-012 Writing through the DSL.** Given no row, when `Settings.ns(:smtp).host =
"mail.example.com"` is called, then one row `ns: "smtp", key: "host", raw: "mail.example.com", kind:
"string"` exists. `Settings.ns(:d).__send__(:"num=", "7", kind: "integer")` returns `7` and stores
`kind: "integer"`; a later `Settings.ns(:d).num = "8"` keeps `kind: "integer"`. `Settings.ns(:d)[:sq]
= "v"` stores `"v"`; `Settings.ns(:d)[:sq]` returns the `ThecoreSettings::Setting` row.

**SET-013 Reading a missing key creates it.** *Today*: given no row `d/nokey`, when `Settings.ns(:d).nokey` is
read, then it returns `""` and a row `kind: "string", raw: "", enabled: true` now exists.
`Settings.ns(:d).timeout(kind: "integer", default: "5")` returns `5` and creates an `integer` row;
once it exists, `timeout(kind: "integer", default: "9")` still returns `5`. *Intended* (maintainer, 2026-12-11): a read of a missing key writes nothing and returns `""`, or the `default:` processed by the `kind:` (`5`) ([#30](https://github.com/gabrieletassoni/thecore_settings/issues/30)).

**SET-014 The enabled flag through the DSL.** *Today*: given no row `d/flag`, when `Settings.ns(:d).flag_enabled?`
is read, then it returns `true` and creates the row; `Settings.ns(:d).flag_enabled = false` saves
`enabled: false` and returns `false`; then `flag_enabled?` and `enabled?(:flag)` return `false` and
`Settings.ns(:d).flag` returns `""`. *Intended* (maintainer, 2026-12-11): a missing key reads `true` without inserting a row; the rest as today ([#30](https://github.com/gabrieletassoni/thecore_settings/issues/30)).

**SET-015 The DSL memoizes a namespace.** Given `cache/value_name = "old"` read through the DSL, when
the row is updated to `"new"` directly, then `Settings.ns(:cache).value_name` still returns `"old"`
until `Settings.unload!`, and `"new"` after it.

**SET-016 `Settings.unload!` resets the configuration.** *Today*: given `Settings.ns_default = "zz"` and
`Settings.ns_fallback = "main"`, when `Settings.unload!` runs, then every memoized namespace is
dropped, `ns_default` is `"main"` and `ns_fallback` is `nil`. Before it, `Settings.ns(nil).name` is
`"zz"`. *Intended* (maintainer, 2026-12-11): `ns_default=` and `ns_fallback` are dropped (the default namespace is always `"main"`), so `unload!` only drops the memoized namespaces ([#29](https://github.com/gabrieletassoni/thecore_settings/issues/29)).

**SET-017 Fallback namespace.** *Today*: given `main/fb = "from-main"` and no `a/fb`, when
`Settings.ns(:a, fallback: :main).fb` is read, then it returns `"from-main"` and creates no `a/fb`
row; a key in neither namespace is created in `a`, not in `main`. `Settings.ns_fallback = "main"`
gives every namespace the same fallback. *Intended* (maintainer, 2026-12-11): drop: the DSL keeps only its read side, and this goes as unused on release/3; the entry is deleted with the code ([#29](https://github.com/gabrieletassoni/thecore_settings/issues/29)).

**SET-018 Fallback to itself deadlocks.** *Today*: given no `a/selfk`, when `Settings.ns(:a, fallback:
:a).selfk` is read, then it raises `ThreadError` ("deadlock; recursive locking"), because the
Symbol `:a` does not equal the name `"a"`. *Intended* (maintainer, 2026-12-11): drop: the DSL keeps only its read side, and this goes as unused on release/3; the entry is deleted with the code ([#29](https://github.com/gabrieletassoni/thecore_settings/issues/29)).

**SET-019 `save_default`.** *Today*: given `s/sd` absent, when `Settings.save_default(:sd, "def", ns: "s")`
runs, then `raw` is `"def"`. With `raw: "def"` stored, a later `save_default(:sd, "other")` keeps
`"def"`; with `raw: ""` it writes `"other"`. A stored boolean `"false"` is overwritten by `"true"`
(its value `false` counts as blank), and a disabled row's `raw` is replaced and `enabled: true` is
saved. `label:` is updated on an existing row (`raw` kept). A `kind: "integer"` default on an
existing `"abc"` raises `ActiveRecord::RecordInvalid` ("Validation failed: Value is not a number"). *Intended* (maintainer, 2026-12-11): drop: the DSL keeps only its read side, and this goes as unused on release/3; the entry is deleted with the code ([#29](https://github.com/gabrieletassoni/thecore_settings/issues/29)).

**SET-020 `create_setting` ignores its value.** *Today*: given no `s/cs`, when `Settings.create_setting(:cs,
"VAL", ns: "s")` runs, then the row is created with `raw: ""`. *Intended* (maintainer, 2026-12-11): drop: the DSL keeps only its read side, and this goes as unused on release/3; the entry is deleted with the code ([#29](https://github.com/gabrieletassoni/thecore_settings/issues/29)).

**SET-021 `Settings.get` / `Settings.set` with `ns:`.** Given `Settings.set(:gk, "gv", ns: "gns")`,
when `Settings.get(:gk, ns: "gns")` is called, then it returns the row with `raw: "gv"`;
`Settings.set` returns the `ThecoreSettings::Setting`.

**SET-022 Invalid values.** *Today*: given no `bad/count`, when `Settings.ns(:bad).set(:count, "abc", kind:
"integer")` runs, then it raises `ThecoreSettings::PersistenceException` ("Value is not a number")
and stores nothing; an invalid email raises the same exception. On an existing valid `integer` row,
setting `"abc"` raises `ActiveRecord::RecordInvalid` ("Validation failed: Value is not a number").
An unknown option (`foo: 1`, or `type:` on a namespace's `set`) raises
`ActiveModel::UnknownAttributeError`. `PersistenceException` is not a `StandardError`. *Intended* (maintainer, 2026-12-11): create and update both raise `ActiveRecord::RecordInvalid`; `ThecoreSettings::PersistenceException` is removed ([#31](https://github.com/gabrieletassoni/thecore_settings/issues/31)).

**SET-023 YAML values through the DSL.** *Today*: given `kind: "yaml"`, when `set(:ya, ["a", "b"], kind:
"yaml")` runs, then `raw` is `["a", "b"]` (Ruby `inspect`) and the value reads back `["a", "b"]`;
`set(:yh, {"a" => 1}, kind: "yaml")` and `Settings.set(:ty2, {"a" => 1}, ns: "s", type: "yaml")`
raise `PersistenceException` ("Value Incorrect YAML"). *Intended* (maintainer, 2026-12-11): a non-String value with `kind: "yaml"` is stored as its `to_yaml` and reads back equal (`{"a" => 1}`); the `type:` branch goes ([#32](https://github.com/gabrieletassoni/thecore_settings/issues/32)).

**SET-024 A create conflict picks another namespace.** *Today*: given namespace `c` already loaded, then rows
`other/dup = "OTHER"` and `c/dup = "MINE"` created outside the DSL, when `Settings.ns(:c).set(:dup,
"NEW")` runs, then it returns the `other/dup` row unchanged, `c/dup` stays `"MINE"`, and a second
`set(:dup, "NEWER")` raises `ActiveRecord::RecordInvalid` ("Key has already been taken"). *Intended* (maintainer, 2026-12-11): the row is looked up by `ns` and `key` and the value written to it: `c/dup` becomes `"NEW"`, then `"NEWER"`, and `other/dup` is untouched ([#33](https://github.com/gabrieletassoni/thecore_settings/issues/33)).

**SET-025 Deleting.** Given rows in namespace `s`, when `Settings.ns(:s).destroy!(:ow)` runs, then
that row is gone; `Settings.ns(:s).destroy_all!` deletes every row of `s`; `Settings.destroy_all!`
deletes every row of every namespace and unloads. `Settings.table_exists?` is `true` with the table,
`false` on `ActiveRecord::NoDatabaseError`; `Settings.root_file_path` is `Rails.root`.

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
| SET-027 | data integrity | disputed: [#35](https://github.com/gabrieletassoni/thecore_settings/issues/35) | |
| SET-028 | data integrity | confirmed | `test/setting_model_test.rb` |
| SET-029 | data integrity | confirmed | `test/setting_model_test.rb` |
| SET-030 | data integrity | confirmed | `test/setting_model_test.rb` |
| SET-031 | data integrity | disputed: [#36](https://github.com/gabrieletassoni/thecore_settings/issues/36) | existing, not id-named: `test/settings_test.rb` |
| SET-032 | data integrity | disputed: [#37](https://github.com/gabrieletassoni/thecore_settings/issues/37) | existing, not id-named: `test/settings_test.rb` |
| SET-033 | data integrity | disputed: [#38](https://github.com/gabrieletassoni/thecore_settings/issues/38) | existing, not id-named: `test/settings_test.rb` |
| SET-034 | security | confirmed | `test/setting_model_test.rb` |
| SET-035 | data integrity | confirmed | `test/setting_model_test.rb` |
| SET-036 | data integrity | disputed: [#39](https://github.com/gabrieletassoni/thecore_settings/issues/39) | |
| SET-037 | data integrity | disputed: [#40](https://github.com/gabrieletassoni/thecore_settings/issues/40) | |
| SET-038 | other | confirmed |  |
| SET-039 | security | confirmed | `test/setting_model_test.rb` |
| SET-040 | security | disputed: [#41](https://github.com/gabrieletassoni/thecore_settings/issues/41) | |
| SET-041 | data integrity | confirmed | `test/setting_model_test.rb` |
| SET-042 | other | confirmed | |
| SET-043 | other | confirmed | |
| SET-044 | host contract | confirmed | `test/setting_model_test.rb` |
| SET-045 | host contract | confirmed | `test/setting_model_test.rb` |
| SET-046 | other | confirmed | |

**SET-026 Kinds.** Given the gem loaded, when `ThecoreSettings.kinds` is called, then it returns
exactly `string, text, integer, float, boolean, html, code, sanitized, yaml, email, url, domain, color,
strip_tags, sanitize, sanitize_code, simple_format, simple_format_raw, json` in that order;
`ThecoreSettings.types` is the same list; each kind has `<kind>_kind?` and `<kind>_type?`; `file`,
`image`, `address`, `phone` and `phones` are not kinds.

**SET-027 New row defaults and the key column.** *Today*: given `Setting.new(key: "z")`, then `kind` is
`"string"`, `ns` is `"main"` and `enabled` is `true`. An explicit `ns: nil` is stored as `nil`.
`Setting.create(ns: "m", raw: "x")` with no key raises `ActiveRecord::NotNullViolation`; `key: ""`
is saved. *Intended* (maintainer, 2026-12-11): a nil or blank key is a validation error on `key`; nothing reaches the database ([#35](https://github.com/gabrieletassoni/thecore_settings/issues/35)).

**SET-028 One row per namespace and key.** Given `m/u`, when another `m/u` is created, then it is
invalid with "Key has already been taken"; `m/U` is a different key and is saved.

**SET-029 Unknown and removed kinds.** Given `kind: "nope"` (or a removed kind such as `"file"` or
`"phone"`), when validated, then it is invalid on `kind` (`:inclusion`); a leftover row of such a kind
reads `value` and `to_s` as `nil` and prints `[thecore_settings] Unknown field kind: <kind>` to
stdout, without raising.

**SET-030 Blank values per kind.** Given `raw: ""`, when the row is validated, then `raw` becomes
`"0"` for `integer` and `float`, `"false"` for `boolean`, `nil` for `yaml` and `json`, and stays `""`
otherwise; `value` is `0`, `0.0`, `false`, `nil`, `nil` respectively, `""` as an html-safe string for
`html, code, sanitized, strip_tags, sanitize, sanitize_code, simple_format, simple_format_raw`, and
`""` for `string, text, email, url, domain, color`.

**SET-031 Numbers.** *Today*: given `kind: "integer"`, when `raw` is `"12.5"` or `" 12 "`, then it is valid and
reads `12`; `"abc"` is invalid with "Value is not a number". `kind: "float"` with `"1e3"` reads
`1000.0`. Stored values come back typed (`"3"` → `3`, `"0.5"` → `0.5`). *Intended* (maintainer, 2026-12-11): integers only: `"12.5"` is invalid ("Value must be an integer"); `"12"` and `" 12 "` read `12` ([#36](https://github.com/gabrieletassoni/thecore_settings/issues/36)).

**SET-032 Booleans.** *Today*: given `kind: "boolean"`, when `raw` is `"true"`, then it reads `true`; any other
text (`"TRUE"`, `"1"`, `"yes"`, `"on"`, `"t"`, `"x"`, `"false"`) is valid and reads `false`. *Intended* (maintainer, 2026-12-11): `raw` must be `"true"` or `"false"` (blank becomes `"false"`); any other text is a validation error on `raw` ([#37](https://github.com/gabrieletassoni/thecore_settings/issues/37)).

**SET-033 YAML.** *Today*: given `kind: "yaml"`, when `raw` is `"a: 1\nb: [x]"`, then it reads `{"a" => 1, "b"
=> ["x"]}`; `"a: [1"` is invalid with "Value Incorrect YAML". `":sym"`, `"d: 2020-01-01"` and `"---
!ruby/object:OpenStruct\na: 1"` raise `Psych::DisallowedClass` from `valid?` (and from `value`);
`"a: &x 1\nb: *x"` raises `Psych::AliasesNotEnabled`. *Intended* (maintainer, 2026-12-11): every refused YAML (syntax, disallowed class, alias, object tag) is the validation error "Value Incorrect YAML"; neither `valid?` nor `value` raises (a stored refused value reads `nil`) ([#38](https://github.com/gabrieletassoni/thecore_settings/issues/38)).

**SET-034 JSON.** Given `kind: "json"`, when `raw` is `'{"a":[1,2]}'`, then it reads `{"a" => [1,
2]}`; `"{a:"` is invalid with "Value Incorrect JSON"; `"[NaN]"` is valid and reads `[NaN]`;
`'{"json_class":"Range","a":[1,3,false]}'` reads as a plain `Hash` (no object is created).

**SET-035 Email.** Given `kind: "email"`, when `raw` is `"a@b.it"`, then it is valid; `"a@"` is
invalid with "Value Incorrect email"; blank is valid.

**SET-036 Colour.** *Today*: given `kind: "color"`, when `raw` is `"zzz"`, then it is valid (no error is
added). `HexColorValidator.matches?` is `true` for `"fff"`, `"ffffff"` and `"fff\nxx"`, `false` for
`"#fff"` and `"ffff"`. *Intended* (maintainer, 2026-12-11): `"zzz"`, `"ffff"` and `"fff\nxx"` are invalid ("Value Incorrect color"); `"fff"`, `"#fff"`, `"ffffff"`, `"#ffffff"` and blank are valid ([#39](https://github.com/gabrieletassoni/thecore_settings/issues/39)).

**SET-037 URL and domain.** *Today*: given `kind: "url"`, when `raw` is `"example.com/a?b=1"`, then it is
stored as `"http://example.com/a?b=1"`; `"ht tp://%%%"` raises `Addressable::URI::InvalidURIError`
from `valid?`. Given `kind: "domain"`, `"https://www.example.com/path"` is stored as
`"www.example.com"` and `"example.com"` as `"example.com"`. *Intended* (maintainer, 2026-12-11): an unparseable `url` or `domain` is a validation error on `raw`; nothing raises ([#40](https://github.com/gabrieletassoni/thecore_settings/issues/40)).

**SET-038 Year placeholders.** Given a text kind, when `raw` is `"(c) {{year}}"`, then it reads `"(c)
2026"` in 2026; `"(c) {{year|2020}}"` reads `"(c) 2020-2026"`; `"(c) {{year|2026}}"` reads `"(c) 2026"`.

**SET-039 HTML cleaned on save.** Given `raw` `<b>hi</b><script>alert(1)</script><a
href="javascript:x" onclick="y">l</a>`, when it is saved, then `raw` becomes `<b>hi</b>alert(1)<a>l</a>`
for `sanitize` and `sanitize_code` (Rails safe list), `hialert(1)l` for `strip_tags`, and
`<b>hi</b><a>l</a>` for `sanitized` (Sanitize RELAXED); each reads back html-safe.

**SET-040 HTML returned as stored.** *Today*: given the same `raw`, when it is saved as `html` or `code`, then
`raw` and `value` keep the `<script>`, `javascript:` and `onclick` unchanged and `value` is html-safe;
`text` keeps it too but is not html-safe. `simple_format` keeps `raw` and reads `<p><b>hi</b>alert(1)<a>l</a></p>\n\n<p>line2</p>`
(sanitized at read); `simple_format_raw` reads the unsanitized markup inside `<p>` tags, html-safe. *Intended* (maintainer, 2026-12-11): drop the `html`, `code` and `simple_format_raw` kinds (a leftover row behaves as in SET-029, and SET-026 / SET-030 lose them in the same commit); `text` and `simple_format` stay as described ([#41](https://github.com/gabrieletassoni/thecore_settings/issues/41)).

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
saved, or a `simple_format` / `simple_format_raw` row is read, then it raises
`ThecoreSettings::NoRailsError` ("[thecore_settings] sanitize, simple_format and strip_tags types
require Rails, please add this gem after Rails in your Gemfile"). With Rails 8.1 loaded first, the
scrubber is a `Rails::HTML4::SafeListSanitizer`.

**SET-045 Saving YAML leaves YAML alone.** Given a `yaml` setting saved, when the process later calls
`YAML.load_file(path, symbolize_names: true)`, then it works (the gem requires `safe_yaml/load`, not
`safe_yaml`, which would redefine `YAML.load_file` and break I18n).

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
| SET-001 | security | disputed: [#21](https://github.com/gabrieletassoni/thecore_settings/issues/21) | existing, not id-named: `test/secret_settings_test.rb` |
| SET-002 | data integrity | confirmed | `test/secret_settings_test.rb` |
| SET-003 | data integrity | confirmed | `test/secret_settings_test.rb` |
| SET-004 | data integrity | confirmed | `test/secret_settings_test.rb` |
| SET-005 | security | confirmed | `test/secret_settings_test.rb` |
| SET-006 | host contract | confirmed | `test/secret_settings_test.rb` |
| SET-010 | data integrity | confirmed | `test/secret_settings_test.rb` |
| SET-047 | data integrity | disputed: [#26](https://github.com/gabrieletassoni/thecore_settings/issues/26) | |
| SET-048 | security | disputed: [#27](https://github.com/gabrieletassoni/thecore_settings/issues/27) | |

**SET-001 Which keys are secret.** *Today*: given a setting key (the namespace is ignored), when
`Setting.secret_key?(key)` is called, then it is `true` when the whole key, or its last
underscore-separated part, is `password`, `passwd`, `secret`, `private_key`, `api_key` or `token`,
case-insensitively: `password`, `PASSWORD`, `:password`, `smtp_password`, `passwd`, `client_secret`,
`vapid_private_key`, `api_key`, `access_token` → `true`; `secret_key`, `access_key`, `public_key`,
`token_expiry`, `password_confirmation`, `passwords`, `user_name`, `smtp.password`, `nil` → `false`. So `secret_key`, `access_key` and every other `*_key` are
serialized in clear. *Intended* (maintainer, 2026-11-30,
re-confirmed 2026-12-11): every `*_key` except `public_key` is secret too ([#21](https://github.com/gabrieletassoni/thecore_settings/issues/21)).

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
`Setting.find_by(ns: "smtp", key: "password").raw` or `pluck(:raw)`, then it gets `"s3cret"`.
`save_default(:password, "default", ns: "smtp")` keeps `"s3cret"`; a secret created with `raw: ""`
stores `""`.

**SET-010 Clearing a secret.** Given a stored secret, when it must become empty, then the way is to
destroy the row (the host's seeds recreate it empty); `Settings.set(key, "")` keeps the old value
(SET-002). `update_column(:raw, "")` skips the callback and clears it.

**SET-047 A blank save of a non-string secret.** *Today*: given `y/token` with `kind: "integer", raw:
"42"`, when it is saved with `raw: ""`, then the stored value becomes `"0"`; `y/api_key` with `kind:
"boolean", raw: "true"` saved with `nil` becomes `"false"` (the kind's blank default is filled before
the secret is kept). *Intended* (maintainer, 2026-12-11): a blank save keeps the stored secret
whatever its kind: `"42"` and `"true"` stay ([#26](https://github.com/gabrieletassoni/thecore_settings/issues/26)).

**SET-048 `inspect` shows a secret.** *Today*: given a stored `smtp/password = "s3cret"`, when
`inspect` is called on the row, then the output contains `s3cret`; `Setting.filter_attributes` is
`[]`. *Intended* (maintainer, 2026-12-11): `inspect` of a secret row shows `raw: [FILTERED]`;
non-secret rows are unchanged ([#27](https://github.com/gabrieletassoni/thecore_settings/issues/27)).

## Defaults and dump

Bulk load and export of settings: `ThecoreSettings.apply_defaults!` / `process_defaults`
(`lib/thecore_settings.rb`, also as `Settings.apply_defaults!`), `ThecoreSettings::Dumper`
(`lib/thecore_settings/dumper.rb`), `Setting#as_yaml`, and the rake tasks `settings:load`,
`settings:dump`, `settings:delete` and `settings:require` (`lib/thecore_settings/tasks.rb`, loaded by
the engine). No release/3 host or ATOM calls any of them: hosts seed with `find_or_create_by!`. The maintainer decided on 2026-12-11 to drop the whole seam ([#44](https://github.com/gabrieletassoni/thecore_settings/issues/44), superseding #22): every entry below is deleted with the code.

| id | risk | status | test |
| --- | --- | --- | --- |
| SET-049 | data integrity | disputed: [#44](https://github.com/gabrieletassoni/thecore_settings/issues/44) | existing, not id-named: `test/settings_test.rb` |
| SET-050 | data integrity | disputed: [#44](https://github.com/gabrieletassoni/thecore_settings/issues/44) | |
| SET-051 | data integrity | disputed: [#44](https://github.com/gabrieletassoni/thecore_settings/issues/44) | |
| SET-052 | data integrity | disputed: [#44](https://github.com/gabrieletassoni/thecore_settings/issues/44) | |
| SET-053 | data integrity | disputed: [#44](https://github.com/gabrieletassoni/thecore_settings/issues/44) | |
| SET-009 | security | disputed: [#44](https://github.com/gabrieletassoni/thecore_settings/issues/44) | |

**SET-049 Loading defaults.** *Today*: given a YAML file `n1: {k1: {kind: integer, value: 25, label: "K
one"}, k2: {value: null}}`, when `Settings.apply_defaults!(file)` runs, then `n1/k1` is `kind:
"integer", raw: "25", label: "K one"` and `n1/k2` is `kind: "string", raw: ""`; `enabled: false` is
honoured on a new row; a value already set (`main/site_name = "Customised"`) is kept, as in
`save_default` (SET-019). A missing file returns `nil` and does nothing. *Intended* (maintainer, 2026-12-11): drop, with the rest of the seam ([#44](https://github.com/gabrieletassoni/thecore_settings/issues/44)).

**SET-050 Refused defaults files.** *Today*: given a defaults file, when a key uses `type:`, then it raises
`ActiveModel::UnknownAttributeError` ("unknown attribute 'type' for ThecoreSettings::Setting."); a
Symbol or Date value raises `Psych::DisallowedClass`; a key whose value is a scalar (`k: plain`) raises
`NoMethodError` (`symbolize_keys!`); an empty file raises `NoMethodError` (`each_pair` for `nil`). Keys
processed before the error stay stored. *Intended* (maintainer, 2026-12-11): drop, with the rest of the seam ([#44](https://github.com/gabrieletassoni/thecore_settings/issues/44)).

**SET-051 Verbose loading writes into `main`.** *Today*: given the file of SET-049, when
`apply_defaults!(file, true)` runs, then it prints `[settings] Loading from <file>`, `k1 - default
'25' current ''` and `k2 - default '' current ''`, and it also creates empty rows `main/k1` and
`main/k2`. *Intended* (maintainer, 2026-12-11): drop, with the rest of the seam ([#44](https://github.com/gabrieletassoni/thecore_settings/issues/44)).

**SET-052 `rake settings:load`.** *Today*: given `config/settings.yml` (and optionally
`config/settings.<Rails.env>.yml`) in the host, when `rake settings:load` runs, then it loads the
environment file first and then `settings.yml`, verbose (so SET-051 applies), without overwriting set
values: `lns: {lk: {value: lv}}` stores `lns/lk = "lv"`. *Intended* (maintainer, 2026-12-11): drop, with the rest of the seam ([#44](https://github.com/gabrieletassoni/thecore_settings/issues/44)).

**SET-053 `rake settings:delete`.** *Today*: given rows in any namespace, when `rake settings:delete` runs,
then every row is deleted (count `0`), with no confirmation. *Intended* (maintainer, 2026-12-11): drop, with the rest of the seam ([#44](https://github.com/gabrieletassoni/thecore_settings/issues/44)).

**SET-009 `rake settings:dump`.** *Today*: given any rows, when `rake settings:dump` (or
`ThecoreSettings::Dumper.dump(path)`) runs, then it raises `NoMethodError` ("undefined method `each'
for class ThecoreSettings::Setting") and writes no file. Its `Setting#as_yaml` is public and returns
`{"type", "enabled", "label", "value"}` with `value` = `raw`, a secret's included in clear. *Intended* (maintainer, 2026-12-11): drop, with the rest of the seam ([#44](https://github.com/gabrieletassoni/thecore_settings/issues/44)).

## Engine hooks

What loading the gem does to a host: `ThecoreSettings::Engine` (`lib/thecore_settings/engine.rb`:
initializers `ThecoreSettings.add_to_migrations` and `ThecoreSettings.install_after_action`, the
`rake_tasks` block), the migrations (`db/migrate/`), the load-time branch of
`lib/thecore_settings.rb` and `ThecoreSettings.migrate!`. Internal: `version.rb`, the empty
`lib/tasks/thecore_settings_tasks.rake`, and the `else` branch of `lib/thecore_settings.rb` that loads
the model without Rails (dead: `rails` is a dependency).

| id | risk | status | test |
| --- | --- | --- | --- |
| SET-054 | host contract | confirmed | `test/engine_hooks_test.rb` |
| SET-055 | data integrity | confirmed | `test/engine_hooks_test.rb` |
| SET-056 | data integrity | disputed: [#46](https://github.com/gabrieletassoni/thecore_settings/issues/46) | |
| SET-057 | host contract | disputed: [#45](https://github.com/gabrieletassoni/thecore_settings/issues/45) | |
| SET-058 | host contract | confirmed | `test/engine_hooks_test.rb` |
| SET-059 | data integrity | disputed: [#46](https://github.com/gabrieletassoni/thecore_settings/issues/46) | |
| SET-060 | data integrity | disputed: [#48](https://github.com/gabrieletassoni/thecore_settings/issues/48) | |

**SET-054 The engine's migrations join the host's.** Given a host whose root path does not match the
engine's root, when the app boots, then the engine's `db/migrate` is appended to the host's
`db/migrate` paths, so `rails db:migrate` creates the table. When the host root does match (the Dummy
app inside the gem), nothing is appended: the Dummy app has only `test/dummy/db/migrate`, and
`test/test_helper.rb` migrates the engine's path itself.

**SET-055 The table.** Given the migrations run, then `thecore_settings` has `enabled` (boolean,
default `true`), `kind` (string, not null, default `"string"`), `ns` (string, default `"main"`), `key`
(string, not null), `raw` (text), `label` (string) and timestamps, an index on `key` and a unique index
on `(ns, key)`. A re-run of the create migration is SET-060.

**SET-056 Migrating from `rails_admin_settings`.** *Today* (read-only, not probed): given a
`rails_admin_settings` table, when the migration runs, then each old row is copied by
`find_or_initialize_by` on its attributes except `id`, `created_at`, `updated_at`, and each row that
fails validation prints its errors and is skipped. Without the table it prints "Table Does not Exists,
nothing to do! Yay". *Intended* (maintainer, 2026-12-11): drop the migration: every release/3 host already ran it; the entry is deleted with the file ([#46](https://github.com/gabrieletassoni/thecore_settings/issues/46)).

**SET-057 Each Rails request starts fresh.** *Today*: given namespaces `d`, `c` and `m` memoized, when any
`ActionController::Base` action finishes, then `Settings.unload!` runs (SET-016) and no namespace is
memoized. An `ActionController::API` action does not: the memo (`m`) survives the request. *Intended* (maintainer, 2026-12-11): the same `after_action` is installed on `ActionController::API`, so every Rails request starts with no memoized namespace ([#45](https://github.com/gabrieletassoni/thecore_settings/issues/45)).

**SET-058 The model loads at boot and queries the table.** (read-only for the connection-error case)
Given the app boots, when `ThecoreSettings.install_after_action` runs, then it loads the model, which
calls `Settings.table_exists?` and, when the table exists, reads the distinct namespaces to define
the `ns_*` scopes (SET-043); `ActiveRecord::NoDatabaseError` is treated as no table, and other
connection errors are not rescued.

**SET-059 `ThecoreSettings.migrate!`.** *Today*: given a row with `ns: nil`, when `ThecoreSettings.migrate!`
runs, then its `ns` becomes `"main"`. *Intended* (maintainer, 2026-12-11): drop: nothing calls it; the entry is deleted with the code ([#46](https://github.com/gabrieletassoni/thecore_settings/issues/46)).

**SET-060 Re-running the create migration.** *Today*: given the `thecore_settings` table and its
indexes, when the create migration runs again, then `create_table ... if_not_exists: true` skips the
table but `add_index` raises `ActiveRecord::StatementInvalid` (`PG::DuplicateTable: relation
"index_thecore_settings_on_key" already exists`). *Intended* (maintainer, 2026-12-11): a re-run on an
existing table is a no-op; the indexes are `if_not_exists` too ([#48](https://github.com/gabrieletassoni/thecore_settings/issues/48)).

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

**Full audit 2026-12-11**: the five seams drafted above have no guard on a constant outside the
gemspec's closure. Not integrations (Rails, Ruby standard library or gemspec dependencies):
`defined?(Rails::Html::WhiteListSanitizer)` (`lib/thecore_settings.rb:4`, rails-html-sanitizer via
Rails), `Object.const_defined?('Rails')` (`lib/thecore_settings.rb:58`), `defined?(Rails)` in
`Settings.root_file_path` and `require_rails`, `defined?(ActionController::Base)`
(`lib/thecore_settings/engine.rb:20`), `defined?(Psych)` (`lib/thecore_settings.rb:24`,
`processing.rb:136`), `respond_to?('update_attributes!')` (`namespaced.rb:185`), and the `LoadError`
rescues of `require_safe_yaml`, `require_sanitize`, `require_validates_email_format_of` and
`require_addressable` (`require_helpers.rb`), whose gems are all in the gemspec. No gem is used without
being in the gemspec. `safe_yaml` is in the gemspec but nothing calls it: the maintainer decided on
2026-12-11 to drop it ([#42](https://github.com/gabrieletassoni/thecore_settings/issues/42)).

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
