#!/bin/bash
# Add a list of users to one shared folder ("restricted" mode: one shared folder per customer or
# customer group). Run by the folder's owner (the team lead) or an administrator, from any
# machine that reaches the server.
#   add-members.sh <https://cp.hostname> --list                         your shared folders and their ids
#   add-members.sh <https://cp.hostname> <share-id> <editor|viewer> <file>   one email per line
# Sign-in: asks for email, password and two-factor code (or RELAY_EMAIL / RELAY_PASSWORD / RELAY_TOKEN).
# CACERT=/path/to/internal-ca.crt if the workstation does not trust your authority yet.
# The server accepts 30 additions per minute from one address: the script adds one every
# 2.2 seconds and waits a minute if it is still told to slow down.
. "$(dirname "$0")/common.sh"
cp=${1:?usage: add-members.sh <https://cp.hostname> --list | <share-id> <editor|viewer> <file>}
cp=${cp%/}
token=${RELAY_TOKEN:-$(api_login "$cp")}

if [ "${2:-}" = "--list" ]; then
  # One line per shared folder: id, then path.
  api GET "$cp/v1/shares" "$token" | sed '$d' | grep -o '"id":"[^"]*","kind":"[^"]*","path":"[^"]*"' \
    | sed 's/"id":"\([^"]*\)".*"path":"\([^"]*\)"/\1  \2/'
  exit
fi
share=${2:?share id missing}; role=${3:?role missing}; file=${4:?file missing}
[[ "$role" =~ ^(editor|viewer)$ ]] || die "role must be editor or viewer"
[ -r "$file" ] || die "cannot read $file"

added=0; failed=0
while IFS= read -r email || [ -n "$email" ]; do
  email=${email%%#*}; email=${email//[[:space:]]/}
  [ -n "$email" ] || continue
  uid=$(api GET "$cp/v1/users/search?email=$email" "$token" | jget id)
  if [ -z "$uid" ]; then echo "FAILED  $email: no such account"; failed=$((failed+1)); continue; fi
  for try in 1 2; do
    out=$(api POST "$cp/v1/shares/$share/members" "$token" "{\"user_id\":\"$uid\",\"role\":\"$role\"}")
    code=${out##*$'\n'}
    if [ "$code" != 429 ] || [ "$try" = 2 ]; then break; fi
    echo "server says slow down: waiting 61 seconds"; sleep 61
  done
  case $code in
    201) echo "added   $email ($role)"; added=$((added+1)) ;;
    *)   echo "FAILED  $email: HTTP $code $(echo "$out" | sed '$d' | cut -c1-200)"; failed=$((failed+1)) ;;
  esac
  sleep "${ADD_DELAY:-2.2}"
done < "$file"
echo "done: $added added, $failed failed"
[ "$failed" = 0 ]
