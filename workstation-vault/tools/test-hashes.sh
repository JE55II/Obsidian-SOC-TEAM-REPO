#!/bin/sh
# Self-check for make-hashes.sh and verify-hashes.sh. Run from anywhere: tools/test-hashes.sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { echo "TEST FAILED: $1" >&2; exit 1; }
copy() { rm -rf "$tmp/v"; mkdir "$tmp/v"; cp -R "$here/../.obsidian" "$here/../Obsidian-Templates" "$tmp/v/"; }

sh "$here/make-hashes.sh" "$here/.." - | cmp -s - "$here/../RELEASE-SHA256SUMS" || fail "RELEASE-SHA256SUMS is out of date"

copy
echo '{}' > "$tmp/v/.obsidian/workspace.json"                       # volatile: must not fail
echo '{}' > "$tmp/v/.obsidian/plugins/task-time-tracker/data.json"  # per-user: must not fail
sh "$here/verify-hashes.sh" "$tmp/v" >/dev/null || fail "healthy copy rejected"

echo '//x' >> "$tmp/v/.obsidian/plugins/dataview/main.js"
sh "$here/verify-hashes.sh" "$tmp/v" 2>/dev/null | grep -q '^CHANGED  .obsidian/plugins/dataview/main.js$' || fail "changed main.js not listed"
! sh "$here/verify-hashes.sh" "$tmp/v" >/dev/null 2>&1 || fail "changed main.js accepted"

copy
mkdir "$tmp/v/.obsidian/plugins/evil" && echo x > "$tmp/v/.obsidian/plugins/evil/main.js"
! sh "$here/verify-hashes.sh" "$tmp/v" >/dev/null 2>&1 || fail "added plugin folder accepted"

copy
rm "$tmp/v/.obsidian/plugins/calendar/main.js"
! sh "$here/verify-hashes.sh" "$tmp/v" >/dev/null 2>&1 || fail "missing plugin file accepted"

copy
sed 's/"enableDataviewJs": false/"enableDataviewJs": true/' "$here/../.obsidian/plugins/dataview/data.json" > "$tmp/v/.obsidian/plugins/dataview/data.json"
! sh "$here/verify-hashes.sh" "$tmp/v" >/dev/null 2>&1 || fail "Dataview JavaScript switch accepted"

echo "all hash tests passed"
