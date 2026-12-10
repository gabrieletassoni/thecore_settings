# Behaviour inventory: thecore_settings

- **ATOM**: thecore_settings, release line 3 (3.4.0)
- **Last full audit**: none
- **Seams**: Settings DSL (not drafted) · Setting model (not drafted) · Secret settings (not drafted) · Defaults and dump (not drafted) · Engine hooks (not drafted)

The functional description of this ATOM and its test backlog (thecore ADR 0013). Entries are
drafted and confirmed seam by seam with the `behaviour-inventory` skill (thecore-skills plugin);
only `confirmed` entries drive `/tdd`, and test names start with the entry id (prefix `SET-`).
Inventory, tests and code change in the same commit.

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
