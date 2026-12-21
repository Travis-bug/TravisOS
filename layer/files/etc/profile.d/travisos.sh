# TravisOS: when the boot menu picked a mode, start it on the first login of tty1.
# After the mode exits you land in a normal shell; run `travisos-session <mode>`
# to start it again, or `travisos-help` for the list of commands.
if [ "$(tty 2>/dev/null)" = "/dev/tty1" ] && [ -z "${TRAVISOS_STARTED:-}" ]; then
	_tos_mode="$(sed -n 's/.*travisos\.mode=\([a-z]*\).*/\1/p' /proc/cmdline)"
	case "$_tos_mode" in
		terminal|cloud|console)
			export TRAVISOS_STARTED=1
			/usr/local/bin/travisos-session "$_tos_mode"
			;;
	esac
	unset _tos_mode
fi
