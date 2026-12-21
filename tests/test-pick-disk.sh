#!/bin/sh
# Unit tests for installer/pick-disk.sh using a fake /sys/block tree.
# Run: sh tests/test-pick-disk.sh
set -u
HERE="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$HERE/installer/pick-disk.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
pass=0 fail=0

# mkdisk <case> <name> <removable 0|1> <bus usb|ata>
mkdisk() {
	if [ "$4" = usb ]; then
		dev="$T/$1/devices/pci0000:00/0000:00:04.0/usb1/1-2/1-2:1.0/host6/target6:0:0/6:0:0:0/block/$2"
	else
		dev="$T/$1/devices/pci0000:00/0000:00:0b.0/ata1/host0/target0:0:0/0:0:0:0/block/$2"
	fi
	mkdir -p "$dev" "$T/$1/block"
	echo "$3" > "$dev/removable"
	ln -s "$dev" "$T/$1/block/$2"
}

# run_case <name> <cmdline> <expected substring> [must-not-contain]
run_case() {
	echo "$2" > "$T/$1/cmdline"
	out="$(TRAVISOS_SYS="$T/$1/block" TRAVISOS_CMDLINE="$T/$1/cmdline" TRAVISOS_DRYRUN=1 sh "$SCRIPT")"
	ok=1
	echo "$out" | grep -qF -- "$3" || ok=0
	if [ $# -ge 4 ] && echo "$out" | grep -qF -- "$4"; then ok=0; fi
	if [ $ok = 1 ]; then pass=$((pass + 1)); echo "PASS $1"; else
		fail=$((fail + 1)); echo "FAIL $1"; echo "$out" | sed 's/^/    /'; fi
}

mkdisk internal-first sda 0 ata;  mkdisk internal-first sdb 1 usb
run_case internal-first "quiet travisos.layout=erase" "partman-auto/disk=/dev/sda" "/dev/sdb"

mkdisk sd-card-first sda 1 usb;   mkdisk sd-card-first sdb 0 ata
run_case sd-card-first "travisos.layout=erase" "partman-auto/disk=/dev/sdb" "/dev/sda"

# Some USB card readers claim removable=0; the USB path must still exclude them.
mkdisk usb-says-fixed sda 0 usb;  mkdisk usb-says-fixed sdb 0 ata
run_case usb-says-fixed "travisos.layout=erase" "partman-auto/disk=/dev/sdb" "/dev/sda"

mkdisk only-usb sda 1 usb
run_case only-usb "travisos.layout=erase" "no internal disk found" "partman-auto/disk="

mkdisk keep sda 0 ata;            mkdisk keep sdb 1 usb
run_case keep "travisos.layout=keep-macos" "init_automatically_partition=biggest_free" "partman-auto/disk="
mkdisk keep-no-efi sda 0 ata
run_case keep-no-efi "travisos.layout=keep-macos" "travis-keep ::" "method{ efi }"

mkdisk default-is-erase sda 0 ata
run_case default-is-erase "quiet" "partman-auto/disk=/dev/sda"

echo "passed=$pass failed=$fail"
[ "$fail" = 0 ]
