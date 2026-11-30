# Behaviour inventory: thecore_settings

> PROTOTYPE (wayfinder thecore#33). Throwaway branch `prototype/behaviour-inventory-secret-settings`, never merged.
> It tries the ADR 0013 flow on one seam.

- **ATOM**: thecore_settings, release line 3 (3.1.0)
- **Last full audit**: none (prototype covers one seam)
- **Seams**: [Secret settings](#secret-settings)

## Secret settings

`ThecoreSettings::Setting` with a key that names a secret, as seen by host code (`Settings`), by serialization (API / JSON), by RailsAdmin and by the `settings:dump` rake task.

| id | risk | status | test |
| --- | --- | --- | --- |
| SET-001 | security | disputed: [#21](https://github.com/gabrieletassoni/thecore_settings/issues/21) | `test/secret_settings_test.rb` (current list) |
| SET-002 | security | confirmed | `test/secret_settings_test.rb` |
| SET-003 | data integrity | confirmed | `test/secret_settings_test.rb` |
| SET-004 | data integrity | confirmed | `test/secret_settings_test.rb` |
| SET-005 | security | confirmed | `test/secret_settings_test.rb` |
| SET-006 | host contract | confirmed | `test/secret_settings_test.rb` |
| SET-007 | security | confirmed | none: RailsAdmin is not in the Dummy app |
| SET-008 | security | confirmed | none: RailsAdmin is not in the Dummy app |
| SET-009 | security | disputed: [#22](https://github.com/gabrieletassoni/thecore_settings/issues/22) | |
| SET-010 | data integrity | confirmed | `test/secret_settings_test.rb` |

**SET-001 Which keys are secret.** Given a setting key (the namespace is ignored), when `Setting.secret_key?(key)` is called, then it is true when the whole key, or its last underscore-separated part, is one of `password`, `passwd`, `secret`, `private_key`, `api_key`, `token`, case-insensitively: `password`, `admin_password`, `SMTP_PASSWORD`, `client_secret`, `vapid_private_key`, `access_token` → true. `user_name`, `public_key`, `token_expiry`, `contact_email`, `password_confirmation`, `passwords` → false. *Intended* (maintainer, 2026-11-30): any `*_key` except `public_key` is secret too. *Today*, `secret_key` and `access_key` are false: [#21](https://github.com/gabrieletassoni/thecore_settings/issues/21).

**SET-002 Blank save keeps a secret.** Given a stored secret `smtp/password = "s3cret"`, when it is saved with `raw` `""` or `nil` (RailsAdmin form, `update!`, `Settings.set`), then the stored value stays `"s3cret"`.

**SET-003 New value replaces a secret.** Given a stored secret `"s3cret"`, when it is saved with `"n3w"`, then the stored value is `"n3w"`.

**SET-004 Blank save clears a non-secret.** Given `smtp/user_name = "mailer"`, when it is saved with `""`, then the stored value is `""`.

**SET-005 A secret is never serialized.** Given `vapid/private_key = "PRIVATE-PEM"`, when it is serialized in any way (`to_json`, `as_json` with any `only:` / `methods:`, a relation's `to_json`), then the output never contains `PRIVATE-PEM`, and the `raw` key is `nil`. A non-secret (`vapid/public_key`) serializes its `raw` unchanged.

**SET-006 Host code reads the secret.** Given a stored `smtp/password = "s3cret"`, when host code calls `Settings.ns(:smtp).get(:password).raw` (or `.value`), then it gets `"s3cret"`.

**SET-007 RailsAdmin shows only whether it is set.** Given a secret, when it appears in the list, show or export, then the value cell is `••••••••` if stored and non-blank, `-` otherwise.

**SET-008 RailsAdmin edit form never prefills it.** Given a stored secret, when its edit form renders, then the field is an empty password input (`autocomplete="new-password"`) with the placeholder "Set: leave empty to keep it". It has no placeholder when nothing is stored.

**SET-009 `rake settings:dump` and secrets.** *Today:* the task raises `NoMethodError` (`ThecoreSettings::Setting.each` does not exist), so it dumps nothing. If it ran, `as_yaml` would write every secret in clear to `config/settings.yml`. *Intended* (maintainer, 2026-11-30): there is no dump task. Drop it and delete this entry in the same commit: [#22](https://github.com/gabrieletassoni/thecore_settings/issues/22).

**SET-010 Clearing a secret.** Given a stored secret, when the maintainer wants it empty, then the only way is to destroy the row (the seeds recreate it empty). `Settings.set(key, "")` keeps the old value (see SET-002).
