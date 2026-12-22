# TravisOS

A small, hardware-tuned Linux for a **Late 2010 13" MacBook Air (MacBookAir3,2)**:
Core 2 Duo 1.86 GHz, 2 GB RAM, NVIDIA 320M, 128 GB SSD, Broadcom Wi-Fi.

It is Debian 13 ("trixie") underneath, installed automatically from a custom
installer that fits on a 1 GB SD card, plus a TravisOS layer that tunes the
system for this Mac and adds a boot menu with **modes**:

| Mode | What it does |
|------|--------------|
| **Terminal** | Logs you in and opens a styled tmux workspace (C, Python, Git ready). Trackpad: scroll, select, copy, paste, click to move the cursor |
| **Cloud gaming** | Boots straight into a full-screen launcher for Xbox Cloud Gaming / GeForce NOW |
| **Console (TV + controller)** | RetroArch full screen on the TV: NES, SNES, Game Boy/Color/Advance, Genesis; 440+ controllers work out of the box |
| *(Server — planned)* | |

The boot menu remembers the last mode you picked. With a Mini DisplayPort to
HDMI adapter plugged in, Cloud and Console modes put the picture and sound on
the TV, so the lid can be closed. Games for Console mode go in `~/Games/<console>/`.

## Download

Get `travisos.iso` from the [latest release](https://github.com/Travis-bug/TravisOS/releases/latest);
the release notes have the SD-card steps.

## Build

```sh
./build.sh            # -> dist/travisos.iso (~64 MB) + .sha256
sh tests/test-pick-disk.sh
```

Needs `curl git xorriso cpio gzip xz-utils dpkg python3` and `cairocffi` (artwork).
Everything is downloaded from `deb.debian.org` and checked against Debian's SHA256
lists; controller profiles come from a pinned commit of
`libretro/retroarch-joypad-autoconfig`.

GitHub Actions runs the lint, the tests and this build on every push. To publish a
release, bump `VERSION` and push to `main`: the workflow creates the tag and
attaches the ISO on the Releases page.

## Install on the MacBook Air

1. Write `travisos.iso` to the SD card (macOS Terminal, card = `/dev/diskN`):
   `diskutil unmountDisk /dev/diskN` then
   `sudo dd if=travisos.iso of=/dev/rdiskN bs=1m`
2. Shut down, hold **Option (⌥)** while powering on, pick **EFI Boot**.
3. Choose **Install TravisOS (erase the whole Mac drive)** — or *keep macOS*
   if you shrank macOS first in Disk Utility to leave free space.
4. Answer: Wi-Fi network + password, your name, username, password.
   Confirm the one "Write the changes to disks?" screen. Wait ~20–40 min.
5. At "Installation complete", take the SD card out, then press Continue —
   otherwise the Mac may start the installer again instead of TravisOS.

## Layout

```
installer/   preseed.cfg, pick-disk.sh, late.sh, boot menus, splash
layer/       install.sh + files/ copied onto the new system
assets/      make-art.py (logo, boot background, installer splash)
tests/       test-pick-disk.sh (fake /sys disk layouts)
build.sh     assembles dist/travisos.iso
WORKFLOW.md  how every part works and connects
log.md       test runs, bugs, open items
```
