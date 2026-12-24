# Server kit: EVC Team Relay for the shared SOC vault

Runs the open-source [EVC Team Relay](https://github.com/entire-vc/evc-team-relay) server (Apache 2.0) on one Debian server, on an internal network. After installation it needs no internet access.

The kit is a thin layer over upstream's own Docker Compose setup: one override file, a settings generator, and scripts for images, backup, restore and members. Upstream's code is not changed.

| Pinned | Version |
| --- | --- |
| Upstream source | `v1.13.11`, commit `8475d20bb9a828b22f6d13b479a31aaf99e47409` |
| Control plane, relay server | `ghcr.io/entire-vc/evc-team-relay/control-plane:1.13.11`, `.../relay-server:1.13.11` |
| Database | `postgres:16.16` |
| Note storage | `pgsty/minio:RELEASE.2026-08-04T00-00-00Z`, client `pgsty/mc:RELEASE.2026-09-16T00-00-00Z` (upstream's choice) |
| Web server | `caddy:2.11.9` |
| Off by default | `prom/prometheus:v3.17.0`, `grafana/grafana:13.4.1`, web-publish `1.13.11`, `casbin/casdoor:v4.38.0` |

Digests are in `docker-compose.override.yml`. Only fake data was used in the tests (`analyst01@soc.example`, "Acme Corp (fake)").

## What you need

- A Debian server: 2 CPU cores, 4 GB memory (8 GB better), an encrypted data disk.
- Docker Engine 24 or later with Compose 2.24 or later, from [Docker's Debian repository](https://docs.docker.com/engine/install/debian/). Debian 12's own `docker-compose` package is too old.
- Packages: `apt install age rsync curl openssl nftables git`.
- Two DNS names that point to the server: `<hostname>` (live editing) and `cp.<hostname>` (accounts). Example: `relay.soc.example` and `cp.relay.soc.example`.
- A certificate from your internal authority that covers both names, with its key.
- A second host for the live copy, reachable over SSH, and a place for cold backups that can be disconnected or write-protected.
- A machine with internet access, once, to fetch the images.

## Install

**On the machine with internet access**

```bash
mkdir -p /opt/soc-relay && cd /opt/soc-relay
# copy this folder here as /opt/soc-relay/server-kit, then:
chmod +x server-kit/*.sh
git clone https://github.com/entire-vc/evc-team-relay
git -C evc-team-relay checkout 8475d20bb9a828b22f6d13b479a31aaf99e47409
server-kit/images-save.sh /tmp/soc-relay-images
```

Carry `/opt/soc-relay` and `/tmp/soc-relay-images` to the server (same paths).

**On the server, as root**

1. Settings and secrets. Every secret is generated here. Nothing is reused from upstream's samples.
   ```bash
   cd /opt/soc-relay/server-kit
   ./gen-env.sh relay.soc.example
   ```
   The first administrator is `admin@<hostname>`. If your domain ends in `.local`, `.test`, `.invalid`, `.localhost` or `.arpa`, the server refuses such addresses: set `ADMIN_EMAIL=...` before the command, and give analysts accounts with another domain.
2. Images: `./images-load.sh /tmp/soc-relay-images`
3. Certificate: put the certificate with its chain in `/opt/soc-relay/evc-team-relay/infra/certs/tls.crt` and the key in `certs/tls.key`. For a pilot without your authority: `./make-test-ca.sh relay.soc.example`, then install `certs/test-ca.crt` on the pilot workstations. The web server never asks a public authority for a certificate.
4. Egress block: edit the two address lists in `egress.nft`, then
   ```bash
   install -D -m 600 egress.nft /etc/soc-relay/egress.nft
   cp systemd/soc-relay-egress.service /etc/systemd/system/
   systemctl enable --now soc-relay-egress.service
   ```
   Test it as the comment in `egress.nft` describes.
5. Start: `./gen-env.sh --check && ./dc.sh up -d && ./dc.sh ps`. Every service must show "healthy" or "running". `./dc.sh` is `docker compose` for this stack.
6. Backups: see [Backups](#backups). Do this before anyone stores real notes.

Firewall: open only ports 80 and 443, only to the internal network and the VPN.

## First-start checklist

1. Sign in at `https://cp.<hostname>/v1/admin-ui/login` with `BOOTSTRAP_ADMIN_EMAIL` and `BOOTSTRAP_ADMIN_PASSWORD` from `infra/.env`. Change the password, then empty `BOOTSTRAP_ADMIN_PASSWORD` in `.env`.
2. Turn on two-factor sign-in for the administrator: `./enable-2fa.sh https://cp.<hostname>`. Store the backup codes.
3. Create one account per analyst in the admin pages (Users). Nobody can register on their own.
4. Each analyst turns on two-factor sign-in with `enable-2fa.sh` (it needs only `curl`). The server does not force it, so check who is missing:
   ```bash
   ./dc.sh exec -T postgres psql -U relay -d relay -Atc "select email from users where is_active and not totp_enabled"
   ```
5. Create the shared folders from Obsidian (the creator owns the folder), then add members: see below.
6. Create the backup canary: `./canary.sh create`, then run the first backup and `./restore-test.sh`.
7. **First sign-in from the office, in groups of 10.** The server accepts 10 sign-ins per minute from one network address, and office users may share one. Remote users have their own address. Let each group also finish its first download before the next starts.
8. In the Team Relay plugin, the server address is `https://cp.<hostname>`.
9. Check one sign-in in the audit log: it must show the workstation's address, not a `172.30.250.x` one. If it does not, the sign-in limit counts everyone together: ask before going on.

## Members ("restricted" mode)

One shared folder per customer or customer group. The folder's owner (the team lead) or an administrator runs:

```bash
./add-members.sh https://cp.relay.soc.example --list               # your folders and their ids
./add-members.sh https://cp.relay.soc.example <share-id> editor analysts.txt
```

`analysts.txt` has one email per line. The script stays under the server's limit of 30 additions per minute and waits when told to. It reports each address and ends with an error if any failed. Accounts must exist first.

## When someone leaves

Do both, in the admin pages or by API:

1. **Disable the account** (Users: toggle active). New sign-ins and new access are refused at once.
2. **Remove the membership** from every shared folder (Shares: remove member).

An Obsidian window that is already open can still read and write for **up to 5 minutes**. The notes already on that computer stay there: wipe or collect the device as for any synced file. For an administrator, also remove the administrator right. With Casdoor, do all of this in Team Relay too.

## What to send to the SIEM

| Source | Where | Shows |
| --- | --- | --- |
| Audit log | Database table `audit_logs`, also `GET /v1/admin/audit-logs` | Sign-ins, accounts created or changed, two-factor changes, shares, members added and removed, access tokens issued, with address and time |
| Web server log | `./dc.sh logs caddy` (JSON) | Every request with the client address. Failed sign-ins appear here as `401`/`403` on `/v1/auth/login`, not in the audit log |
| Server log | `./dc.sh logs control-plane relay-server` | Errors |
| Kit messages | syslog tag `soc-relay` | Backup, restore test and alert results. Level `crit` = act now |
| Egress block | Kernel log, prefix `soc-relay-egress-drop:` | A container tried to reach outside |

Audit log as JSON lines, for example every 10 minutes from the SIEM agent:

```bash
./dc.sh exec -T postgres psql -U relay -d relay -Atc \
  "select row_to_json(a) from audit_logs a where timestamp > now() - interval '10 minutes' order by timestamp"
```

For container logs, either read `/var/lib/docker/containers/*/*-json.log` or set Docker's `journald` log driver.

## Backups

Upstream's own nightly backup holds **only the accounts database, not the notes**. The kit adds both copies from the study. A backup holds the database, the note and file storage, and the settings, keys and certificate.

Set up once:

```bash
install -d -m 700 /etc/soc-relay
install -m 600 backup.conf.example /etc/soc-relay/backup.conf      # then edit it
age-keygen -o backup-identity.txt        # on ANOTHER machine. Keep this private key off the server
age-keygen -y backup-identity.txt        # prints the public key: put it in /etc/soc-relay/backup-recipients.txt
cp systemd/soc-relay-backup-*.service systemd/soc-relay-backup-*.timer /etc/systemd/system/
systemctl enable --now soc-relay-backup-cold.timer soc-relay-backup-live.timer soc-relay-backup-alert.timer
```

| Copy | Script | When | Notes |
| --- | --- | --- | --- |
| Cold | `backup-cold.sh` | Nightly, 01:30 | One encrypted file per night in `BACKUP_DEST`, 30 kept. Only the private key opens it. Move or copy the files to storage that is disconnected or write-protected afterwards: a folder the server can still write to does not protect against ransomware |
| Live | `backup-live.sh` | Every 5 minutes | `rsync` over SSH to `LIVE_TARGET` on the second host. Not encrypted there: protect that host like the server. It repeats deletions, so it does not replace the cold copy |
| Alert | `backup-alert.sh` | Hourly | Fails and logs at level `crit` if the cold backup is older than 26 hours, the live copy older than 20 minutes, or upstream's database dump is stale |

A backup can miss the last 10 seconds of typing: the relay writes edits to storage with that delay. Each analyst's computer also holds a copy of the notes.

**Restore** (replaces everything on the machine where it runs):

```bash
./restore.sh /path/soc-relay-20261224T013000Z.tar.age     # needs the private key, AGE_IDENTITY in backup.conf
./restore.sh /srv/soc-relay-live                          # on the second host, from the live copy
```

On a new machine, first copy `/opt/soc-relay` and run `images-load.sh` (skip `gen-env.sh`: the settings come from the backup).

**Restore test:** `restore-test.sh` restores the newest cold backup into a throwaway copy of the stack beside the running one, checks that the canary note comes back with its text, and removes the copy. It needs the private key, so run it on the second host (copy `/opt/soc-relay`, run `images-load.sh`, and put `backup.conf` and the private key there), weekly:

```bash
cp systemd/soc-relay-restore-test.* /etc/systemd/system/ && systemctl enable --now soc-relay-restore-test.timer
```

## Sign-in options

- **A, the default:** Team Relay accounts with two-factor sign-in. Nothing else to run.
- **B (internal directory over LDAP) and C (Microsoft Entra):** through Casdoor. The service is in `docker-compose.override.yml`, commented out, with its steps. C needs internet access for sign-in. Not tested by the kit.
- **D** (change the server to accept other providers) is not part of this kit.

Keep one local administrator account (option A) in every case.

## Upgrade

1. Read upstream's release notes. Choose the new tag.
2. On the connected machine: check out the new tag, put the new commit in `versions.env`, and the new versions and digests in `docker-compose.override.yml`. Run `images-save.sh`. A second person reviews the change.
3. On the second host: load the new images, then run `./restore-test.sh`. This restores last night's backup under the new version, including upstream's database migration. **Go on only if it passes.**
4. On the server: run `backup-cold.sh`, update `/opt/soc-relay` (kit and upstream checkout), `images-load.sh`, then `./dc.sh up -d`.
5. Check `./dc.sh ps`, one sign-in, one shared note, `./canary.sh check`.
6. To go back: check out the old versions again and `./restore.sh` the backup from step 4.

If `gen-env.sh` stops with "upstream's Caddyfile changed shape", upstream changed its web server file: review `Caddyfile.internal` by hand before starting.

## What was tested, and what was not

Tested on 2026-12-24, in two runs, in a Linux container (Ubuntu 24.04) with Docker 29.10 and Compose 5.8, real Postgres, MinIO and Caddy images, fake data. The control-plane and relay-server images were built from the same source tag (`v1.13.11`), because the published ones could not be downloaded there (see "Not tested").

First run:

- Stack started with the kit and a test authority. HTTPS answered on both names, plain HTTP redirected, no public certificate request in the web server log. Web access accepted from the site's own address only.
- 35 fake users, one fake customer folder. `add-members.sh` added 32 members, waited once when the server said to slow down, reported a missing account and a non-owner's refusal.
- A fake ticket note written through the API, `backup-cold.sh`, then database volume, note storage, settings and keys deleted, then `restore.sh`: the note came back identical (same SHA-256), members and accounts too.
- `restore-test.sh` passed on a good backup, and failed as it should on a damaged file and on a backup without the note storage.
- `gen-env.sh` refused to overwrite, and its check failed on upstream's sample values. Backup pruning, the failure log line, the alert (fresh and stale), two-factor setup and sign-in.
- `egress.nft` loaded: a container could not reach a simulated outside host, could with the table removed or the host listed, and a remote client still signed in. The audit log showed the remote client's real address, and a faked `X-Forwarded-For` header was ignored.

Second run, a retest with the kit installed at `/opt/soc-relay` as in "Install":

- **Core check, again from nothing.** `gen-env.sh`, test authority, start: every service healthy. HTTPS answered on both names, plain HTTP redirected. A fake user and a fake ticket note in a fake customer folder, `backup-cold.sh`, then database volume, note storage, settings, keys and certificate deleted, then `restore.sh`: the note came back identical (same SHA-256). `restore-test.sh` passed.
- **`backup-live.sh` end to end.** `rsync` 3.2.8 over SSH to a plain account (`socbackup`, throwaway key) behind an SSH server on the same machine. A second note, written after the cold backup, was in the live copy. Everything was deleted again, then `restore.sh` from the live folder: both notes came back identical (same SHA-256). `backup-alert.sh` said fresh after the copy, failed with its `ALERT` line once the last copy was 30 minutes old, and said fresh again after the next copy.
- **One fault found and fixed.** After a restore from the live folder, the settings, keys and certificate belonged to the backup account instead of root. `restore.sh` now gives them to root (one option on its copy command). The restore was repeated with the fix: every file belongs to root, notes identical.
- **`images-save.sh` / `images-load.sh` with all seven images of the default setup.** Four were downloaded again by their pinned digests (Postgres, MinIO, its client, Caddy). The backup image was the built one. The two built images were served from a local test registry in place of `ghcr.io`. All seven were saved, removed from Docker, checked and loaded: the image ids matched `images.list`, `.env` got seven entries, and the stack started from the loaded images with the note intact. A changed `images.list` was refused.
- **systemd units.** `systemd-analyze verify` (systemd 255) was clean on all nine with the kit at `/opt/soc-relay/server-kit`, and it did report a script name that was changed on purpose. The four timer schedules parse. Every script and unit name used in the units and in this README exists in the kit. The four backup and restore-test commands also ran the way systemd starts them (empty environment, settings in `/etc/soc-relay/backup.conf`): all passed.
- `shellcheck` 0.12: clean on the 13 scripts. `common.sh` has no first line that names its shell, so it was checked with `--shell=bash`: clean. `docker compose config` with the override: valid, also with each optional profile. It shows nine services, the pinned images, and only ports 80 and 443 published. `nft -c` accepts `egress.nft`.

Not tested:

- **The published control-plane and relay-server images.** Tried again in the second run. `ghcr.io` answered and the two pinned digests are what the `1.13.11` tags point to today. The image layers come from another host, `pkg-containers.githubusercontent.com`, and the test container's network refuses that host (`403 Forbidden`). So both images stayed built from source. The built relay image has no `curl`, so its health probe was replaced for the tests. The upstream backup image was built on a Debian base there instead of Alpine. Run the first-start checklist and `restore-test.sh` on the real images before the pilot.
- A real second host: the live copy and the restore from it ran on one machine.
- The units under a running systemd (timers firing, the egress block at boot): the test container does not run systemd.
- Casdoor, the monitoring profile (only its configuration was checked), a real Debian host, real Obsidian clients.

## Files

| File | Purpose |
| --- | --- |
| `docker-compose.override.yml` | Pinned images, features off, own web origin, trusted proxy, fixed network, Casdoor (commented) |
| `versions.env` | Pinned upstream tag and commit |
| `gen-env.sh` | Settings, secrets, relay key, web server file. `--check` finds placeholder values |
| `make-test-ca.sh` | Pilot-only test authority and certificate |
| `images-save.sh`, `images-load.sh` | Images to and from one checked file |
| `egress.nft`, `systemd/soc-relay-egress.service` | Egress block |
| `backup-cold.sh`, `backup-live.sh`, `backup-alert.sh`, `backup.conf.example` | Backups and alert |
| `restore.sh`, `restore-test.sh`, `canary.sh` | Restore, restore test, known note |
| `add-members.sh`, `enable-2fa.sh` | Members, two-factor sign-in |
| `dc.sh`, `common.sh` | `docker compose` for this stack, shared helpers |
| `casdoor.caddy.example` | Web server entry for Casdoor |
| `systemd/` | Services and timers for the above |
