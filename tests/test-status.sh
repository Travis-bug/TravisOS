#!/bin/sh
# travisos-status / tmux-status against a fake /sys holding readings taken
# from the real MacBookAir3,2 (worn battery, full, plugged in).
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BAR="$ROOT/layer/files/usr/local/lib/travisos/tmux-status"
STATUS="$ROOT/layer/files/usr/local/bin/travisos-status"
T="$(mktemp -d)"; trap 'rm -r "$T"' EXIT
B="$T/class/power_supply/BAT0"; H="$T/class/hwmon"
mkdir -p "$B" "$H/hwmon0" "$H/hwmon1"
fail=0
check() { # check <name> <expected text> <output>
	case "$3" in *"$2"*) echo "ok   $1" ;; *) echo "FAIL $1: wanted '$2' in: $3"; fail=1 ;; esac
}
echo 40 > "$B/capacity"; echo Full > "$B/status"
echo 2611000 > "$B/charge_full"; echo 2625000 > "$B/charge_now"
check "worn battery, full -> 100%" "bat 100% " "$(TRAVISOS_SYS="$T" sh "$BAR" 2>/dev/null)"
echo 1305500 > "$B/charge_now"; echo Discharging > "$B/status"
check "half of today's capacity -> 50%" "bat 50% " "$(TRAVISOS_SYS="$T" sh "$BAR" 2>/dev/null)"
echo Charging > "$B/status"
check "charging shows +" "bat 50%+" "$(TRAVISOS_SYS="$T" sh "$BAR" 2>/dev/null)"
echo 0 > "$B/charge_full"
check "bad full value falls back to capacity" "bat 40%+" "$(TRAVISOS_SYS="$T" sh "$BAR" 2>/dev/null)"
echo BAT0 > "$H/hwmon0/name"; echo 31200 > "$H/hwmon0/temp1_input"
echo coretemp > "$H/hwmon1/name"; echo 53000 > "$H/hwmon1/temp2_input"; echo 55000 > "$H/hwmon1/temp3_input"
check "cpu temp is the hottest core, not the battery" "55°C" "$(TRAVISOS_SYS="$T" sh "$STATUS" 2>/dev/null)"
exit $fail
