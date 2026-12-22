#!/bin/sh
# Copy the TravisOS files onto the system: copy-files.sh <files dir> <target root>
# Everything lands owned by root and writable only by root, whoever owns the
# source. The repo is cloned by a normal user, and a plain "cp -a" passed that
# ownership on to / and /etc. The folders it touches are all root:root 755 on
# Debian, so running this also repairs a system where that already happened.
set -e
src="$1"; dest="$2"
if [ ! -d "$src" ] || [ ! -d "$dest" ]; then
	echo "usage: copy-files.sh <files dir> <target root>" >&2
	exit 2
fi
arch="$(mktemp)"
trap 'rm -f "$arch"' EXIT
tar -C "$src" --owner=root:0 --group=root:0 --mode='u=rwX,go=rX' -cf "$arch" .
tar -C "$dest" --same-owner -xpf "$arch"
