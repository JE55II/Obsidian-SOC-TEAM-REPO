# Using the vault in a team

The vault was built for one person. This page says what changes when several analysts use it.

## What stays on each workstation

These are never shared or synced. Every analyst has their own copy, installed from this repository:

- `.obsidian/` (settings, plugins, CSS snippets)
- `Obsidian-Templates/`
- personal daily notes
- Task Time Tracker data (`.obsidian/plugins/task-time-tracker/data.json`), which holds customer names

## Where shared notes live

Shared notes (tickets, on-call, playbooks) live in **one separate synced folder**, synced by one tool only. Never also put that folder in OneDrive, Git or Syncthing: two sync tools on the same files create conflicts and duplicate notes.

## Where plugins and templates come from

Only from a **reviewed release of this repository**. Do not install or update a plugin from the plugin store, and do not copy a template from a colleague or from the shared folder.

Every change needs a second approver. Nobody approves their own change.

| Change | Approver |
|---|---|
| Plugins, and templates that contain JavaScript (all three ticket templates do) | IT |
| Template wording | Team manager |

Set the ticket prefix (`TICKET_PREFIX`) once in the repository, before the release. A template edited on a workstation is reported as changed by the check below.

## Check a workstation

Needs a POSIX shell with `sha256sum` (Linux, macOS with coreutils, Git Bash on Windows). Run it from a fresh copy of the repository, not from the vault you are checking:

```sh
tools/verify-hashes.sh "/path/to/workstation/vault"
```

It prints `OK` and exits 0 when the plugins, settings and templates match `RELEASE-SHA256SUMS`. Otherwise it exits 1 and lists each file as `CHANGED`, `MISSING` or `EXTRA`. Window layout, appearance, hotkeys and per-user plugin data are not checked; the full list and the reasons are at the top of `tools/make-hashes.sh`.

Two things the check cannot see, because Obsidian stores them outside the vault, per device. Check them in **Settings → Templater**; both must be off:

- *Enable user system command functions*
- *Enable startup templates*

For a new release, run `tools/make-hashes.sh`, then `tools/test-hashes.sh`, and commit `RELEASE-SHA256SUMS` with the change.

## Plugins in this release

Each plugin kept is one more to review at every update. The team decides for each one.

| Plugin | Version | Note | Team decision: keep / remove |
|---|---|---|---|
| Aurora Dashboard (SOC) | 1.2.11 |  | |
| Better Export PDF | 2.0.3 |  | |
| Calendar | 1.5.10 |  | |
| Dataview | 0.5.68 | Can run JavaScript found in notes. Switched off in this release; keep it off. | |
| Emoji Shortcodes | 2.2.0 |  | |
| Garble Text | 1.2.0 |  | |
| Multi-Column Markdown | 0.9.1 |  | |
| Natural Language Dates | 0.6.4 |  | |
| File Color | 1.1.0 |  | |
| Mind Map | 1.1.0 |  | |
| Style Settings | 1.0.9 |  | |
| Tasks | 8.6.0 |  | |
| Omnisearch | 1.32.0 |  | |
| Sheets Extended | 2.0.3 |  | |
| Task Time Tracker | 0.0.34 | Stores customer names in its settings file. No network call found. Local only, never synced. | |
| Templater | 2.26.0 | Runs JavaScript in templates. Can run system commands: off by default, not enabled here. Templates from this repository only. | |
| Widgets | 0.0.11 |  | |
