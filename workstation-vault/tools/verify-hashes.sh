#!/bin/sh
# Check a workstation vault against the reviewed release.
#
#   tools/verify-hashes.sh VAULT [SUMS_FILE]
#
# Run it from a fresh copy of the repository, so that neither this script nor
# RELEASE-SHA256SUMS comes from the vault being checked.
# Exits 1 and lists the files that are CHANGED, MISSING or EXTRA. Extra files
# only fail under .obsidian/plugins/ and Obsidian-Templates/ (both hold code);
# other extra files are shown as a NOTE.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
vault=${1:-$here/..}
sums=${2:-$here/../RELEASE-SHA256SUMS}
[ -s "$sums" ] || { echo "verify-hashes: no hash list at $sums" >&2; exit 2; }

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
sh "$here/make-hashes.sh" "$vault" - > "$tmp"

# both files hold "<64 hex>  <path>" lines
if awk '
	{ h = substr($0, 1, 64); p = substr($0, 67) }
	NR == FNR { rel[p] = h; next }
	{ seen[p] = 1 }
	!(p in rel) {
		if (p ~ /^(\.obsidian\/plugins|Obsidian-Templates)\//) { print "EXTRA    " p; bad = 1 }
		else print "NOTE     extra file, not in the release: " p
		next
	}
	rel[p] != h { print "CHANGED  " p; bad = 1 }
	END {
		for (p in rel) if (!(p in seen)) { print "MISSING  " p; bad = 1 }
		exit bad
	}' "$sums" "$tmp"
then
	echo "OK: $vault matches the release"
else
	echo "FAILED: $vault differs from the release" >&2
	exit 1
fi
