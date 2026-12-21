#!/bin/sh
# shellcheck disable=SC1091,SC2016
# TravisOS — decides which disk the installer may partition.
# Runs inside the Debian installer as partman/early_command (busybox sh).
#
# Two layouts, chosen by the boot menu entry (kernel arg travisos.layout=):
#   erase       -> wipe the internal SSD: EFI + / (ext4) + 1 GiB swap
#   keep-macos  -> only use FREE space (shrink macOS first in Disk Utility):
#                  / (ext4) + 1 GiB swap; Apple's existing EFI partition is reused
#
# Safety: the target disk must be internal and non-removable. The SD reader on
# a MacBook Air is USB-attached, so the installer card can never be picked.
#
# Test hooks (used by tests/test-pick-disk.sh, ignored in the installer):
#   TRAVISOS_SYS     fake /sys/block directory
#   TRAVISOS_CMDLINE fake /proc/cmdline file
#   TRAVISOS_DRYRUN  print debconf answers instead of setting them

SYS="${TRAVISOS_SYS:-/sys/block}"
CMDLINE="${TRAVISOS_CMDLINE:-/proc/cmdline}"

if [ -n "$TRAVISOS_DRYRUN" ]; then
	answer() { echo "$1=$2"; }
else
	. /usr/share/debconf/confmodule
	answer() { db_set "$1" "$2"; db_fset "$1" seen true; }
fi
say() { if [ -n "$TRAVISOS_DRYRUN" ]; then echo "log: $*"; else logger -t travisos "$*"; fi; }

layout=erase
grep -q 'travisos.layout=keep-macos' "$CMDLINE" && layout=keep-macos

# First internal, non-removable, non-USB disk (SATA sdX or NVMe).
pick_internal_disk() {
	for d in "$SYS"/sd* "$SYS"/nvme*n*; do
		[ -e "$d" ] || continue
		[ "$(cat "$d/removable" 2>/dev/null)" = "0" ] || continue
		# real sysfs paths look like .../0000:00:04.0/usb1/1-2/... for USB devices
		case "$(readlink -f "$d")" in */usb[0-9]*/*) continue ;; esac
		echo "/dev/${d##*/}"
		return 0
	done
	return 1
}

ROOT_PART='8000 10000 -1 ext4 $primary{ } method{ format } format{ } use_filesystem{ } filesystem{ ext4 } mountpoint{ / } options/noatime{ noatime } .'
SWAP_PART='1024 1024 1024 linux-swap method{ swap } format{ } .'
EFI_PART='538 538 1075 free $iflabel{ gpt } $reusemethod{ } method{ efi } format{ } .'

if [ "$layout" = "erase" ]; then
	if disk="$(pick_internal_disk)"; then
		say "layout=erase, target disk $disk"
		answer partman-auto/disk "$disk"
		answer partman-auto/init_automatically_partition some_device
		answer partman-auto/expert_recipe "travis-erase :: $EFI_PART $ROOT_PART $SWAP_PART"
	else
		# No safe guess: leave the disk question for the person to answer.
		say "layout=erase, no internal disk found; installer will ask"
		answer partman-auto/expert_recipe "travis-erase :: $EFI_PART $ROOT_PART $SWAP_PART"
	fi
else
	say "layout=keep-macos, using the biggest free space only"
	answer partman-auto/init_automatically_partition biggest_free
	answer partman-auto/expert_recipe "travis-keep :: $ROOT_PART $SWAP_PART"
fi

mkdir -p /var/lib/travisos 2>/dev/null && echo "$layout" > /var/lib/travisos/layout 2>/dev/null
exit 0
