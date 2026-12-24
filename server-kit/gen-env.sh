#!/bin/bash
# Create the server settings with fresh secrets. Run once, as root, on the server.
#   gen-env.sh <hostname>     e.g. gen-env.sh relay.soc.example
#   gen-env.sh --check        fail if a placeholder value from upstream's samples is still in use
# Writes into the upstream infra folder: .env (0600), relay/relay.toml (0600), Caddyfile.internal,
# and links docker-compose.override.yml. Refuses to overwrite an existing .env.
# Optional environment: ADMIN_EMAIL (default admin@<hostname>), KIT_SUBNET (a free /24, default 172.30.250.0/24).
. "$(dirname "$0")/common.sh"
. "$KIT_DIR/versions.env"

check() {
  local bad=0 k
  cd "$INFRA_DIR"
  # Placeholder values from upstream's env.example / relay.toml.example, in lines that are in use.
  if grep -nE '^[A-Za-z_]+=.*(change-me|change-this-too|replace-me|<set-me>|REPLACE_WITH|cp\.tr\.entire\.vc|example\.(com|org)([^a-z]|$))' .env; then bad=1; fi
  if grep -nE '^[^#]*(REPLACE_WITH|"MINIO_ROOT_(USER|PASSWORD)"|example\.com)' relay/relay.toml; then bad=1; fi
  for k in POSTGRES_PASSWORD MINIO_ROOT_PASSWORD JWT_SECRET RELAY_PRIVATE_KEY; do
    if ! grep -qE "^$k=[^ #]{16,}" .env; then echo "$k is empty or too short"; bad=1; fi
  done
  # Upstream keeps the database password in two places.
  if ! grep -q "^DATABASE_URL=.*:$(sed -n 's/^POSTGRES_PASSWORD=//p' .env)@" .env; then
    echo "DATABASE_URL does not carry POSTGRES_PASSWORD"; bad=1
  fi
  if [ "$bad" != 0 ]; then echo "FAILED: placeholder or missing secret, see above. Do not start the server." >&2; return 1; fi
  echo "settings check passed: no placeholder values"
}

[ -f "$INFRA_DIR/docker-compose.yml" ] || die "upstream not found at $INFRA_DIR (clone it first, see README)"
if [ "${1:-}" = "--check" ]; then check; exit; fi
host=${1:-}
[[ "$host" =~ ^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$ ]] || die "usage: gen-env.sh <hostname>   (lower case, for example relay.soc.example)"
admin=${ADMIN_EMAIL:-admin@$host}
# The server refuses addresses in reserved domains (seen with .local, .test, .invalid, .localhost, .arpa).
[[ ! "$admin" =~ \.(local|test|invalid|localhost|arpa)$ ]] \
  || die "the server will not accept the address $admin: set ADMIN_EMAIL=someone@a-normal-domain and run again"
cd "$INFRA_DIR"
[ ! -e .env ] || die "$INFRA_DIR/.env already exists: not overwriting it. Its secrets match your data."
head=$(git -C "$INFRA_DIR" rev-parse HEAD 2>/dev/null || echo unknown)
[ "$head" = "$UPSTREAM_COMMIT" ] || log "WARNING: upstream is at $head, the kit was tested with $UPSTREAM_COMMIT ($UPSTREAM_TAG)" warning

rnd() { openssl rand -hex "${1:-32}"; }
pgpw=$(rnd); miniopw=$(rnd); keyid=relay_cp_01
subnet=${KIT_SUBNET:-172.30.250.0/24}

# Relay signing key: private half to .env, public half to relay.toml (as upstream's installation guide).
pem=$(openssl genpkey -algorithm ed25519)
privb64=$(printf '%s\n' "$pem" | openssl base64 -A)
pubb64=$(printf '%s\n' "$pem" | openssl pkey -pubout -outform DER | tail -c 32 | openssl base64 -A)

# Start from upstream's sample so new upstream settings carry over, then set our values.
cp env.example .env.new
setvar() {  # setvar KEY VALUE: replace the (possibly commented) line, or append
  local k=$1 v=${2//\\/\\\\}; v=${v//&/\\&}; v=${v//|/\\|}
  if grep -qE "^#? ?$k=" .env.new; then sed -i -E "0,/^#? ?$k=.*/s||$k=$v|" .env.new; else echo "$k=$2" >> .env.new; fi
}
setvar DOMAIN_BASE "$host"
setvar RELAY_DOMAIN "$host"
setvar ACME_EMAIL "unused@$host"                 # no public certificate is ever requested
setvar POSTGRES_PASSWORD "$pgpw"
setvar DATABASE_URL "postgresql+psycopg://relay:$pgpw@postgres:5432/relay"
setvar MINIO_ROOT_PASSWORD "$miniopw"
setvar JWT_SECRET "$(rnd)"
setvar BOOTSTRAP_ADMIN_EMAIL "$admin"
setvar BOOTSTRAP_ADMIN_PASSWORD "$(rnd 16)"
setvar CORS_ALLOWED_ORIGINS "https://cp.$host"
setvar RELAY_PUBLIC_URL "wss://$host"
setvar CONTROL_PLANE_PUBLIC_URL "https://cp.$host"
setvar RELAY_KEY_ID "$keyid"
setvar RELAY_PRIVATE_KEY "$privb64"
setvar SERVER_NAME "SOC shared vault"
setvar GRAFANA_ADMIN_PASSWORD "$(rnd 16)"
setvar LIFECYCLE_UNSUBSCRIBE_SECRET "$(rnd)"
setvar EMAIL_FROM "noreply@$host"
setvar ARGUS_API_URL ""
cat >> .env.new <<END

# --- added by the SOC server kit ---
COMPOSE_PROJECT_NAME=soc-relay
KIT_SUBNET=$subnet
KIT_IP_RANGE=${subnet%.*}.128/25
KIT_CADDY_IP=${subnet%.*}.2
TRUSTED_PROXY_CIDRS=${subnet%.*}.2/32
# Sign-in options B and C (Casdoor), see docker-compose.override.yml:
# OAUTH_ENABLED=true
# OAUTH_PROVIDER_NAME=casdoor
# OAUTH_ISSUER_URL=https://sso.$host
# OAUTH_CLIENT_ID=
# OAUTH_CLIENT_SECRET=
# OAUTH_STATE_SECRET=$(rnd)
END

mkdir -p relay certs caddy-extra
sed -e "s|^url = .*|url = \"https://$host\"|" \
    -e "s|^key_id = .*|key_id = \"$keyid\"|" \
    -e "s|^public_key = .*|public_key = \"$pubb64\"|" \
    -e "s|^access_key = .*|access_key = \"$(sed -n 's/^MINIO_ROOT_USER=//p' .env.new)\"|" \
    -e "s|^secret_key = .*|secret_key = \"$miniopw\"|" relay/relay.toml.example > relay/relay.toml

# HTTPS from your own certificate authority: upstream's Caddyfile, with the supplied certificate
# set in every site and certificate requests to a public authority (ACME) switched off.
umask 022
# shellcheck disable=SC2016  # Caddy placeholders, not shell
{
  echo "# Generated by gen-env.sh from upstream's Caddyfile. Do not edit: edit caddy-extra/*.caddy instead."
  sed -E -e 's|^  email \{\$ACME_EMAIL\}$|  auto_https disable_certs|' \
         -e 's|^(  )import security_headers$|\1tls /certs/tls.crt /certs/tls.key\n&|' Caddyfile
  echo 'import /etc/caddy/extra/*.caddy'
} > Caddyfile.internal
sites=$(grep -cE '^[^[:space:]#(].* \{$' Caddyfile)
if [ "$sites" = 0 ] || [ "$sites" != "$(grep -c '^  tls /certs/tls.crt /certs/tls.key$' Caddyfile.internal)" ] \
   || ! grep -q '^  auto_https disable_certs$' Caddyfile.internal; then
  die "upstream's Caddyfile changed shape: the certificate lines did not all go in. Fix gen-env.sh before going on."
fi

ln -sfn "$KIT_DIR/docker-compose.override.yml" docker-compose.override.yml
mv .env.new .env
check
echo "Written: $INFRA_DIR/.env (first administrator: $(sed -n 's/^BOOTSTRAP_ADMIN_EMAIL=//p' .env), password in BOOTSTRAP_ADMIN_PASSWORD)"
echo "Next: put your certificate in $INFRA_DIR/certs/tls.crt and tls.key (names: $host and cp.$host)."
