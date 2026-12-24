#!/bin/bash
# Restore everything from a cold archive or from a live-copy folder: settings and keys, database,
# note and file storage. REPLACES what this server holds now.
#   restore.sh [--force] <soc-relay-....tar.age | folder>
# Needs: upstream cloned at the pinned commit next to the kit, the images loaded, and for an
# archive the age private key ($AGE_IDENTITY). Database goes back through upstream's restore.sh.
. "$(dirname "$0")/common.sh"
force=no
if [ "${1:-}" = "--force" ]; then force=yes; shift; fi
src=${1:?usage: restore.sh [--force] <archive.tar.age | folder>}
[ -e "$src" ] || die "not found: $src"
[ -f "$INFRA_DIR/docker-compose.yml" ] || die "upstream not found at $INFRA_DIR"
if [ "$force" != yes ]; then
  read -r -p "This replaces all Team Relay data and settings in $INFRA_DIR. Type yes to go on: " a
  [ "$a" = yes ] || exit 1
fi
trap 'log "restore FAILED at line $LINENO" crit' ERR
lock

# 1. Unpack next to the data, where the postgres-backup container sees it as /backups/kit-restore.
R=$INFRA_DIR/data/backups/kit-restore
rm -rf "$R" && mkdir -p "$R"
if [ -d "$src" ]; then
  cp -a --no-preserve=ownership "$src"/. "$R"/   # a live copy belongs to the backup account there
else
  age -d -i "$AGE_IDENTITY" "$src" | tar -x -C "$R"
fi
gzip -t "$R/db.sql.gz" && [ -f "$R/.env" ] || die "$src is not a complete backup"

# 2. Stop the stack and drop the old database volume and note storage.
if [ -f "$INFRA_DIR/.env" ]; then dc down -v --remove-orphans; fi
rm -rf "$INFRA_DIR/data/minio"

# 3. Settings, keys, certificate, uploads: back in place.
tar -c -C "$R" --exclude=./db.sql.gz --exclude=./minio . | tar -x -C "$INFRA_DIR"
ln -sfn "$KIT_DIR/docker-compose.override.yml" "$INFRA_DIR/docker-compose.override.yml"

# 4. Database and note storage, with only the storage services running.
dc up -d --wait postgres minio
dc run --rm minio-init >/dev/null
dc up -d postgres-backup
# shellcheck disable=SC2016  # expanded inside the container
dc exec -T postgres-backup bash -c '
  set -e
  PGPASSWORD="$POSTGRES_PASSWORD" psql -h "$POSTGRES_HOST" -U "$POSTGRES_USER" -d "$POSTGRES_DB" -q -v ON_ERROR_STOP=1 \
    -c "DROP SCHEMA public CASCADE; CREATE SCHEMA public;"
  FORCE=true /usr/local/bin/restore.sh /backups/kit-restore/db.sql.gz
  mc alias set local "$MINIO_ENDPOINT" "$MINIO_ROOT_USER" "$MINIO_ROOT_PASSWORD" --quiet >/dev/null
  mkdir -p /backups/kit-restore/minio
  mc mirror --quiet --overwrite --remove /backups/kit-restore/minio "local/$MINIO_BUCKET" >/dev/null'
rm -rf "$R"   # it held the settings in clear

# 5. Everything else (RESTORE_SERVICES narrows it down for restore-test.sh).
# shellcheck disable=SC2086
dc up -d --wait ${RESTORE_SERVICES:-}
log "restore ok from $src"
