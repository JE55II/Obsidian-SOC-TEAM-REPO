#!/usr/bin/env bash
# Build the SOC-hardened Team Relay Sync plugin.
#   ./build.sh [server-url]      default: https://relay.soc.example (placeholder)
# Env: UPSTREAM_URL  clone from an internal mirror instead (must carry the tag)
#      WORK          existing empty directory to build in and keep (default: temp dir, removed at exit)
#      SKIP_TESTS=1  skip upstream's test suite
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
. "$here/UPSTREAM"   # repo, tag, commit
for tool in git npm npx sha256sum; do
	command -v "$tool" >/dev/null || { echo "$tool is needed and was not found (Node.js brings npm and npx)" >&2; exit 2; }
done
placeholder="https://relay.soc.example"
server=${1:-$placeholder}

# Origin only: the plugin appends /v1/... itself.
if ! [[ $server =~ ^https?://[A-Za-z0-9.-]+(:[0-9]+)?$ ]]; then
	echo "server URL must look like https://host[:port] (no path, no trailing slash): $server" >&2; exit 2
fi
if [[ $server =~ entire\.vc|teamrelay\.ru ]]; then
	echo "refusing to preset a vendor host: $server" >&2; exit 2
fi

if [ -n "${WORK:-}" ]; then
	work=$WORK
else
	work=$(mktemp -d)
	trap 'rm -rf -- "$work"' EXIT
fi
src="$work/upstream"
[ ! -e "$src" ] || { echo "$src already exists; give an empty WORK directory" >&2; exit 2; }

git clone --quiet "${UPSTREAM_URL:-$repo}" "$src"
cd "$src"
git -c advice.detachedHead=false checkout --quiet "$commit"
[ "$(git rev-parse HEAD)" = "$commit" ] || { echo "commit mismatch" >&2; exit 1; }
# The build takes its version from the tag, so the tag must name the pinned commit.
[ "$(git rev-parse "$tag^{commit}")" = "$commit" ] || { echo "tag $tag is not $commit" >&2; exit 1; }

# git apply, not git am: new commits would change `git describe`, hence the version.
for p in "$here"/patches/*.patch; do
	git apply --whitespace=nowarn "$p"
	echo "applied $(basename "$p")"
done

cfg=src/RelayOnPremConfig.ts
[ "$(grep -c "\"$placeholder\"" "$cfg")" = 1 ] || { echo "placeholder not found exactly once in $cfg" >&2; exit 1; }
sed -i "s|\"$placeholder\"|\"$server\"|" "$cfg"

npm ci --ignore-scripts --no-audit --no-fund
[ "${SKIP_TESTS:-}" = 1 ] || npx jest
npm run build

mkdir -p "$here/dist"
cp main.js manifest.json styles.css LICENSE NOTICE "$here/dist/"
printf 'upstream=%s\ntag=%s\ncommit=%s\nserver=%s\n' "$repo" "$tag" "$commit" "$server" > "$here/dist/BUILD_INFO"
(cd "$here/dist" && sha256sum BUILD_INFO LICENSE NOTICE main.js manifest.json styles.css > SHA256SUMS)

"$here/verify.sh" "$here/dist" "$src"
echo "built $here/dist for $server"
cat "$here/dist/SHA256SUMS"
