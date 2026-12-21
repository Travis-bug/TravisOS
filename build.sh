#!/bin/bash
# Builds dist/travisos.iso from Debian's official netboot mini.iso.
#
#   1. download + verify mini.iso and firmware-brcm80211 from deb.debian.org
#   2. append an overlay to the installer's initrd:
#        /preseed.cfg                       answers the installer reads automatically
#        /travisos/installer/*.sh           disk picker + end-of-install hook
#        /travisos/layer/                   copied onto the new system
#        /usr/lib/firmware/brcm/bcm43xx*    Wi-Fi firmware for the MacBook Air
#   3. swap in the TravisOS boot menu, make GRUB the EFI loader (no shim)
#      for old Mac firmware, and repack with the same boot
#      records (BIOS + EFI) so a Mac can start it from USB or SD.
#
# Needs: curl git xorriso cpio gzip xz dpkg-deb mtools python3(+cairocffi for art)
set -euo pipefail
cd "$(dirname "$0")"
ROOT="$PWD"
SUITE=trixie
MIRROR=https://deb.debian.org/debian
IMAGES=$MIRROR/dists/$SUITE/main/installer-amd64/current/images
DL="$ROOT/dl"; WORK="$ROOT/build"; OUT="$ROOT/dist"
mkdir -p "$DL" "$OUT"
rm -rf "$WORK"; mkdir -p "$WORK"
say() { printf '\n==> %s\n' "$*"; }

say "downloading the Debian netboot installer"
curl -fsS "$IMAGES/SHA256SUMS" -o "$DL/SHA256SUMS"
[ -f "$DL/mini.iso" ] || curl -fsS "$IMAGES/netboot/mini.iso" -o "$DL/mini.iso"
want="$(awk '$2=="./netboot/mini.iso"{print $1}' "$DL/SHA256SUMS")"
echo "$want  $DL/mini.iso" | sha256sum -c --quiet || { rm -f "$DL/mini.iso"; echo "mini.iso checksum mismatch (re-run to re-download)"; exit 1; }

say "downloading Wi-Fi firmware (firmware-brcm80211)"
curl -fsS "$MIRROR/dists/$SUITE/non-free-firmware/binary-all/Packages.xz" | xz -d > "$DL/Packages-nff"
fw_file="$(awk '/^Package: firmware-brcm80211$/{f=1} f&&/^Filename:/{print $2; exit}' "$DL/Packages-nff")"
fw_sum="$(awk '/^Package: firmware-brcm80211$/{f=1} f&&/^SHA256:/{print $2; exit}' "$DL/Packages-nff")"
if ! { [ -f "$DL/fw.deb" ] && echo "$fw_sum  $DL/fw.deb" | sha256sum -c --quiet 2>/dev/null; }; then
	curl -fsS "$MIRROR/$fw_file" -o "$DL/fw.deb"
fi
echo "$fw_sum  $DL/fw.deb" | sha256sum -c --quiet
mkdir -p "$WORK/fw" && dpkg-deb -x "$DL/fw.deb" "$WORK/fw"

say "drawing artwork"
python3 assets/make-art.py

say "building the initrd overlay"
OV="$WORK/overlay"
mkdir -p "$OV/travisos" "$OV/usr/lib/firmware/brcm"
cp installer/preseed.cfg "$OV/preseed.cfg"
mkdir -p "$OV/travisos/installer"
cp installer/pick-disk.sh installer/late.sh "$OV/travisos/installer/"
cp -a layer "$OV/travisos/layer"
cp "$WORK"/fw/usr/lib/firmware/brcm/bcm43xx*.fw "$OV/usr/lib/firmware/brcm/"

say "adding controller profiles (libretro/retroarch-joypad-autoconfig, MIT)"
# Pinned to one commit so every build ships the same files.
RJAC_COMMIT=7826f36ef38e900ad1d78d7eb7b330f212eb9507
RJAC="$DL/joypad-autoconfig-$RJAC_COMMIT"
if [ ! -d "$RJAC/udev" ]; then
	rm -rf "$RJAC" && mkdir -p "$RJAC"
	git -C "$RJAC" init -q
	git -C "$RJAC" fetch -q --depth 1 https://github.com/libretro/retroarch-joypad-autoconfig "$RJAC_COMMIT"
	git -C "$RJAC" checkout -q FETCH_HEAD
fi
AC="$OV/travisos/layer/files/usr/local/share/travisos/autoconfig"
mkdir -p "$AC"
cp "$RJAC"/udev/*.cfg "$AC/"
cp "$RJAC/COPYING" "$AC/LICENSE"
# NB: paths go under usr/lib, never lib/ — in the installer, /lib is a symlink
# and a cpio "lib" directory entry would replace it and break the installer.
find "$OV" -name '*.sh' -exec chmod 755 {} +
(cd "$OV" && find . -mindepth 1 | LC_ALL=C sort | cpio -o -H newc -R 0:0 --quiet | gzip -9) > "$WORK/overlay.cpio.gz"

say "assembling the new initrd"
mkdir -p "$WORK/iso"
xorriso -osirrox on -indev "$DL/mini.iso" -extract /initrd.gz "$WORK/iso/initrd.gz" >/dev/null 2>&1
chmod u+w "$WORK/iso/initrd.gz"
cat "$WORK/overlay.cpio.gz" >> "$WORK/iso/initrd.gz"
echo "TravisOS installer (Debian GNU/Linux 13 trixie, amd64 netboot) $(date -u +%Y%m%d)" > "$WORK/iso/info"

say "making the EFI boot image start GRUB directly (no shim)"
# Macs have no Secure Boot, and some 2010-era Mac firmware hangs in shim.
# Debian's GRUB (grubx64.efi) becomes the default EFI loader BOOTX64.EFI.
xorriso -osirrox on -indev "$DL/mini.iso" -extract /boot/grub/efi.img "$WORK/efi.img" >/dev/null 2>&1
chmod u+w "$WORK/efi.img"
mdel -i "$WORK/efi.img" ::/efi/boot/bootx64.efi
mren -i "$WORK/efi.img" ::/efi/boot/grubx64.efi ::/efi/boot/bootx64.efi
mtype -i "$WORK/efi.img" ::/efi/debian/grub.cfg > "$WORK/efi-grub.cfg"
mcopy -i "$WORK/efi.img" "$WORK/efi-grub.cfg" ::/efi/boot/grub.cfg

say "repacking travisos.iso (keeping BIOS + EFI boot records)"
rm -f "$OUT/travisos.iso"
xorriso -indev "$DL/mini.iso" -outdev "$OUT/travisos.iso" \
	-boot_image any replay \
	-volid TRAVISOS \
	-map "$WORK/efi.img" /boot/grub/efi.img \
	-append_partition 3 0x01 "$WORK/efi.img" \
	-map "$WORK/iso/initrd.gz" /initrd.gz \
	-map installer/grub.cfg /boot/grub/grub.cfg \
	-map installer/txt.cfg /txt.cfg \
	-map "$WORK/iso/info" /.disk/info \
	-commit_eject none >/dev/null 2>&1
(cd "$OUT" && sha256sum travisos.iso > travisos.iso.sha256)

size=$(stat -c %s "$OUT/travisos.iso")
say "done: dist/travisos.iso ($((size / 1024 / 1024)) MiB)"
[ "$size" -lt 900000000 ] || { echo "WARNING: too big for a 1 GB SD card"; exit 1; }
