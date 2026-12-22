#!/bin/sh
# Update check: only commits signed with the right key are offered or installed.
# Uses throw-away keys and repos. Needs git, gpg, gpgv and the update-* scripts
# in /usr/local/lib/travisos.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
L=/usr/local/lib/travisos
T="$(mktemp -d)"
trap 'gpgconf --homedir "$T/me" --kill all; gpgconf --homedir "$T/other" --kill all; rm -r "$T"' EXIT
fail=0
ok() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: wanted '$3', got '$2'"; fail=1; fi; }
mkdir -m700 "$T/me" "$T/other" "$T/etc" "$T/state"
for k in me other; do
	gpg --homedir "$T/$k" --batch --quiet --passphrase '' --quick-gen-key "Travis <t@example.com>" ed25519 sign never 2>/dev/null
done
fpr() { gpg --homedir "$T/$1" --list-keys --with-colons 2>/dev/null | awk -F: '/^fpr/{print $10; exit}'; }
fpr me > "$T/etc/fingerprint"
export TRAVISOS_ETC="$T/etc" TRAVISOS_STATE="$T/state" TRAVISOS_REPO="$T/hub" GIT_CONFIG_GLOBAL=/dev/null
export GIT_AUTHOR_NAME=Travis GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=Travis GIT_COMMITTER_EMAIL=t@example.com

git init -q -b main "$T/work"; git init -q --bare -b main "$T/hub"
g() { git -C "$T/work" "$@"; }
g remote add origin "$T/hub"
mkdir "$T/work/layer"; printf 'echo ran >> "%s/ran"\n' "$T" > "$T/work/layer/install.sh"
g add -A; g commit -q -m "feat: first"
VB="chore: verified by Travis

Verified-by: Travis"
sign() { GNUPGHOME="$T/$1" g -c gpg.format=openpgp commit -q --allow-empty -S"$(fpr "$1")" -m "$2"; g rev-parse HEAD; }
find_() { g push -q -f origin main; "$L/update-fetch" "$T/src" || echo fetch-failed; "$L/update-find" "$T/src"; echo "rc=$?"; }
apply() { : > "$T/ran"; sh "$ROOT/layer/files/usr/local/sbin/travisos-apply-update" "$1" >"$T/out" 2>&1; echo "rc=$? ran=$(grep -c ran "$T/ran")"; }

ok "no key on the Mac: nothing can be offered" "$(find_)" "rc=2"
gpg --homedir "$T/me" --export > "$T/etc/travis.gpg"
ok "unsigned commits are not offered" "$(find_)" "rc=0"
g commit -q --allow-empty -m "$VB"; fake="$(g rev-parse HEAD)"
ok "the words alone don't count" "$(find_)" "rc=0"
wrong="$(sign other "$VB")"
ok "same name, someone else's key" "$(find_)" "rc=0"
quiet="$(sign me "feat: signed, but not marked as approved")"
ok "his signature without the approval line" "$(find_)" "rc=0"
ok "install refuses the fake" "$(apply "$fake")" "rc=1 ran=0"
ok "install refuses the wrong key" "$(apply "$wrong")" "rc=1 ran=0"
ok "install refuses the unmarked one" "$(apply "$quiet")" "rc=1 ran=0"
good="$(sign me "$VB")"
ok "approved commit is offered" "$(find_)" "$good
rc=0"
ok "approved commit installs" "$(apply "$good") $(cat "$T/state/installed")" "rc=0 ran=1 $good"
ok "no second offer once installed" "$(find_)" "rc=0"
echo 'echo evil' >> "$T/work/layer/install.sh"; g commit -q -am "feat: sneaky change"; evil="$(g rev-parse HEAD)"
ok "later unapproved change is not offered" "$(find_)" "rc=0"
ok "install refuses the unapproved change" "$(apply "$evil")" "rc=1 ran=0"
# copy the good signature onto a commit with other contents
tree="$(g rev-parse 'HEAD^{tree}')"
forged="$(g cat-file commit "$good" | sed "s/^tree .*/tree $tree/" | g hash-object -t commit -w --stdin)"
"$L/update-verify" "$T/work" "$good"; ok "the real one passes" "$?" 0
"$L/update-verify" "$T/work" "$forged"; ok "a copied signature on other code is refused" "$?" 1
g update-ref refs/heads/main "$forged"
ok "rewritten history on GitHub is not downloaded" "$(find_)" "fetch-failed
rc=0"
g update-ref refs/heads/main "$evil"; g reset -q --hard
newer="$(sign me "$VB")"; find_ >/dev/null
ok "next approval is offered" "$("$L/update-find" "$T/src")" "$newer"
ok "next approval installs" "$(apply "$newer")" "rc=0 ran=1"
ok "going back to an older version is refused" "$(apply "$good")" "rc=1 ran=0"
ok "nonsense instead of a commit is refused" "$(apply '--help')" "rc=1 ran=0"
exit $fail
