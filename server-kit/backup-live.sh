#!/bin/bash
# Live copy to the second host: database dump + note and file storage + settings, by rsync over SSH.
# Run every few minutes by its timer. The copy repeats deletions, so it does not replace the cold backup.
# On the second host: restore.sh --force <the LIVE_TARGET folder> brings the service up there.
. "$(dirname "$0")/common.sh"
trap 'log "live copy FAILED at line $LINENO" crit' ERR
[ -n "${LIVE_TARGET:-}" ] || die "LIVE_TARGET is not set in $CONF"
lock
snapshot
mapfile -t paths < <(snap_paths)
# -R keeps the path after "/./", so the far side has the same layout as a cold archive.
rsync -aR --delete -e "ssh -o BatchMode=yes" \
  "$STAGE/./db.sql.gz" "$STAGE/./minio" "${paths[@]/#/$INFRA_DIR/./}" "$LIVE_TARGET/"
touch "$INFRA_DIR/data/backups/.kit-live-ok"
echo "live copy ok: $LIVE_TARGET"
