#!/bin/sh
# copy-files.sh must never hand system folders to the user who cloned the
# repo, and must repair a system where that already happened. Needs root.
set -eu
[ "$(id -u)" = 0 ] || { echo "run as root"; exit 2; }
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fail=0
ok() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: wanted '$3', got '$2'"; fail=1; fi; }

# source like a user's git clone: uid 1000, group-writable
cp -r "$ROOT/layer/files" "$T/src"; chown -R 1000:1000 "$T/src"; chmod -R g+w "$T/src"
# target already damaged by the old "cp -a", plus a file that isn't ours
mkdir -p "$T/dest/etc/default" "$T/dest/usr/local/bin"
echo keep > "$T/dest/etc/shadow"; chmod 640 "$T/dest/etc/shadow"
chown 1000:1000 "$T/dest" "$T/dest/etc" "$T/dest/usr"; chmod 775 "$T/dest" "$T/dest/etc"

sh "$ROOT/layer/copy-files.sh" "$T/src" "$T/dest"

ok "nothing left owned by the user" "$(find "$T/dest" ! -user root -o ! -group root | wc -l)" 0
ok "nothing writable by group or others" "$(find "$T/dest" -perm /022 | wc -l)" 0
ok "target root is 755" "$(stat -c %a "$T/dest")" 755
ok "unrelated file untouched" "$(cat "$T/dest/etc/shadow") $(stat -c %a "$T/dest/etc/shadow")" "keep 640"
ok "all files copied" "$(diff -r "$T/src" "$T/dest" | grep -vc ': shadow$')" 0
exit $fail
