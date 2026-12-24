#!/bin/bash
# PILOT ONLY: a throwaway certificate authority and a server certificate, when your real internal
# authority is not available yet. For production, put the certificate (with its chain) and key from
# your own authority in <infra>/certs/tls.crt and tls.key instead.
#   make-test-ca.sh <hostname>
# Then install certs/test-ca.crt as a trusted authority on the pilot workstations.
. "$(dirname "$0")/common.sh"
host=${1:?usage: make-test-ca.sh <hostname>}
umask 077
mkdir -p "$INFRA_DIR/certs" && cd "$INFRA_DIR/certs"
[ ! -e tls.key ] || die "certs/tls.key already exists: not overwriting it"
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 90 \
  -subj "/CN=SOC vault PILOT test CA (not for production)" -keyout test-ca.key -out test-ca.crt 2>/dev/null
openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -subj "/CN=$host" -keyout tls.key -out tls.csr 2>/dev/null
openssl x509 -req -in tls.csr -CA test-ca.crt -CAkey test-ca.key -CAcreateserial -days 90 -out tls.crt \
  -extfile <(printf 'subjectAltName=DNS:%s,DNS:cp.%s,DNS:sso.%s\nextendedKeyUsage=serverAuth' "$host" "$host" "$host") 2>/dev/null
rm -f tls.csr test-ca.srl test-ca.key   # the test authority can sign nothing else afterwards
chmod 644 tls.crt test-ca.crt
echo "Test certificate for $host, cp.$host, sso.$host (90 days) in $INFRA_DIR/certs. Authority to trust: test-ca.crt"
