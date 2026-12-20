## 3.7.3 (2026-12-20)

- No change in behaviour. First release whose GitHub Release carries the Security reports of the
  ATOM CI line (Brakeman, bundler-audit and licence reports as assets, thecore#53), released after
  `bundle update --all`; CI coverage floor raised to 92.7 / 81.9.

## 3.7.2 (2026-12-11)

- A DSL write (`set`, `[]=`, setters) always looks the row up in the database (SET-061, host
  private ticket 7139): it went through the memoized row, so a row deleted since (another process, a
  rolled-back transaction, `Thecore::Seed.delete_setting`) made the write a silent no-op.

## 3.7.1 (2026-12-11)

- Every controller request starts with no memoized namespace, also after a request a
  `before_action` refused (SET-057, thecore_settings#49): `Settings.unload!` now runs in a
  `prepend_before_action` as well as in the `after_action`. Before, a refused request (a 401/403
  from authentication) kept the memo for the next request in that process.

## 3.7.0 (2026-12-11)

Behaviour inventory fixes (thecore#43 Phase B). Checked before release (2026-12-11): the 11 Labs
databases store only `string` settings, and no release/3 host or ATOM defines a boolean, `html`,
`code` or `simple_format_raw` setting.

Breaking:

- Reading a missing key writes nothing (SET-013, SET-014, thecore_settings#30):
  `Settings.ns(:d).nokey`, `get(key, kind:, default:)` and `<key>_enabled?` return `""`, the
  default processed by its kind, or `true`, without inserting a row. Rows are written only by
  setters, `set` and `[]=`. A host or ATOM that seeded a key by reading it must write it instead:
  `Thecore::Seed.save_setting(ns, key, nil)` (thecore_auth_commons) no longer creates the row on a
  fresh database; existing rows are unaffected.
- The `html`, `code` and `simple_format_raw` kinds are removed (SET-040, thecore_settings#41): they
  returned markup unchanged and html-safe. A leftover row is invalid on `kind` and reads `nil`.
  thecore_ui_rails_admin 3.10.1 drops their editors and requires this version.
- Stricter validation: a nil or blank key is invalid (SET-027, #35); an integer setting refuses
  decimals (SET-031, #36); a boolean setting must be `"true"` or `"false"` (SET-032, #37).

Fixed:

- Refused YAML (disallowed class, alias, object tag) is "Value Incorrect YAML" and reads `nil`,
  instead of raising (SET-033, #38).
- A colour setting refuses what is not a hex colour, `#` allowed (SET-036, #39): the check added no
  error since Rails 6.1.
- An unparseable url or domain is a validation error instead of raising (SET-037, #40).
- A non-String value with `kind: "yaml"` is stored as its YAML (SET-023, #32).
- A create conflict writes to the row of its own namespace, not one with the same key elsewhere
  (SET-024, #33).
- `ActionController::API` requests end with no memoized namespace, like `ActionController::Base`
  ones (SET-057, #45).
- A blank save keeps a secret of any kind, integer and boolean included (SET-047, #26).
- `inspect` shows a secret's value as `[FILTERED]` (SET-048, #27).
- Re-running the create migration is a no-op (SET-060, #48).

## 3.6.0 (2026-12-11)

Breaking for code outside release/3 (no release/3 host or ATOM uses any of it; hosts seed with
`find_or_create_by!` and read rows directly):

- The Settings DSL keeps only its read side (thecore_settings#29): removed `Settings.save_default`,
  `Settings.create_setting`, the `fallback:` option of `Settings.ns` with `ThecoreSettings::Fallback`,
  `Settings.ns_fallback`, `Namespaced#getnc` and `Settings.ns_default=`. The default namespace is
  always `"main"`; `Settings.unload!` only clears the memo.
- The Defaults and dump seam is gone (thecore_settings#44, supersedes #22):
  `ThecoreSettings.apply_defaults!` / `process_defaults`, `Settings.apply_defaults!`,
  `ThecoreSettings::Dumper`, `Setting#as_yaml` (it returned secrets in clear), the rake tasks
  `settings:require`, `settings:load`, `settings:dump` (broken) and `settings:delete`, and the
  `overwrite:` option of `Namespaced#set`.
- Removed `ThecoreSettings.migrate!` and the `rails_admin_settings` data migration
  `20210825113515` (thecore_settings#46): every release/3 host already ran it; its
  `schema_migrations` row stays and is harmless.
- An invalid value raises `ActiveRecord::RecordInvalid` on create too, as it already did on update
  (SET-022, thecore_settings#31). `ThecoreSettings::PersistenceException`, an `Exception` that a
  plain `rescue` missed, is removed.

Removed the unused `safe_yaml` runtime dependency (thecore_settings#42): YAML settings go through
`Psych.safe_load` only. A host that loses `safe_yaml` from its bundle with this release also changes
RailsAdmin's `yaml_load` (serialized fields) from `SafeYAML.load` to `YAML.safe_load`, which refuses
Symbols and Dates: check a host that edits a serialized field in RailsAdmin before updating.

## 3.5.1 (2026-12-11)

Every setting key ending in `_key` is now a Secret setting, except `public_key` and `*_public_key`
(SET-001, thecore_settings#21): `secret_key`, `access_key`, `aws_secret_access_key`,
`encryption_key`, ... were serialized in clear and shown in RailsAdmin. Like any Secret setting
they are still read by the code through `raw`, `serializable_hash` nulls them and a blank save keeps
the stored value. No release/3 host or ATOM defines such a setting today (only `private_key`,
already secret, and `public_key`).

## 3.5.0 (2026-12-10)

Removed the RailsAdmin configuration of `ThecoreSettings::Setting`: the `ThecoreSettings::RailsAdminConfig`
module (public API, hence the minor bump), the `_setting_value.html.erb` partial and the
`Object.const_defined?('RailsAdmin')` guard in the model (thecore ADR 0014 kind A). They moved to
thecore_ui_rails_admin 3.10.0, which depends on both RailsAdmin and this gem and tests the Secret
setting masking there (SET-007, SET-008; thecore_ui_rails_admin#23). Released as a pair:
thecore_ui_rails_admin 3.10.0 requires thecore_settings >= 3.5.0. A host on an older
thecore_ui_rails_admin must update both together, or the Settings page in RailsAdmin loses its
masking and value partial. The `admin.settings.*` translations stay here.

## 3.4.0 (2026-12-06)

Removed the `russian_phone` runtime dependency (no declared licence, Russian-format only, a
rails_admin_settings legacy) and the `phone` and `phones` setting kinds that used it
(thecore_settings#24): `Setting#phone_kind?` / `#phones_kind?` (and `_type?`), their validation,
the `require_russian_phone` helper, the `phone_invalid` / `phones_invalid` translations and the
RailsAdmin field. No release/3 host or ATOM defined a setting of those kinds. As in 3.3.0, a setting
of a removed kind is now invalid on `kind`; one already stored reads as `nil`.

Removed `mini_magick` from the runtime dependencies: this gem never used it. A host that uses
MiniMagick declares `gem "mini_magick"` in its own Gemfile (MyApp ACME does, for `lib/pdf_report.rb`).

The licence gate is now blocking: with #23 and #24 closed, the runtime closure has no violation.

## 3.3.1 (2026-12-06)

Declares the MIT licence (thecore_settings#23, thecore ADR 0015): `spec.license = "MIT"`, and the
licence file is now `LICENSE` (was `MIT-LICENSE`, the same MIT text, copyright 2016-2026 Gabriele
Tassoni), packaged in the gem. The licence gate no longer reports thecore_settings as undeclared,
here or in the ATOMs that depend on it.

## 3.3.0 (2026-12-06)

Removed the `shrine` and `geocoder` runtime dependencies, which this gem declared but never
required (thecore_settings#25 follow-up, thecore ADR 0014 kind D), and with them the setting kinds
that needed them: `file` and `image` (`ThecoreSettings::Uploads`, its Shrine uploader, the never
required `determine_mime_type.rb`, `Settings.file_uploads_supported` / `file_uploads_engine`,
`Setting#upload_kind?` / `#upload_type?` / `#to_path` and the RailsAdmin upload field) and `address`
(geocoding of `raw`; the create migration no longer adds `latitude`/`longitude`). No release/3 host
or ATOM used them. A setting of a removed kind is now invalid on `kind`; one already stored reads as
`nil`.

## 3.2.0 (2026-12-05)

On the ATOM CI line `atom-ci/v3` (thecore_settings#25, thecore ADR 0011-0016): lint (rubocop on
the shared base, offences frozen in `.rubocop_todo.yml` on 2026-12-05), the Dummy app suite on
PostgreSQL with a SimpleCov floor (`.coverage-floor.yml`), brakeman and bundler-audit, the gem
SBOM (CycloneDX, attached to this GitHub release with its `.sha256`) and the licence report, at
every push, at release and nightly. The gemspec now declares `rails >= 8.1, < 8.2`; the Gemfile
holds only `gemspec` and the test gems.

Removed, as dead branches no release/3 host loads (thecore ADR 0014 kind D): Mongoid
(`ThecoreSettings.orm`, `.mongoid?`, `.active_record?`, `ThecoreSettings::Mongoid`), Paperclip and
CarrierWave uploads (`ThecoreSettings::Uploads::CarrierWaveUploader`, `paperclip_options`),
`ThecoreSettings.track_history!` (PaperTrail, Mongoid::History), the Rich and ckeditor editors and
the RailsAdminToggleable list field in the RailsAdmin partial and config, and the RSpec `spec/`
inherited from rails_admin_settings. Shrine uploads, the RailsAdmin config and every setting kind
behave as before. `docs/BEHAVIOUR_INVENTORY.md` starts empty, with the classification of the
remaining guards.

## 3.1.0 (2026-11-25)

Secret settings are write-only (private ticket 6084, host ADR 0046 point 10). A setting whose key names a
secret (`password`, `*_password`, `passwd`, `secret`, `*_secret`, `private_key`, `api_key`, `token`,
`*_token`: `ThecoreSettings::Setting.secret_key?` / `#secret?`) keeps being read by the code as
before, but `as_json`/`to_json` return its `raw` as `null` (and ignore `methods:`), RailsAdmin shows
only whether it is set in list, show and export, the edit form is an empty password field, and a
blank save keeps the stored value. To clear a secret, destroy its row. No encryption: that is
release/4.

## 1.6.0 (2020-06-11)

Add shrine file uploads

## 1.5.0 (2018-06-09)

Add float type

## 1.4.1 (2018-03-07)

Fix activerecord + paperclip uploads
Minor code cleanup

## 1.4.0

Add new kinds

strip_tags (uses strip_tags rails helper)
simple_format (uses simple_format rails helper)
simple_format_raw (does NOT sanitize (allows ANY javascript) - uses simple_format rails helper with sanitize: false)
json

Use Psych.safe_load for yaml if available

## 1.3.1

add pt-BR locale (thanks @prem-prakash)

## 1.1.3

- Fix for namespace tabs when database table does not exist yet.

## 1.1.2

- Add namespace tabs in rails_admin
- Add code type with codemirror (requires glebtv-ckeditor)
- Fixed Paperclip installation checking #6. Thx @tanelj
- Add boolean data type #2. Thx @teonimesic

## 1.1.0

- Fix file type

## 1.0.0

- Support ActiveRecord

## 1.0.0.pre.1

Disable auto migrate. To migrate from 0.8 run:

```
ThecoreSettings.migrate!
```

## 0.9.1

  Settings.ns(ns) now defaults to fallback to Settings.ns_fallback
  If you want an NS without fallback, specify nil:
  Settings.ns(ns, fallback: nil)

## 0.9.0

- Added ActiveRecord support
- [!!!] Type renamed to Kind to avoid messing with AR STI column

Rename it in all invocations, then run migrate DB with:

    ThecoreSettings.migrate!

## 0.6.0

- Added namespaced settings
- Added loading of default settings from config/settings.yml
- Settings.label(key) is removed
- Added Settings.apply_defaults! to load settings from yml file without
  overwriting current settings.
  *note*: If setting type is changed and old value does not pass validation for
  new type, value will be reset to nil.
- Added rake settings:save_defaults to dump current settings to
  config/defaults.yml
