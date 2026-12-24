#!/bin/bash
# Missing-backup alert, run hourly by its timer. Exits non-zero and writes one syslog line per
# problem (tag soc-relay, level crit): alert on that line, or on the failed unit, in the SIEM.
. "$(dirname "$0")/common.sh"
bad=0
fresh() { [ -n "$(find "$1" -maxdepth 1 -name "$2" -mmin "-$3" 2>/dev/null | head -n1)" ]; }
fresh "$BACKUP_DEST" 'soc-relay-*.tar.age' $(( ${COLD_MAX_AGE_HOURS:-26} * 60 )) \
  || { log "ALERT: no cold backup newer than ${COLD_MAX_AGE_HOURS:-26} h in $BACKUP_DEST" crit; bad=1; }
if [ -n "${LIVE_TARGET:-}" ]; then
  fresh "$INFRA_DIR/data/backups" .kit-live-ok "${LIVE_MAX_AGE_MIN:-20}" \
    || { log "ALERT: no live copy to $LIVE_TARGET in the last ${LIVE_MAX_AGE_MIN:-20} min" crit; bad=1; }
fi
# Upstream's own check of its nightly database dump (its Telegram alert stays off).
BACKUP_DIR=$INFRA_DIR/data/backups POSTGRES_DB=$(sed -n 's/^POSTGRES_DB=//p' "$INFRA_DIR/.env") \
  bash "$INFRA_DIR/backup/backup-age-alert.sh" >/dev/null \
  || { log "ALERT: upstream database dump is missing or stale in $INFRA_DIR/data/backups" crit; bad=1; }
[ "$bad" = 0 ] && echo "backups are fresh"
exit "$bad"
