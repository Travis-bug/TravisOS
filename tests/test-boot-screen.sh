#!/bin/sh
# Boot menu options per mode, and travisos-screen with a stand-in xrandr.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; T="$(mktemp -d)"; trap 'rm -r "$T"' EXIT
fail=0
ok() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: wanted '$3', got '$2'"; fail=1; fi; }
GRUB_DEVICE_UUID=abc GRUB_CMDLINE_LINUX_DEFAULT=quiet sh "$ROOT/layer/files/etc/grub.d/09_travisos" > "$T/cfg"
line() { grep "travisos.mode=$1" "$T/cfg" | sed 's/^[[:space:]]*//'; }
base="linux /vmlinuz root=UUID=abc ro  quiet travisos.mode="
ok "terminal keeps deep sleep" "$(line terminal)" "${base}terminal"
ok "cloud: fast clock" "$(line cloud)" "${base}cloud intel_idle.max_cstate=1 processor.max_cstate=1"
ok "console: fast clock" "$(line console)" "${base}console intel_idle.max_cstate=1 processor.max_cstate=1"
if command -v grub-script-check >/dev/null; then grub-script-check "$T/cfg"; ok "boot menu syntax" "$?" 0; fi
mkdir "$T/bin"; cat > "$T/bin/xrandr" <<EOX
#!/bin/sh
[ "\$1" = --query ] && { cat "$T/query"; exit; }
echo "\$*" >> "$T/calls"
EOX
chmod +x "$T/bin/xrandr"
run() { : > "$T/calls"; PATH="$T/bin:$PATH" sh "$ROOT/layer/files/usr/local/bin/travisos-screen" "$1" >/dev/null 2>&1; echo "$? $(tail -n1 "$T/calls")"; }
printf '%s\n' 'eDP-1 connected primary 1440x900+0+0 286mm x 179mm' '   1440x900 59.84*+' '   1280x720 60.00' 'DP-1 disconnected' > "$T/query"
ok "built-in screen to 720p" "$(run 720)" "0 --output eDP-1 --mode 1280x720"
ok "back to full" "$(run full)" "0 --output eDP-1 --auto"
printf '%s\n' 'eDP-1 connected (normal)' '   1280x720 60.00' 'DP-1 connected primary 1920x1080+0+0' '   1920x1080 60.00*+' '   1280x720 60.00' > "$T/query"
ok "with a TV, the TV changes" "$(run 720)" "0 --output DP-1 --mode 1280x720"
printf '%s\n' 'eDP-1 connected (normal)' '   1280x720 60.00' 'DP-1 connected primary 1920x1080+0+0' '   1920x1080 60.00*+' > "$T/query"
ok "a TV without 720p is left alone" "$(run 720)" "1 "
ok "wrong word" "$(run big)" "2 "
exit $fail
