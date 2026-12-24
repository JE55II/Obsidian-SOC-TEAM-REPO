#!/bin/bash
# A known note that restore-test.sh looks for after a test restore.
#   canary.sh create   once, after first start: asks for an administrator sign-in, creates the
#                      user backup-canary@<hostname> with its own shared folder and one note
#   canary.sh check    reads the note back from the running stack; fails if the text is not there
# Talks to the containers directly from the Docker host (no HTTPS, no proxy), so it also works
# on a test stack that has no web server.
. "$(dirname "$0")/common.sh"
TEXT='soc-relay backup canary - do not edit'
# The note above as a ready-made Yjs update (text type "contents", as the Obsidian plugin uses).
UPDATE_B64='AQEBAAQBCGNvbnRlbnRzJnNvYy1yZWxheSBiYWNrdXAgY2FuYXJ5IC0gZG8gbm90IGVkaXQKAA=='
cip() { docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$(dc ps -q "$1")"; }
CP=http://$(cip control-plane):8000
RELAY=http://$(cip relay-server):8080
ENVF=$INFRA_DIR/canary.env
export no_proxy='*'
relay_token() {  # relay_token USER_TOKEN MODE
  api POST "$CP/v1/tokens/relay" "$1" "{\"share_id\":\"$CANARY_SHARE\",\"doc_id\":\"$CANARY_DOC\",\"mode\":\"$2\"}" | jget token | grep .
}

case ${1:-} in
create)
  [ ! -e "$ENVF" ] || die "$ENVF already exists"
  echo "Sign in as an administrator, to create the canary user."
  admin=$(api_login "$CP")
  CANARY_EMAIL=backup-canary@$(sed -n 's/^DOMAIN_BASE=//p' "$INFRA_DIR/.env")
  CANARY_PASSWORD=$(openssl rand -hex 16)
  [ "$(api POST "$CP/v1/admin/users" "$admin" "{\"email\":\"$CANARY_EMAIL\",\"password\":\"$CANARY_PASSWORD\"}" | tail -n1)" = 201 ] \
    || die "could not create $CANARY_EMAIL"
  tok=$(RELAY_EMAIL=$CANARY_EMAIL RELAY_PASSWORD=$CANARY_PASSWORD api_login "$CP")
  CANARY_SHARE=$(api POST "$CP/v1/shares" "$tok" '{"kind":"folder","path":"_backup-canary","visibility":"private"}' | jget id | grep .) \
    || die "could not create the canary shared folder"
  CANARY_DOC=$(cat /proc/sys/kernel/random/uuid)
  base64 -d <<<"$UPDATE_B64" | curl -sS -f -X POST -H "authorization: Bearer $(relay_token "$tok" write)" \
    --data-binary @- "$RELAY/d/$CANARY_DOC/update" || die "could not write the canary note"
  (umask 077; printf 'CANARY_EMAIL=%s\nCANARY_PASSWORD=%s\nCANARY_SHARE=%s\nCANARY_DOC=%s\n' \
    "$CANARY_EMAIL" "$CANARY_PASSWORD" "$CANARY_SHARE" "$CANARY_DOC" > "$ENVF")
  echo "canary note created ($ENVF)"
  ;;
check)
  [ -r "$ENVF" ] || die "no $ENVF: run 'canary.sh create' first"
  # shellcheck disable=SC1090
  . "$ENVF"
  tok=$(RELAY_EMAIL=$CANARY_EMAIL RELAY_PASSWORD=$CANARY_PASSWORD api_login "$CP") || die "canary user cannot sign in"
  curl -sS -f -H "authorization: Bearer $(relay_token "$tok" read)" "$RELAY/d/$CANARY_DOC/as-update" | grep -acF "$TEXT" >/dev/null \
    || die "canary note is missing or its text differs"
  echo "canary note found, text identical"
  ;;
*) die "usage: canary.sh create|check" ;;
esac
