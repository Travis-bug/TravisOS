# WORKFLOW.md — how TravisOS works, end to end

## 1. Lowest-level behaviour of each system

### Build (build.sh)
- Downloads Debian's **netboot mini.iso** and **firmware-brcm80211** from
  deb.debian.org; verifies both against Debian's SHA256 lists.
- Packs an *overlay* (preseed, TravisOS scripts, layer, Wi-Fi firmware) into a
  gzip'd cpio archive and **appends** it to the installer's `initrd.gz`. The
  Linux kernel unpacks concatenated cpio archives in order, so the overlay's
  files simply appear in the installer's RAM filesystem.
- Overlay paths use `usr/lib/...`, never `lib/...`: in the installer `/lib` is a
  symlink, and a `lib` directory entry would replace it.
- Re-packs with `xorriso -boot_image any replay`, which copies the original
  BIOS (isolinux) and EFI (`/boot/grub/efi.img` + appended ESP partition) boot
  records, so a Mac's firmware still sees an "EFI Boot" device.

### Installer (installer/)
- `preseed.cfg` is at `/preseed.cfg` in the initrd; debian-installer loads it
  automatically. It answers locale, keyboard, hostname, mirror, clock,
  partitioning method, package selection, GRUB options. It deliberately does
  **not** answer Wi-Fi, user account, or the final "write to disk?" prompt.
- `pick-disk.sh` (partman/early_command) reads `travisos.layout=` from the
  kernel command line and sets debconf answers:
  - `erase`: target = first `/sys/block` disk that is non-removable **and not on
    a USB bus path** (the Air's SD reader is USB) -> ESP 538 MB + ext4 `/` + 1 GiB swap.
  - `keep-macos`: `biggest_free` only, recipe without an ESP (reuses Apple's).
- `late.sh` (preseed/late_command) copies `/travisos/layer` to
  `/target/opt/travisos` and runs `install.sh` inside the new system.

### Layer (layer/install.sh + layer/files)
- Installs packages (falls back to one-by-one so one failure can't sink all).
- Copies `files/` over `/`, then: zram (zstd, 60% RAM, priority 100),
  sysctl (swappiness 150, page-cluster 0), mbpfan, weekly fstrim, journald cap,
  Terminus 12x24 console font, user groups, GRUB theme fonts, `update-grub`.

### Modes
- `/etc/grub.d/09_travisos` adds one GRUB entry per mode; each boots the same
  kernel with `travisos.mode=<mode>` and `savedefault` (remembered next boot).
- `/etc/systemd/system-generators/travisos-mode` runs early in boot; if the mode
  flag is set it writes a getty@tty1 drop-in that autologins the main user
  (name from `/etc/travisos/user`).
- `/etc/profile.d/travisos.sh` runs on that tty1 login and calls
  `travisos-session <mode>`:
  - terminal: `terminal-xsession` opens one full-screen xterm (`xterm.ad`) so the
    trackpad works, running banner + `travisos-status` + tmux (`tmux.conf`,
    `tmux-status`). `tmux-click` turns a click on the command line into
    Left/Right key presses; `tmux-delete` removes or replaces highlighted text;
    `tmux-copy` cleans the text and saves it to tmux and the clipboard. If X doesn't start: the same tmux on the text screen.
  - a mode typed by hand ends the tty1 login; the new autologin starts it.
  - cloud: checks Wi-Fi, then `startx` rootless Xorg on the same VT ->
    `cloud-xsession` -> openbox (keys only) + Chromium `--kiosk` (with the `xcloud`
    extension: 720p, simple H.264, about 4 Mbps from xbox.com/play) on the local
    launcher page `cloud/index.html`.
  - console: `startx` -> `console-xsession` -> openbox + `travisos-games-scan`
    (writes one RetroArch playlist per `~/Games/<console>` folder with games)
    -> RetroArch `--fullscreen` with `retroarch.cfg` (copied to
    `~/.config/retroarch/` on first run). Controller profiles: build.sh fetches
    libretro/retroarch-joypad-autoconfig at a pinned commit into
    `/usr/local/share/travisos/autoconfig`.
  - `tv-output` (cloud + console): xrandr shows only the external display when
    one is connected; pactl switches the card to its HDMI/DP profile and makes
    that sink the default.

## 2. Connections (what talks to what, and how critical)

| From -> To | What flows | Weight |
|---|---|---|
| build.sh -> installer/* | files injected into initrd | 9/10 |
| boot menu entry -> pick-disk.sh | `travisos.layout=` kernel arg | 9/10 |
| pick-disk.sh -> partman | debconf answers (disk, recipe) | 10/10 |
| preseed -> late.sh -> install.sh | late_command chain | 8/10 |
| install.sh -> generator | `/etc/travisos/user` | 7/10 |
| 09_travisos -> generator -> profile.d | `travisos.mode=` kernel arg | 9/10 |
| profile.d -> travisos-session | mode name | 8/10 |
| cloud-xsession -> Chromium/openbox | X session | 7/10 |
| console-xsession -> games-scan -> RetroArch | playlists in ~/.config/retroarch | 7/10 |
| tv-output -> xrandr / pactl | display + audio routing | 6/10 |
| build.sh -> joypad autoconfig (GitHub, pinned) | controller profiles | 6/10 |
| make-art.py -> GRUB theme / splash | PNGs | 3/10 (cosmetic) |

## 3. Grouped data flow

```
[Build]  deb.debian.org --sha256--> build.sh --overlay cpio--> travisos.iso
            |
[Installer]  Mac EFI -> GRUB menu --layout arg--> d-i + /preseed.cfg
                       pick-disk.sh --debconf--> partman --> disk
                       late.sh --copy--> /target/opt/travisos
            |
[Layer]      install.sh --> packages, configs, /etc/travisos/user, update-grub
            |
[Modes]      GRUB entry --travisos.mode--> generator --autologin--> tty1
             profile.d --> travisos-session --> X+xterm+tmux | X+Chromium kiosk | X+RetroArch
             tv-output --> picture + sound to the TV (cloud, console)
```

## Updates (signed by Travis)

    push to GitHub -> tools/approve-update (his Mac, his GPG key) -> Air checks
    every 20 min -> pop-up: yes/no -> password -> install -> restart

- A commit counts as approved only if it says `Verified-by: Travis` **and** is
  signed with his key (fingerprint fixed in `update-verify`). The words alone do
  nothing. A commit ID covers all earlier commits, so one approval covers them.
- `travisos-update-check` (user timer): `git fetch`, finds the newest approved
  commit, then asks in a tmux pop-up. In a game it only shows a line of text.
- `travisos-updateSYS`: what's new, yes/no, password, restart.
- `travisos-apply-update` (root): downloads its own copy to `/var/lib/travisos`,
  checks the signature again, refuses unapproved or older versions, installs.
- The public key ships as `/etc/travisos/travis.gpg`. The private key stays on
  Travis's Mac; nobody else, including Claude, can approve an update.
