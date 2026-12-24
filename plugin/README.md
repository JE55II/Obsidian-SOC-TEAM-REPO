# Team Relay Sync: SOC patch set

A small patch set that turns the open-source Obsidian plugin
[Team Relay Sync](https://github.com/entire-vc/evc-team-relay-obsidian) into an
internal build that only knows the team's own Team Relay server.
It is not a fork: `build.sh` clones upstream at a pinned commit, applies the
patches and builds.

| | |
| --- | --- |
| Upstream | `https://github.com/entire-vc/evc-team-relay-obsidian` |
| Pinned | tag `0.1.38`, commit `2e350afe7a02958f143180b1392215ed5fa27a16` (see `UPSTREAM`) |
| Built plugin id | `team-relay-sync-soc` |
| Patches | 6, 13 files touched, 45 lines added and 131 removed, tests included |

`0.1.38` is the latest release tag and the version the study examined.
Upstream `main` is three commits ahead; they change only `README.md`.

## Build

Needs `git`, `bash`, Node.js 22 and npm, and access to GitHub and the npm
registry (or internal mirrors of both).

```sh
./build.sh https://relay.soc.internal     # your server: scheme and host, no path
./verify.sh                               # also run by build.sh
```

`build.sh`:

1. clones upstream, checks out the pinned commit and checks the hash and tag,
2. applies `patches/*.patch` with `git apply`,
3. writes the server address into `src/RelayOnPremConfig.ts`,
4. runs `npm ci --ignore-scripts` (lockfile respected, no new dependencies),
5. runs upstream's test suite, then upstream's `npm run build`,
6. writes `dist/`: `main.js`, `manifest.json`, `styles.css`, `LICENSE`,
   `NOTICE`, `BUILD_INFO` and `SHA256SUMS`,
7. runs `verify.sh`.

Without an argument it builds for the placeholder `https://relay.soc.example`.
Options: `UPSTREAM_URL=<mirror>` to clone from an internal mirror (it must carry
the tag), `WORK=<empty dir>` to keep the build tree, `SKIP_TESTS=1`.

The build is reproducible: two builds from clean directories gave identical
`SHA256SUMS` (Node 22.24, npm 10.9, Linux x64). For the placeholder address,
`main.js` is `9dd1aa6b872b4b39ee6303c2affe64c4c88bdb9331fe3da3d8ca90f89d976863`.

## What each patch changes

| Patch | Change | Why |
| --- | --- | --- |
| `0001` drop the second vendor preset and the delete protection | Removes the preset `cp.teamrelay.ru` and empties `WELL_KNOWN_SERVER_IDS`, the list that hid the Remove button | No vendor server offered; none marked as not removable |
| `0002` point the one preset server at the team's own relay | Replaces `cp.tr.entire.vc` with the placeholder that `build.sh` rewrites; names it "SOC Team Relay" | Exactly one preset: yours |
| `0003` hide web publishing and agent keys | Both share screens ignore the server's `web_publish_enabled` flag; the three buttons that open the agent-key screen are removed, with their two event handlers | Features the SOC does not use; the server turns them off too |
| `0004` remove vendor links from the settings header and billing | Deletes the header links (GitHub, vendor docs, MCP, Mesh, all with `utm_` tracking parameters) and two `teamrelay.ru` legal links | Last vendor hosts in the bundle. They opened only on a click |
| `0005` give the internal build its own plugin id and name | `manifest.json`: id `team-relay-sync-soc`, name "Team Relay Sync (SOC build)", new description, author link to the upstream repository | See "Plugin id" below |
| `0006` do not load a logo from a server-supplied URL | Drops `branding.logo_url` from the cached server info | The server list loaded an image from whatever address the server named |

Tests that asserted the vendor presets, the protection, the Agent Keys button or
the legal links are updated in the same patch. None is skipped or deleted.
Upstream suite: 1661 of 1661 pass before patching, 1662 of 1662 after (one test
added: a deleted preset is re-added on load).

**Server list behaviour, unchanged from upstream:** users can still add, edit
and remove servers. If the preset is removed, upstream's settings migration adds
it again at the next plugin load. No new settings screen was built.

**Left in place, unreachable:** the agent-key screen and client methods, the web
publishing code, the billing screen (shown only if the server reports billing).
The share management modal still asks your server for a share's agent-key list
and discards the answer.

## Outbound calls the plugin makes on its own

| Call | Destination | Action |
| --- | --- | --- |
| Sync, sign-in, `/v1/server/info`, `/v1/health?version=` polling | Servers in the server list | Kept: your server |
| Server logo image | URL sent by the server | Removed (`0006`) |
| Update check, telemetry, analytics, web fonts, avatars, release notes | None found | None |
| Build-time `API_URL` / `AUTH_URL` (hosted cloud backend) | Empty strings upstream | None |
| Enterprise tenant licence fetch (`/.well-known/evc-team-relay/license`) | Only an address a user types into "Configure enterprise tenant" | Kept: not automatic |

Links that only open the browser on a click: the bug-report link in the
debug-mode report dialog (public GitHub issue form, with plugin version and
user agent in the address), a banner link if your server sends one, and
checkout links if your server has billing on.

## verify.sh

Fails if `main.js`, `manifest.json` or `styles.css` contains `entire.vc` or
`teamrelay.ru`, if any URL in them is not on the explained list, if the
stylesheet loads anything, or if `SHA256SUMS` does not match. With the patched
source tree as second argument it also fails on a vendor host in code (comments
excepted) and checks that the path guard files are identical to upstream.

Remaining URL-like strings, all printed with their reason:

| String | Why acceptable |
| --- | --- |
| Your server address | Set by `build.sh` |
| `http://127.0.0.1:<port>` | Loopback listener for the sign-in callback |
| `http://www.w3.org/...` | XML namespace names, never fetched |
| `https://svelte.dev/e/...`, `https://github.com/sveltejs/svelte`, `https://github.com/yjs/yjs/issues/438` | Text of library error messages |
| `https://cp.example.com`, `https://auth.example.com` | Placeholder text in input fields |
| `https://github.com/entire-vc/evc-team-relay-obsidian/issues/new` | Bug-report link, click only |
| `https://github.com/entire-vc/evc-team-relay-obsidian` | Author link in `manifest.json` |

## Path guard

Upstream refuses a server-sent path that leaves the shared folder, for example
`../../.obsidian/plugins/evil.js` (`src/InboundFileDownloader.ts`; tests in
`__tests__/inboundSync.test.ts`, "path-traversal guard"). No patch touches these
files. `verify.sh` confirms they are identical to upstream, and the 5 guard
tests pass in the patched tree.

## Plugin id

Obsidian matches updates from the public directory by plugin id. Under the
upstream id `team-relay-sync`, "Check for updates" would offer to replace the
internal build with the public one, vendor servers included. The id
`team-relay-sync-soc` is not in the directory, so nothing can update over it.
It also gives the build its own settings folder, so vendor servers saved by an
earlier public install are not carried over. Remove the public plugin from
vaults that have it.

## Install from an internal Git release

1. Publish the six files of `dist/` as a release on the internal Git server.
   Record the hash of `SHA256SUMS` in the change ticket.
2. On each workstation, download them into
   `<vault>/.obsidian/plugins/team-relay-sync-soc/` and check them:

   ```sh
   cd "<vault>/.obsidian/plugins/team-relay-sync-soc"
   sha256sum -c SHA256SUMS
   ```

   On Windows: `Get-FileHash main.js -Algorithm SHA256` and compare with the
   line in `SHA256SUMS`.
3. Restart Obsidian and enable "Team Relay Sync (SOC build)" under Community
   plugins. Obsidian needs only `main.js`, `manifest.json` and `styles.css`; keep
   `LICENSE` and `NOTICE` beside them.

## Rebuild for a new upstream version

1. Read the upstream changelog and the diff between the old and new tag. Look
   for new hosts, new network calls and new share or server features.
2. Put the new tag and its full commit hash in `UPSTREAM`.
3. Run `./build.sh <server>`. If a patch no longer applies, clone upstream at
   the new tag, apply the patches by hand (`git am -3 patches/*.patch`), fix
   the conflict, and write them out again:
   `git format-patch --no-signature --zero-commit --no-stat -o patches <tag>..HEAD`.
4. `verify.sh` fails on any URL it has no reason for. Find where the new string
   comes from, then either patch it out or add a line with the reason to the
   list in `verify.sh`.
5. Review the patches and the new `SHA256SUMS`, then release.

## Not covered

- Nothing here was run inside the Obsidian app. The hidden buttons, the server
  list and the removed header were checked by upstream's component tests and
  type checks only.
- Upstream's `npm run typecheck:tests` reports 4 errors on the unpatched tag as
  well; the patches add none. `typecheck:svelte`, `check:svelte-events` and
  `eslint` pass.
- The patches hide features in the plugin. They are not access control: the
  server must also have web publishing and agent keys turned off.

## Licence

Team Relay Sync is MIT-licensed, copyright (c) 2024-2026 Entire VC. The patches
are changes to that work under the same licence. Keep `LICENSE` and `NOTICE`
with every copy of the build; `build.sh` puts both in `dist/`. `manifest.json`
keeps "EVC Team" as author.
