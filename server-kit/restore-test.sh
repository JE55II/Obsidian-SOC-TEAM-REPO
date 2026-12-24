#!/bin/bash
# Restore test: restores the newest cold archive (or the given archive or folder) into a
# throwaway copy of the stack, without a web server, and checks that the canary note comes back
# with its text. The running service is not touched. Needs the age private key ($AGE_IDENTITY),
# so run it where restores are done (the second host). Exits non-zero and logs at level crit on failure.
#   restore-test.sh [archive.tar.age | folder]
. "$(dirname "$0")/common.sh"
src=${1:-$(find "$BACKUP_DEST" -maxdepth 1 -name 'soc-relay-*.tar.age' | sort | tail -n1)}
[ -n "$src" ] && [ -e "$src" ] || die "restore test: no backup found in $BACKUP_DEST"
T=$(mktemp -d /var/tmp/soc-relay-restoretest.XXXXXX)
up=$(dirname "$INFRA_DIR")
# A copy of the upstream infra folder without data or settings; ../apps is only referenced, never built.
mkdir "$T/infra"
tar -c -C "$INFRA_DIR" --exclude=./data --exclude=./.env --exclude=./certs --exclude=./canary.env --exclude=./docker-compose.override.yml . | tar -x -C "$T/infra"
ln -s "$up/apps" "$T/apps"
export INFRA_DIR=$T/infra COMPOSE_PROJECT_NAME=soc-relay-restoretest
# Its own network, beside the real one.
export KIT_SUBNET=172.30.251.0/24 KIT_IP_RANGE=172.30.251.128/25 KIT_CADDY_IP=172.30.251.2 KIT_BRIDGE=br-socrelayt
export RESTORE_SERVICES="control-plane relay-server postgres-backup"
cleanup() {
  dc down -v --remove-orphans >/dev/null 2>&1 || true
  rm -rf "$T"
}
trap cleanup EXIT
if "$KIT_DIR/restore.sh" --force "$src" >"$T.log" 2>&1 && "$KIT_DIR/canary.sh" check >>"$T.log" 2>&1; then
  rm -f "$T.log"
  log "restore test PASSED: $src restored, canary note identical"
else
  log "restore test FAILED for $src, details in $T.log" crit
  exit 1
fi
