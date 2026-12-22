# TravisOS: when the boot menu picked a mode, start it on the first login of tty1.
# After the mode exits you land in a normal shell; run `travisos-session <mode>`
# to start it again, or `travisos-help` for the list of commands.
if [ "$(tty 2>/dev/null)" = "/dev/tty1" ] && [ -z "${TRAVISOS_STARTED:-}" ]; then
	_tos_mode="$(sed -n 's/.*travisos\.mode=\([a-z]*\).*/\1/p' /proc/cmdline)"
	# travisos-session asked for another mode: use it once
	_tos_next="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/travisos-next"
	if [ -r "$_tos_next" ]; then
		_tos_mode="$(cat "$_tos_next")"
		rm -f "$_tos_next"
	fi
	case "$_tos_mode" in
		terminal|cloud|console)
			export TRAVISOS_STARTED=1
			TRAVISOS_FRESH=1 /usr/local/bin/travisos-session "$_tos_mode"
			;;
	esac
	unset _tos_mode _tos_next
fi
