#!/bin/bash
# On the OFFLINE server, after gen-env.sh (or before a restore): check and load the image file made by images-save.sh,
# then point the settings at the loaded images.
#   images-load.sh <folder with soc-relay-images-*.tar.gz, images.list, SHA256SUMS>
# With an internal registry instead: push the images there yourself and set the same *_IMAGE
# variables in .env to your registry's names.
. "$(dirname "$0")/common.sh"
dir=${1:?usage: images-load.sh <folder>}
(cd "$dir" && sha256sum -c SHA256SUMS) || die "checksum mismatch: do not load these images"
gunzip -c "$dir"/soc-relay-images-*.tar.gz | docker load
while read -r _ tag _; do
  docker image inspect "$tag" >/dev/null 2>&1 || die "$tag is not there after loading"
done < "$dir/images.list"
if [ ! -f "$INFRA_DIR/.env" ]; then
  # Fine before a restore: the settings in the backup already name these images.
  echo "images loaded. No $INFRA_DIR/.env yet, so no settings changed: run gen-env.sh, then this again"
  exit
fi
sed -i '/^# BEGIN loaded images/,/^# END loaded images/d' "$INFRA_DIR/.env"
{
  echo "# BEGIN loaded images (written by images-load.sh)"
  sed -E 's/^([A-Z_]+) ([^ ]+).*/\1=\2/' "$dir/images.list"
  echo "# END loaded images"
} >> "$INFRA_DIR/.env"
echo "loaded and set in .env: $(wc -l < "$dir/images.list") images"
