#!/bin/bash
# Nightly cold backup: database + note and file storage + settings and keys, in one archive
# encrypted with age to the public keys in $AGE_RECIPIENTS. Keeps the newest $KEEP archives.
# Exits non-zero and writes a syslog line (tag soc-relay, level crit) on any failure.
# Note: the relay writes an edit to storage about 10 seconds after it happens.
. "$(dirname "$0")/common.sh"
trap 'log "cold backup FAILED at line $LINENO" crit; rm -f "${out:-}.partial"' ERR
[ -s "$AGE_RECIPIENTS" ] || die "no age public key in $AGE_RECIPIENTS"
mkdir -p "$BACKUP_DEST"
lock
snapshot
out=$BACKUP_DEST/soc-relay-$(date -u +%Y%m%dT%H%M%SZ).tar.age
mapfile -t paths < <(snap_paths)
tar -c -C "$STAGE" db.sql.gz minio -C "$INFRA_DIR" "${paths[@]}" | age -R "$AGE_RECIPIENTS" -o "$out.partial"
[ -s "$out.partial" ]
mv "$out.partial" "$out"
# Keep the newest $KEEP (one archive per night; a manual extra run uses up one of them).
find "$BACKUP_DEST" -maxdepth 1 -name 'soc-relay-*.tar.age' | sort | head -n "-$KEEP" | xargs -r rm -f --
log "cold backup ok: $out ($(du -h "$out" | cut -f1)), $(find "$BACKUP_DEST" -maxdepth 1 -name 'soc-relay-*.tar.age' | wc -l) kept"
