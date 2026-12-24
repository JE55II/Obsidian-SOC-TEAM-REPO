#!/bin/bash
# On a machine WITH internet access: fetch every image pinned in docker-compose.override.yml
# (by digest), build upstream's small backup image, and write them to one file for the offline server.
#   images-save.sh [--all] [output-folder]      --all also takes the optional images (OPT_*:
#                                               monitoring, web publishing, Casdoor)
# Needs: docker, and upstream cloned at the pinned commit next to the kit (for the backup image).
# Output: soc-relay-images-<version>.tar.gz, images.list, SHA256SUMS. Carry all three across.
. "$(dirname "$0")/common.sh"
. "$KIT_DIR/versions.env"
all=no
if [ "${1:-}" = "--all" ]; then all=yes; shift; fi
out=${1:-.}
mkdir -p "$out"
: > "$out/images.list"
tags=()
# Every "${NAME_IMAGE:-reference}" in the override file, commented-out services included.
while read -r pin; do
  var=${pin#\$\{}; var=${var%%:-*}
  ref=${pin#*:-}; ref=${ref%\}}
  if [ "$all" = no ] && [[ $var == OPT_* ]]; then continue; fi
  tag=${ref%@*}
  if [ "$var" = BACKUP_IMAGE ]; then
    # Not published by upstream: built from upstream's Dockerfile (reused if already built).
    docker image inspect "$tag" >/dev/null 2>&1 || docker build -t "$tag" "$INFRA_DIR/backup"
  else
    docker pull "$ref"
    docker tag "$ref" "$tag"   # "docker save" cannot keep a digest, so the offline side uses name:version
  fi
  echo "$var $tag $(docker image inspect -f '{{.Id}}' "$tag")" >> "$out/images.list"
  tags+=("$tag")
done < <(grep -oE '\$\{[A-Z_]+_IMAGE:-[^}]+\}' "${OVERRIDE_FILE:-$KIT_DIR/docker-compose.override.yml}" | sort -u)
[ "${#tags[@]}" -gt 0 ] || die "no image found in the override file"
tarball=soc-relay-images-$UPSTREAM_TAG.tar.gz
docker save "${tags[@]}" | gzip > "$out/$tarball"
(cd "$out" && sha256sum "$tarball" images.list > SHA256SUMS)
echo "saved ${#tags[@]} images to $out/$tarball ($(du -h "$out/$tarball" | cut -f1))"
