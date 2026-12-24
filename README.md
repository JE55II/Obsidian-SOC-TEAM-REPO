# Obsidian SOC team vault

A shared Obsidian knowledge base for a SOC team: self-hosted, on Linux, with live merging when several analysts edit the same note. All customers, contacts and tickets in this repository are **fake**.

| Folder | What it is | Who uses it |
| --- | --- | --- |
| `shared-folder/` | The notes the team shares: customer folders and sheets, tickets, known positives, playbooks, handover, on-call. Core Obsidian only, no community plugin, no code. Open `Start here.md` | Every analyst, through the sync server |
| `workstation-vault/` | The local vault each analyst installs: reviewed plugins, settings and templates, with file hashes to verify. See `workstation-vault/Docs/Shared-use.md` | Every analyst, from a reviewed release of this repository |
| `plugin/` | Patch set and build script for the Team Relay Sync plugin: vendor servers removed, your server preset, web publishing and agent keys hidden. See `plugin/README.md` | Whoever builds the internal plugin release |
| `server-kit/` | Debian setup for the EVC Team Relay sync server: pinned images, generated secrets, internal certificate, egress block, cold and live backups with a restore test, member script. See `server-kit/README.md` | Whoever runs the server |
| `tools/check_vault.py` | Self-check of `shared-folder/`: ticket properties, verdicts, known-match rule, due times, duplicate numbers | Whoever changes the shared content |

## How the parts fit

- `workstation-vault/` stays on each computer and is never synced between analysts. It changes only through a reviewed release of this repository, approved by a second person.
- `shared-folder/` is the starting content of the folder that the sync server shares. Never put that folder in OneDrive, Git or Syncthing as well: use one sync tool only.

## Checks

```sh
python3 tools/check_vault.py shared-folder
sh workstation-vault/tools/test-hashes.sh
sh workstation-vault/tools/verify-hashes.sh /path/to/an/analyst/vault
plugin/build.sh https://your-relay-server   # builds, tests and verifies the plugin into plugin/dist/
```

## Not tested yet

Nothing here has been run inside the Obsidian app by the build. The checks above run outside Obsidian. Several Bases formulas in `shared-folder/Bases/` (due times, stale playbooks, "this note" filters) follow the Obsidian documentation but still need a look in the app.

## Licences

`workstation-vault/` keeps its own `LICENSE` and `THIRD-PARTY-NOTICES.md` for the bundled plugins.
