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

## Test status, 2026-12-24

| Part | Passed | Where |
| --- | --- | --- |
| `shared-folder/` | `check_vault.py`: all checks passed | Cloud container and a Linux workstation |
| `workstation-vault/` | Hash tests passed under `sh` and `dash`; the vault matches its release hashes | Cloud container and a Linux workstation |
| `plugin/` | All 6 patches apply; 1,662 of 1,662 upstream tests pass; `verify.sh` OK; three builds gave the same `main.js` hash | Cloud container. On the workstation the patches applied, but the build could not run: no Node.js there |
| `server-kit/` | Start, HTTPS, members, two-factor sign-in, egress block, cold backup, live backup over SSH, restore from both, restore test, image save and load, systemd unit checks, `shellcheck` | Cloud container, with the two Team Relay images built from the pinned source tag |

Found by these tests and fixed: a restore from the live copy left the settings and keys owned by the backup account (`server-kit/restore.sh`), and `plugin/build.sh` now says which tool is missing before it starts.

**Not tested yet**

- Anything inside the Obsidian app: the Bases views of `shared-folder/` (due times, stale playbooks, "this note" filters follow the documentation only), the plugins of `workstation-vault/`, and the patched sync plugin.
- The sync plugin against a live server, and live editing between two computers.
- The published Team Relay images: the test network refused the host that serves their layers. Run the first-start checklist and `restore-test.sh` on them before a pilot.
- A real Debian host, a real second host for the live backup, the timers under a running systemd, Casdoor sign-in.

## Licences

`workstation-vault/` keeps its own `LICENSE` and `THIRD-PARTY-NOTICES.md` for the bundled plugins.
