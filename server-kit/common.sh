# Shared settings and helpers. Sourced by the kit scripts, not run.
set -Eeuo pipefail   # -E: the ERR traps of the scripts also fire inside functions
umask 077
KIT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# Default layout: /opt/soc-relay/server-kit (this folder) next to /opt/soc-relay/evc-team-relay (upstream).
INFRA_DIR=${INFRA_DIR:-$(dirname "$KIT_DIR")/evc-team-relay/infra}
CONF=${SOC_RELAY_CONF:-/etc/soc-relay/backup.conf}
# shellcheck disable=SC1090
if [ -r "$CONF" ]; then . "$CONF"; fi
BACKUP_DEST=${BACKUP_DEST:-/var/backups/soc-relay}
KEEP=${KEEP:-30}
AGE_RECIPIENTS=${AGE_RECIPIENTS:-/etc/soc-relay/backup-recipients.txt}
AGE_IDENTITY=${AGE_IDENTITY:-/etc/soc-relay/backup-identity.txt}
# Seen by the postgres-backup container as /backups/kit-stage.
STAGE=$INFRA_DIR/data/backups/kit-stage
# What a backup holds besides the database dump and the note storage (paths below INFRA_DIR).
SNAP_PATHS=(.env relay/relay.toml certs Caddyfile.internal caddy-extra canary.env data/uploads data/relay)

# log MESSAGE [syslog-level]: to the terminal/journal and to syslog (tag soc-relay), for the SIEM.
log() {
  echo "$1"
  logger -t soc-relay -p "user.${2:-info}" -- "$1" 2>/dev/null || true
}
die() { log "ERROR: $1" err >&2; exit 1; }

dc() { (cd "$INFRA_DIR" && docker compose "$@"); }

# One backup or restore at a time.
lock() {
  mkdir -p "$INFRA_DIR/data/backups"
  exec 9>"$INFRA_DIR/data/backups/.kit-lock"
  flock -w 900 9 || die "another backup or restore is still running"
}

# Consistent copy of the database and the note storage into $STAGE, while the server runs.
# Uses the tools in upstream's postgres-backup container; same pg_dump options as upstream backup.sh.
snapshot() {
  mkdir -p "$STAGE/minio" && chmod 700 "$STAGE"   # plain copy of the data: root only
  # shellcheck disable=SC2016  # expanded inside the container
  dc exec -T postgres-backup bash -o pipefail -c '
    set -e
    PGPASSWORD="$POSTGRES_PASSWORD" pg_dump -h "$POSTGRES_HOST" -U "$POSTGRES_USER" -d "$POSTGRES_DB" \
      --no-owner --no-acl --clean --if-exists | gzip > /backups/kit-stage/db.sql.gz.tmp
    mv /backups/kit-stage/db.sql.gz.tmp /backups/kit-stage/db.sql.gz
    mc alias set local "$MINIO_ENDPOINT" "$MINIO_ROOT_USER" "$MINIO_ROOT_PASSWORD" --quiet >/dev/null
    mc mirror --quiet --overwrite --remove "local/$MINIO_BUCKET" /backups/kit-stage/minio >/dev/null'
  gzip -t "$STAGE/db.sql.gz"
}

# Paths of SNAP_PATHS that exist, one per line.
snap_paths() {
  local p
  for p in "${SNAP_PATHS[@]}"; do
    if [ -e "$INFRA_DIR/$p" ]; then echo "$p"; fi
  done
}

# --- small API helpers (curl only) ---------------------------------------------------------
# jget KEY: first string value of KEY in the JSON on stdin; empty when absent.
jget() { { grep -o "\"$1\" *: *\"[^\"]*\"" || true; } | sed -n '1s/^[^:]*: *"\(.*\)"$/\1/p'; }

# api METHOD URL [TOKEN] [JSON]: prints the body, then the HTTP status on the last line.
api() {
  local args=(-sS -X "$1" -w '\n%{http_code}' -H 'content-type: application/json')
  if [ -n "${CACERT:-}" ]; then args+=(--cacert "$CACERT"); fi
  if [ -n "${3:-}" ]; then args+=(-H "authorization: Bearer $3"); fi
  if [ -n "${4:-}" ]; then args+=(--data "$4"); fi
  curl "${args[@]}" "$2"
}

# api_login CP_URL: prints an access token. Uses RELAY_EMAIL / RELAY_PASSWORD, or asks.
# Asks for the two-factor code when the account has one.
api_login() {
  local cp=$1 email=${RELAY_EMAIL:-} pw=${RELAY_PASSWORD:-} out code
  if [ -z "$email" ]; then read -r -p "Email: " email </dev/tty; fi
  if [ -z "$pw" ]; then read -r -s -p "Password: " pw </dev/tty; echo >/dev/tty; fi
  out=$(api POST "$cp/v1/auth/login" "" "{\"email\":\"$email\",\"password\":\"$pw\"}")
  if [[ $out == *"2FA is enabled"* ]]; then
    code=${RELAY_TOTP:-}
    if [ -z "$code" ]; then read -r -p "Two-factor code: " code </dev/tty; fi
    out=$(api POST "$cp/v1/auth/login/2fa" "" "{\"email\":\"$email\",\"password\":\"$pw\",\"totp_code\":\"$code\"}")
  fi
  echo "$out" | jget access_token | grep . || { echo "sign-in failed: $(echo "$out" | tr '\n' ' ')" >&2; return 1; }
}
