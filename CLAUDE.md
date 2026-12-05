# thecore_settings — AI Context

## What this is

A Rails engine gem (Ruby) of the Thecore framework: the key/value **Settings** store every Thecore
app uses for runtime configuration (SMTP, SQL credentials, schedules, …), editable from RailsAdmin.
It is a fork of `rails_admin_settings`, renamed and moved onto ActiveRecord. Host apps get it through
`thecore_auth_commons`, never declared directly. Part of the framework documented at
https://github.com/gabrieletassoni/thecore/tree/release/3.

## Key files

| File | Purpose |
|---|---|
| `app/models/thecore_settings/setting.rb` | `ThecoreSettings::Setting`, one row per `(ns, key)` with a typed `raw` value |
| `lib/thecore_settings/settings.rb`, `namespaced.rb` | The `Settings.ns(:name).key` DSL |
| `lib/thecore_settings/kinds.rb`, `processing.rb`, `validation.rb` | Value types (string, integer, boolean, email, phone, color, file, …), parsing and validation |
| `lib/thecore_settings/rails_admin_config.rb`, `app/views/rails_admin/main/_setting_value.html.erb` | RailsAdmin list/edit configuration (moves to thecore_ui_rails_admin in its Phase A, thecore ADR 0014 kind A) |
| `lib/thecore_settings/storage/`, `uploads.rb` | File-typed settings (Shrine only, when the host has required it) |
| `docs/BEHAVIOUR_INVENTORY.md` | Behaviour inventory (thecore ADR 0013) and the Optional integrations classification (ADR 0014) |
| `db/migrate/` | Creates the table; migrates data from `rails_admin_settings` |

## Conventions

- Read a value with `ThecoreSettings::Setting.find_by(ns:, key:)` when it must always be fresh. The
  `Settings.ns(...)` DSL memoizes a namespace for the life of the process, so a long-running
  process (Sidekiq) doesn't see an admin's later edit.
- Host apps seed their defaults with `find_or_create_by!` in their own `db/seeds.rb`.
- **Secret settings are write-only** (3.1.0, host ADR 0046 point 10): a key matching
  `Setting::SECRET_KEY` (`password`, `*_password`, `private_key`, `*_secret`, `*_token`, `api_key`, ...)
  is read by code through `raw` as usual, but `serializable_hash` nulls `raw` (and drops `methods:`),
  RailsAdmin masks it in list/show/export and edits it in an empty password field, and a blank save
  keeps the stored value (`before_save`). Clearing one means destroying the row. Never add a
  serialization or view path that returns `raw` of a secret; encryption comes only on release/4.

## Running tests

Minitest suite under `test/`, with a minimal dummy app in `test/dummy` (Active Record + Action
Controller only) on **PostgreSQL only**, never SQLite. `test/dummy/config/boot.rb` keeps
`DATABASE_URL`'s server and credentials but always uses `thecore_settings_<env>`, so a run never
touches the host app's database. The schema comes from the engine's own `db/migrate/`.

```bash
bundle install
(cd test/dummy && RAILS_ENV=test bin/rails db:create)   # one-time
bin/test                                               # or: bundle exec rake test
bin/test test/settings_test.rb                         # single file
JUNIT_REPORT_DIR=tmp/junit bin/test                    # + JUnit XML, as CI does
```

The Gemfile holds only `gemspec` and the test gems (`pg`, `minitest`, `minitest-reporters`): every
runtime dependency, Rails included (`>= 8.1, < 8.2`), is in the gemspec, so a missing one fails the
suite. `Gemfile.lock` is never committed. Minitest only: the RSpec `spec/` inherited from
`rails_admin_settings` (Mongoid) was deleted at the ATOM test standard adoption.

Defaults YAML for `Settings.apply_defaults!` uses `kind:` per key; `type:` (the old
`rails_admin_settings` spelling) is not an Active Record attribute and is refused.

New behaviour starts as `confirmed` entries in `docs/BEHAVIOUR_INVENTORY.md` (thecore ADR 0013),
with tests whose names start with the entry id, in the same commit as the code. No code for a gem
outside the gemspec's dependency closure (thecore ADR 0014): see the inventory's Optional
integrations table.

## CI and release

`.github/workflows/gempush.yml` is only a thin caller of the ATOM CI line,
`gabrieletassoni/thecore/.github/workflows/atom-ci.yml@atom-ci/v3` (thecore ADR 0011; the line's
README on that branch is the reference). This repo is the line's **GitHub canary** (thecore#35):
every change to `atom-ci/v3` is proved green here, on a trial branch whose caller points at the
`atom-ci/v3-wip-<topic>` work branch, before it is merged.

At every push and pull request, nightly (05:00 Europe/Rome, `schedule:`) and at release, the line
runs:

- **lint**: rubocop and rubocop-rails at the versions pinned in the line's `ci/versions.yml`, on
  `.rubocop.yml`, which inherits the line's `ci/rubocop.yml`. `.rubocop_todo.yml` freezes the
  offences of 2026-12-05: new code may not add any, and nobody mass-autocorrects. Run locally with
  those exact versions (`rubocop --format progress`).
- **test**: the suite above on PostgreSQL, with SimpleCov line + branch coverage; it fails below
  `.coverage-floor.yml`, which is raised by hand only (after each Behaviour inventory seam lands).
- **security**: brakeman (blocking) and bundler-audit (blocking at release and nightly).
  Accepted findings go in `config/brakeman.ignore` (each with a note) or `.bundler-audit.yml` (each
  with an expiry and a note); there are none today.
- **sbom**: the gem SBOM (CycloneDX JSON 1.7) and its `.sha256`.
- **licences**: the licence report on the SBOM, **report-only** until #23 (declare MIT) and #24
  (russian_phone) are closed; then set `licence-gate: blocking` under `with:` in the caller.

Release: bump `lib/thecore_settings/version.rb` (and `CHANGELOG.md`) and push to `release/3`. The
line's publish job runs only on `release/3`, only when every job above is green and only for a
version with no tag yet: it verifies the SBOM, pushes the gem to RubyGems.org (skipping a version
already there), tags it and creates the GitHub release with the SBOM, its `.sha256` and the JUnit
report attached. Then, in each host app, `bundle update thecore_settings --conservative` and commit
`Gemfile.lock` together with the moved submodule pointer.

The nightly is watched by the Nightly watcher (thecore ADR 0018): a red nightly becomes a
"Nightly red" issue here.

Configured in the GitHub repository settings, not in files: **CodeQL** default setup (report-only,
Security → Code scanning), **secret scanning with push protection** (a push containing a
recognised secret is rejected: remove it and rotate it, never bypass), **Dependabot alerts** with
no `dependabot.yml`. When a finding needs work, open a GitHub issue (see Agent skills).

## Agent skills

### Issue tracker

Tasks, issues, bugs, tickets and specs for this repository live **only** in its GitHub Issues
(`gabrieletassoni/thecore_settings`), handled with the `gh` CLI. See `docs/agents/issue-tracker.md`.

**Mandatory rule.** Whenever a skill or development work creates, reads, updates, comments on,
assigns, blocks or closes a task, issue, bug, ticket or spec (for example /to-tickets, /to-spec,
/triage, /wayfinder, /implement, /diagnosing-bugs, /code-review, closing a piece of work, a bug found
during a session), do it in this repository's GitHub Issues following `docs/agents/issue-tracker.md`.
Never use private tracker, `.scratch/` or local Markdown files as a tracker: private tracker is only for the repositories
on Bancolini's GitLab. `#123` means a GitHub issue number of this repository. If `gh` doesn't work,
stop and say so instead of falling back to another tracker.

### Triage labels

The five canonical triage roles map to GitHub labels with the same name (`needs-triage`,
`needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root, created lazily when the first
term or decision is resolved. See `docs/agents/domain.md`.

### Skills

Matt Pocock's skills come from the `mattpocock-skills` Claude Code plugin installed on the
developer's **host** (`claude plugins install mattpocock-skills`, official marketplace), never
vendored here: no `.agents/skills/`, `.claude/commands/` or `skills-lock.json`. Its `ask-matt` skill
maps how the skills connect.
