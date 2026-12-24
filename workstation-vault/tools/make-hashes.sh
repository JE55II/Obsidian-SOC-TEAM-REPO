#!/bin/sh
# Write the SHA-256 of every file that decides what code runs in this vault.
#
#   tools/make-hashes.sh                 writes RELEASE-SHA256SUMS in the repository
#   tools/make-hashes.sh VAULT -         prints the list for VAULT (used by verify-hashes.sh)
#
# Covered: .obsidian/plugins/, .obsidian/*.json, .obsidian/snippets/, Obsidian-Templates/
#
# Left out, because a healthy workstation changes them:
#   .obsidian/workspace*.json, workspaces.json  window layout, rewritten on every start
#   .obsidian/graph.json                        graph view position, rewritten on use
#   .obsidian/types.json                        rewritten when a note uses a new property
#   .obsidian/appearance.json                   personal theme and font size (Ctrl + scroll)
#   .obsidian/hotkeys.json                      personal shortcuts
#   .obsidian/plugins/*/data.json               per-user settings and data: time tracker
#       entries and customer names, dashboard counters, file colours. Omnisearch rewrites
#       its file on every start.
#   .DS_Store, Thumbs.db, desktop.ini           created by the operating system
# Kept although they are data.json, because they hold the switches that let notes
# run JavaScript: dataview/data.json and templater-obsidian/data.json.
#
# shortcut: plugin settings other than Dataview and Templater are not checked
# (for example the Omnisearch local HTTP API switch); check them by hand, or add
# the file to the "keep" line below once it is known to stay stable.
set -eu

vault=${1:-$(dirname "$0")/..}
out=${2:-RELEASE-SHA256SUMS}
cd "$vault"
[ "$out" = - ] || exec > "$out"

{
	# "! -type d" and not "-type f": a symbolic link to a plugin file must be listed too
	find .obsidian/plugins .obsidian/snippets Obsidian-Templates ! -type d 2>/dev/null || true
	for f in .obsidian/*.json; do [ -e "$f" ] && echo "$f"; done
} | LC_ALL=C sort | while IFS= read -r f; do
	case $f in
		.obsidian/plugins/dataview/data.json | .obsidian/plugins/templater-obsidian/data.json) ;; # keep
		.obsidian/plugins/*/data.json) continue ;;
		.obsidian/workspace*.json | .obsidian/graph.json | .obsidian/types.json) continue ;;
		.obsidian/appearance.json | .obsidian/hotkeys.json) continue ;;
		*/.DS_Store | */Thumbs.db | */desktop.ini) continue ;;
	esac
	# same "hash  path" line on every platform (some builds print "hash *path")
	sha256sum "$f" | sed 's/^\([0-9a-f]*\) [ *]/\1  /'
done
