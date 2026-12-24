#!/bin/bash
# Turn on two-factor sign-in for one account (the server's web pages have no screen for it).
# Run by the account's owner.   enable-2fa.sh <https://cp.hostname>
# CACERT=/path/to/internal-ca.crt if the workstation does not trust your authority yet.
. "$(dirname "$0")/common.sh"
cp=${1:?usage: enable-2fa.sh <https://cp.hostname>}; cp=${cp%/}
token=$(api_login "$cp")
out=$(api POST "$cp/v1/auth/2fa/enable" "$token")
[ "${out##*$'\n'}" = 200 ] || die "could not start two-factor setup: $(echo "$out" | tr '\n' ' ' | cut -c1-200)"
echo "Add this to your authenticator app:"
echo "  $(echo "$out" | jget uri)"
echo "Backup codes, each works once. Store them safely:"
echo "$out" | grep -o '"backup_codes":\[[^]]*\]' | sed 's/^[^[]*//' | tr -d '[]"' | tr ',' '\n' | sed 's/^/  /'
code=${RELAY_TOTP_CONFIRM:-}
if [ -z "$code" ]; then read -r -p "Code shown by the app now: " code </dev/tty; fi
out=$(api POST "$cp/v1/auth/2fa/verify" "$token" "{\"code\":\"$code\"}")
[ "${out##*$'\n'}" = 200 ] || die "code refused, two-factor is NOT on: $(echo "$out" | tr '\n' ' ' | cut -c1-200)"
echo "Two-factor sign-in is on."
