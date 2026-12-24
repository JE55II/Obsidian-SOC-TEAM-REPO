#!/usr/bin/env bash
# Check a built plugin for hosts it could contact on its own.
#   ./verify.sh [dist-dir] [patched-source-dir]
# Fails on: a vendor host, a URL not explained below, a stylesheet that loads
# anything, a checksum mismatch, or (with a source dir) a vendor host in code
# or a changed/missing path guard.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
dist=${1:-$here/dist}
srcdir=${2:-}
. "$here/UPSTREAM"   # repo, tag, commit
server=$(sed -n 's/^server=//p' "$dist/BUILD_INFO")
vendor='entire\.vc|teamrelay\.ru'
fail=0

# Every URL the build may contain: "pattern<TAB>why it is acceptable".
allow=$(cat <<ALLOW
^${server//./\\.}\$	the team's own relay server, set by build.sh
^http://127\.0\.0\.1:	loopback listener for the sign-in callback; never leaves the machine
^http://www\.w3\.org/(1999|2000)/	XML namespace name used to create SVG/HTML elements; never fetched
^https://svelte\.dev/e/	text of Svelte runtime error messages; never fetched
^https://github\.com/sveltejs/svelte\$	text of a Svelte error message; never fetched
^https://github\.com/yjs/yjs/issues/438\$	text of a Yjs warning; never fetched
^https://(cp|auth)\.example\.com\$	placeholder text in an input field
^https://github\.com/entire-vc/evc-team-relay-obsidian/issues/new\$	bug-report link; opens the browser only when a user clicks it in the debug-mode report dialog
^https://github\.com/entire-vc/evc-team-relay-obsidian\$	author link in manifest.json (credit to upstream); shown by Obsidian, not fetched
ALLOW
)

for f in main.js manifest.json styles.css; do
	[ -f "$dist/$f" ] || { echo "FAIL  missing $dist/$f"; exit 1; }
	if grep -aEiq "$vendor" "$dist/$f"; then
		echo "FAIL  vendor host in $f: $(grep -aEio "[a-z0-9.-]*($vendor)" "$dist/$f" | sort -u | tr '\n' ' ')"; fail=1
	fi
done

echo "URL-like strings left in the build:"
urls=$(cat "$dist/main.js" "$dist/manifest.json" "$dist/styles.css" \
	| grep -aEo "(https?|wss?|ftp)://[^\"'\` <>)\\\\]+" | sed 's/[,.;]*$//' | sort -u)
while IFS= read -r u; do
	[ -n "$u" ] || continue
	why=""
	while IFS=$'\t' read -r pat reason; do
		if [[ $u =~ $pat ]]; then why=$reason; break; fi
	done <<<"$allow"
	if [ -n "$why" ]; then echo "  ok    $u  --  $why"; else echo "  FAIL  $u  --  not explained"; fail=1; fi
done <<<"$urls"

# Stylesheet-loaded or protocol-relative resources would dodge the scan above.
css=$(grep -aEo "@import[^;]*|url\([^)]*\)" "$dist/styles.css" | grep -avE "^url\(['\"]?(data:|#)" || true)
if [ -n "$css" ]; then echo "FAIL  styles.css loads a resource:"; echo "$css"; fail=1; fi
if grep -aEq "[\"'\`]//[a-z0-9-]+\.[a-z]" "$dist/main.js"; then
	echo "FAIL  protocol-relative URL in main.js"; fail=1
fi

(cd "$dist" && sha256sum --quiet -c SHA256SUMS) || { echo "FAIL  SHA256SUMS does not match"; fail=1; }

if [ -n "$srcdir" ]; then
	# Comments may still name the vendor; code may not.
	hits=$(grep -rInE "$vendor" "$srcdir/src" "$srcdir/manifest.json" "$srcdir/styles.css" \
		| grep -vE '^[^:]+:[0-9]+:\s*(//|/?\*|<!--)' || true)
	if [ -n "$hits" ]; then echo "FAIL  vendor host in patched source code:"; echo "$hits"; fail=1; fi

	# The guard that refuses server-sent paths outside the shared folder.
	guard="src/InboundFileDownloader.ts src/serverRelocation.ts __tests__/inboundSync.test.ts"
	# shellcheck disable=SC2086
	if git -C "$srcdir" diff --quiet "$commit" -- $guard \
		&& grep -q 'path-traversal guard' "$srcdir/__tests__/inboundSync.test.ts" \
		&& grep -q '\.obsidian/plugins/evil\.js' "$srcdir/src/InboundFileDownloader.ts"; then
		echo "path guard: present and identical to upstream $tag"
	else
		echo "FAIL  path guard changed or missing ($guard)"; fail=1
	fi
fi

if [ "$fail" = 0 ]; then echo "verify: OK"; else echo "verify: FAILED"; exit 1; fi
