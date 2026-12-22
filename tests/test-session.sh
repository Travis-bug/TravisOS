#!/bin/sh
# travisos-session: a mode typed by hand (tmux, SSH, or after another mode)
# must go through a fresh console login; only that login may start X.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
S="$ROOT/layer/files/usr/local/bin/travisos-session"
T="$(mktemp -d)"; trap 'rm -r "$T"' EXIT
mkdir "$T/bin" "$T/run"
stub() { printf '#!/bin/sh\n%s\n' "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
stub nmcli 'echo connected'
stub startx "echo \"startx \$1\" >> '$T/calls'"
stub systemctl "cat '$T/getty'"
stub loginctl "case \$1 in show-seat) echo 7 ;; *) echo \"loginctl \$*\" >> '$T/calls' ;; esac"
stub id "cat '$T/uid'"
fail=0
run() { # run <mode> [VAR=value]
	: > "$T/calls"; rm -f "$T/run/travisos-next"; m="$1"; shift
	env "$@" PATH="$T/bin:$PATH" XDG_RUNTIME_DIR="$T/run" bash "$S" "$m" > "$T/out" 2>&1
	rc=$?; calls="$(cat "$T/calls")"; next="$(cat "$T/run/travisos-next" 2>/dev/null)"
}
ok() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: wanted '$3', got '$2'"; cat "$T/out"; fail=1; fi; }
echo 1000 > "$T/uid"; echo 'ExecStart=agetty --autologin me' > "$T/getty"
run cloud TRAVISOS_FRESH=1; ok "fresh login starts cloud" "$calls|$next" "startx /usr/local/lib/travisos/cloud-xsession|"
run console TRAVISOS_FRESH=1; ok "fresh login starts console" "$calls|$next" "startx /usr/local/lib/travisos/console-xsession|"
run cloud A=1; ok "typed cloud goes through a new login" "$calls|$next" "loginctl terminate-session 7|cloud"
run console TMUX=x; ok "typed console inside tmux too" "$calls|$next" "loginctl terminate-session 7|console"
run terminal A=1; ok "typed terminal goes through a new login" "$calls|$next" "loginctl terminate-session 7|terminal"
stub tmux "echo tmux >> '$T/calls'"
run terminal TRAVISOS_FRESH=1; ok "terminal falls back to the text screen" "$calls" "startx /usr/local/lib/travisos/terminal-xsession
tmux"
stub startx "echo \"startx \$1\" >> '$T/calls'; echo \"\$TRAVISOS_X_ID\" > '$T/run/travisos-x-ok'"
run terminal TRAVISOS_FRESH=1; ok "terminal window: nothing more after it closes" "$calls" "startx /usr/local/lib/travisos/terminal-xsession"
echo 'ExecStart=agetty tty1' > "$T/getty"
run cloud A=1; ok "no autologin: login is left alone" "$calls|$next|$rc" "||1"
echo 0 > "$T/uid"
run cloud TRAVISOS_FRESH=1; ok "refuses sudo" "$calls|$rc" "|1"
exit $fail
