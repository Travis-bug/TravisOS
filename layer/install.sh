#!/bin/bash
# TravisOS layer installer — turns a fresh Debian 13 into TravisOS.
# Runs inside the new system at the end of the install (installer/late.sh),
# and is safe to re-run later:  sudo bash /opt/travisos/install.sh
set -u
LAYER="$(cd "$(dirname "$0")" && pwd)"
log() { echo "[travisos] $*"; }
export DEBIAN_FRONTEND=noninteractive

# ---------- 1. who is the main user (first account, uid 1000) ----------
USER_NAME="$(getent passwd 1000 | cut -d: -f1)"
if [ -z "$USER_NAME" ]; then log "no uid-1000 user found; autologin modes will be disabled"; fi
mkdir -p /etc/travisos
[ -n "$USER_NAME" ] && echo "$USER_NAME" > /etc/travisos/user

# ---------- 2. packages (one bad package must not sink the rest) ----------
PKGS=(
	# hardware: Wi-Fi firmware, fan control, compressed RAM, brightness
	firmware-brcm80211 mbpfan zram-tools brightnessctl
	# terminal mode
	tmux htop git curl nano build-essential python3 console-setup
	# ...in a window, so the trackpad works; xclip shares copied text
	xterm xclip
	# update check: git, signature check, on-screen notice while playing
	gpgv xosd-bin xfonts-75dpi
	# cloud mode: tiny X session + browser + sound
	xserver-xorg-core xserver-xorg-video-nouveau xserver-xorg-input-libinput
	xinit openbox chromium chromium-sandbox unclutter x11-xserver-utils
	pipewire-pulse wireplumber dbus-user-session fonts-dejavu-core fonts-liberation2
	# console mode: RetroArch + emulators (NES, SNES, Game Boy/Color/Advance, Genesis)
	retroarch retroarch-assets libretro-core-info libretro-nestopia libretro-snes9x
	libretro-gambatte libretro-mgba libretro-genesisplusgx
	# TV output: switch sound to HDMI/DisplayPort
	pulseaudio-utils
	# boot menu theme
	grub-common
)
# The Debian installer comments out security updates when it can't reach
# security.debian.org at that moment (happened on the real Air). Undo that.
if [ -f /etc/apt/sources.list ]; then
	sed -i 's/^#[[:space:]]*\(deb\(-src\)\? .*security\.debian\.org\)/\1/' /etc/apt/sources.list
fi
apt-get update
if ! apt-get install -y --no-install-recommends "${PKGS[@]}"; then
	log "bulk install failed; retrying one package at a time"
	for p in "${PKGS[@]}"; do
		apt-get install -y --no-install-recommends "$p" || log "SKIPPED package: $p"
	done
fi

# ---------- 3. files: configs, commands, art ----------
sh "$LAYER/copy-files.sh" "$LAYER/files" /
chmod 755 /usr/local/bin/travisos-* /usr/local/sbin/travisos-* /usr/local/lib/travisos/* \
	/etc/systemd/system-generators/travisos-mode /etc/grub.d/09_travisos

# ---------- 4. hardware tuning for the MacBookAir3,2 ----------
# zram: compressed swap in RAM (zstd, up to 60% of 2 GB), tried before disk swap
cat > /etc/default/zramswap <<'EOF'
ALGO=zstd
PERCENT=60
PRIORITY=100
EOF
systemctl enable zramswap.service mbpfan.service fstrim.timer 2>/dev/null || true
# ModemManager has nothing to manage on this Mac; free its RAM
systemctl disable ModemManager.service 2>/dev/null || true

# console font that is readable on the 1440x900 screen
if [ -f /etc/default/console-setup ]; then
	sed -i 's/^FONTFACE=.*/FONTFACE="Terminus"/; s/^FONTSIZE=.*/FONTSIZE="12x24"/' /etc/default/console-setup
fi

# nano: click to move the cursor
if [ -f /etc/nanorc ] && ! grep -q '^set mouse' /etc/nanorc; then
	echo 'set mouse' >> /etc/nanorc
fi

# ---------- 5. user groups (brightness, sound, Wi-Fi without sudo) ----------
if [ -n "$USER_NAME" ]; then
	for g in sudo video audio input netdev; do
		getent group "$g" >/dev/null && usermod -aG "$g" "$USER_NAME"
	done
fi

# ---------- 6. boot menu: theme font + TravisOS mode entries ----------
THEME=/boot/grub/themes/travisos
mkdir -p "$THEME"
cp -a /usr/local/share/travisos/grub-theme/. "$THEME/"
for size in 16 24; do
	grub-mkfont -s "$size" -o "$THEME/dejavu-$size.pf2" \
		/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf || log "grub-mkfont $size failed"
done
update-grub || log "update-grub failed"

# ---------- 7. update check: every 20 minutes while someone is logged in ----------
systemctl --global enable travisos-update-check.timer 2>/dev/null || log "update timer not enabled"
# remember which commit this is, so the check knows what is new
mkdir -p /var/lib/travisos
if commit="$(git -c safe.directory='*' -C "$LAYER/.." rev-parse HEAD 2>/dev/null)"; then
	echo "$commit" > /var/lib/travisos/installed
fi

# ---------- 8. login banner ----------
cp /usr/local/share/travisos/issue /etc/issue
cp /usr/local/share/travisos/motd /etc/motd

log "done (user=${USER_NAME:-none})"
