# Behaviour inventory: thecore_settings

- **ATOM**: thecore_settings, release line 3 (3.2.0)
- **Last full audit**: none
- **Seams**: Settings DSL (not drafted) · Setting model (not drafted) · Secret settings (not drafted) · File uploads (not drafted) · Defaults and dump (not drafted) · Engine hooks (not drafted) · RailsAdmin config (not drafted)

The functional description of this ATOM and its test backlog (thecore ADR 0013). Entries are
drafted and confirmed seam by seam with the `behaviour-inventory` skill (thecore-skills plugin);
only `confirmed` entries drive `/tdd`, and test names start with the entry id (prefix `SET-`).
Inventory, tests and code change in the same commit.

## Optional integrations

Every guard on a constant outside the gemspec's dependency closure, classified at the ATOM test
standard adoption (thecore_settings#25, 2026-12-05) per thecore ADR 0014. "No host loads it" was
checked against the release/3 host lockfiles (MyTask, MyWarehouse, MyDeli, MyPrint, MyTrack, MyIoT
and the SPOT builders).

| guard | seam | kind | action |
| --- | --- | --- | --- |
| `app/models/thecore_settings/setting.rb:93` `Object.const_defined?('RailsAdmin')` | RailsAdmin config | A | moves to thecore_ui_rails_admin with `lib/thecore_settings/rails_admin_config.rb` and `app/views/rails_admin/main/_setting_value.html.erb`, in its Phase A (thecore_ui_rails_admin#23), released as a pair |
| `lib/thecore_settings/rails_admin_config.rb:4` `base.respond_to?(:rails_admin)` | RailsAdmin config | A | moves with the file above |
| `lib/thecore_settings/rails_admin_config.rb:14,20` `!defined?(Shrine)` | RailsAdmin config | A | moves with the file above (the non-Shrine link rendering is a Paperclip/CarrierWave leftover: decide there) |
| Mongoid (`ThecoreSettings::Mongoid`, `orm`, `mongoid?`, `active_record?`, Mongoid branches in `migrate!`, `Namespaced`, `Settings.table_exists?`, `Validation`, `ShrineUploader`) | Setting model | D | deleted |
| Paperclip / CarrierWave (`Uploads`, `CarrierWaveUploader`, the create migration's `file` column) | File uploads | D | deleted |
| PaperTrail, Mongoid::History, Mongoid::Userstamp (`ThecoreSettings.track_history!`) | Setting model | D | deleted |
| Rich, ckeditor (`form.respond_to?(:cktext_area)`) in `_setting_value.html.erb` | RailsAdmin config | D | deleted |
| `RailsAdminToggleable` in `rails_admin_config.rb` | RailsAdmin config | D | deleted |
| RSpec `spec/` (Mongoid, never run) | all | D | deleted |

**Open questions** (inside the dependency closure, so not optional integrations, but guarded as if
they were; settle when drafting the seam):

- `lib/thecore_settings/uploads.rb:9`, `lib/thecore_settings/processing.rb:34` `defined?(Shrine)`:
  shrine is a runtime dependency, but this gem never requires it, so file settings work only when
  the host (or an ATOM loaded earlier) has required it; in the Dummy app they are off. Options:
  require shrine here and drop the guards / keep the load-order probe as a host contract.
  `lib/thecore_settings/determine_mime_type.rb` (a copy of Shrine's plugin) is never required.
- `lib/thecore_settings/validation.rb:89`, `db/migrate/20161227101955_create_thecore_settings.rb:8`
  `Object.const_defined?('Geocoder')`: same for geocoder (runtime dependency, never required here).
  Options: require geocoder and drop the guards / drop the address kind and the dependency.
