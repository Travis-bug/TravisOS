# log.md — TravisOS build, test and bug log

Format: date — scope (unit / integration / hardware) — result — notes

## 2026-12-20
- setup — downloads — cdimage.debian.org redirects ISO downloads to mirror hosts
  the build workspace can't reach. Switched base to the official netboot
  mini.iso served by deb.debian.org (verified SHA256 against the installer
  SHA256SUMS). Side benefit: ~64 MB instead of ~790 MB, easily fits the 1 GB SD.
- setup — installer contents — confirmed the netboot initrd ships brcmsmac.ko and
  wpa_supplicant, so WPA2 Wi-Fi can work during install once the brcm firmware
  (bcm43xx-0.fw, bcm43xx_hdr-0.fw from firmware-brcm80211 20250410-2) is added.
- setup — packages — all planned packages exist in trixie main/non-free-firmware;
  broadcom-sta-dkms is NOT available as a firmware package, so it is not used.

## Open items
- [hardware] startup crash on the Air after the fast clock change — change taken
  out; cause not proven yet.
- [hardware] nouveau VRAM_LIMIT messages, and GPU temperature while streaming.
- [hardware] TV picture and sound, controllers, emulator speed — untested.
- [hardware] "Keep macOS" layout relies on partman reusing Apple's existing EFI
  partition — untested.
- [hardware] Cloud gaming plays, but the processor is full (~97%). Compare 720p.

## 2026-12-21
- unit — pick-disk.sh — FAIL then PASS. First run: 6/7; case "usb-says-fixed"
  failed because the USB check matched the text "usb" anywhere in the sysfs
  path (here, the test's own folder name). Root cause: pattern `*usb*` too loose;
  a real disk under a path containing "usb" would be skipped. Fix (agreed in
  implementation, test unchanged): match a USB bus segment `*/usb[0-9]*/*`.
  Re-run: 7/7 PASS.
- unit — preseed.cfg — `debconf-set-selections -c` PASS.
- unit — systemd generator — PASS: mode=cloud writes the documented
  `agetty -o '-p -f -- \\u' --autologin <user>` drop-in; no mode -> writes nothing.
- unit — 09_travisos — PASS: emits Terminal + Cloud entries with savedefault and
  travisos.mode=. Changed Cloud hotkey c -> g (c opens GRUB's command line).
- lint — shellcheck on every script — clean (info notes suppressed with reasons).
- integration (QEMU q35 + OVMF EFI, ISO as USB stick, 20 GB SATA disk):
  - EFI boot -> TravisOS installer menu: PASS. Splash overlapped menu text ->
    moved artwork down, highlight changed from cyan to blue. Re-check PASS.
  - Install entry: locale + keyboard skipped, DHCP + mirror automatic,
    first question = user account: PASS.
  - Disk choice: USB stick enumerated FIRST as sda (64 MB, .../usb2/...),
    SATA disk as sdb (20 GB, .../ata1/...). pick-disk chose sdb and the only
    partition prompt was "Write the changes to disks?" listing ESP/ext4/swap
    on sdb: PASS. This is the exact SD-card-first case on the real Air.
- integration (QEMU + OVMF, grub-mkrescue test image) — GRUB theme renders at
  1440x900 with logo, mode entries, countdown and key hints: PASS. Selected
  entry was only a colour change -> added select_*.png highlight bar; PASS.
- QEMU display note: two VGA devices garble screendumps; use one `-device VGA,xres=1440,yres=900`.
- integration (debootstrap trixie chroot, uid-1000 user, layer/install.sh run as
  late_command would): exit 0, every package installed, no SKIPPED lines;
  /etc/travisos/user, groups, zram/console-font config, mbpfan + zramswap +
  fstrim.timer enabled, GRUB theme fonts generated, generator drop-in correct.
  update-grub "not found" here only because the chroot has no boot loader
  (the real install has grub-efi-amd64 from the installer).
- integration (same chroot + Xvfb 1440x900, cloud-xsession as the user):
  FAIL then PASS.
  - BUG: Chromium exited with "No usable sandbox". Root cause: packages are
    installed with --no-install-recommends, which skipped chromium-sandbox
    (Debian's fallback when user namespaces aren't usable). Fix: add
    chromium-sandbox to the layer's package list. Re-run: openbox, unclutter
    and 9 Chromium processes up; launcher renders full screen in kiosk mode.
  - BUG (UX): two tiles highlighted at once — keyboard focus on one, mouse
    hover on another (pointer starts mid-screen). Fix: drop :hover styling,
    mouseenter moves the single focus. Re-render: one selection. PASS.
- integration (QEMU full install, continued): base system, kernel, apt, tasksel
  and GRUB completed unattended after the user + disk-confirm answers. At
  "Running preseed" the installer shell showed: /target/opt/travisos copied by
  late.sh, /target/etc/travisos/layout = erase, EFI fallback
  /boot/efi/EFI/BOOT/BOOTX64.EFI present (what a Mac boots), and install.sh
  running in-target, downloading the layer packages: PASS so far. The VM's
  60-minute run limit (software CPU emulation, no KVM) ends before the layer
  finishes; the layer itself is covered by the chroot test above.
- Still untested until real hardware: SD boot on the Air, brcmsmac Wi-Fi in the
  installer, nouveau on the 320M, first boot into Terminal/Cloud mode.
- integration (QEMU, installed disk only, first boot): GRUB menu -> default
  Terminal mode after 6 s -> generator autologin on tty1 -> tmux with TravisOS
  bar. RAM in use after boot: ~255 MB of 1967 MB. zram0 (1180 MB, zstd) and
  sda3 (975 MB) swap both active. Welcome screen (new in-tmux version, run by
  hand) shows banner + status: PASS.
- BUG: after the install the VM rebooted into the installer again because the
  install media was still attached. On the Mac the SD card would do the same.
  Root cause: preseed skipped finish-install/reboot_in_progress, the screen
  that tells you to remove the media. Fix: stop skipping it; README step 5
  says to take the card out first.
- BUG (minor): status bar said "offline" on a wired/tethered link because it
  only asked NetworkManager for Wi-Fi. Fix: fall back to a route check.

## 2026-12-21 (console mode)
- integration (trixie chroot + Xvfb 1440x900): console-xsession as the user ->
  RetroArch 1.20.0 full screen, ozone menu; travisos-games-scan created
  ~/Games/{NES,SNES,GameBoy,GBA,Genesis,saves,states,screenshots,bios} +
  README.txt and NES/SNES playlists from test files; NES entry shows in the
  menu sidebar: PASS. Log errors only from the chroot (no XDG_RUNTIME_DIR, no
  /dev/snd).
- build — 442 controller profiles + LICENSE land in the overlay: PASS.
- Not testable here: real controller input, HDMI/DP audio on nouveau
  (MCP89 HDA HDMI codec), xrandr output names on the Air, emulator speed on
  the Core 2 Duo. Apple lists the MacBookAir3,2 as sending audio over Mini
  DisplayPort with an adapter.

## 2026-12-21 (real hardware, first attempt)
- hardware — MacBookAir3,2, travisos.iso v0.1.0 written to the 1 GB SD card
  (dd, 67502080 bytes; checksum matched the release). The Option-key picker
  lists the SD card as "EFI Boot" (the Air can boot from its SD slot): PASS.
  After selecting it: firmware APFS log lines, then a frozen cursor: FAIL.
- Suspected causes (not yet confirmed on the Air): shim, or GRUB switching to
  graphics mode on 2010 Apple firmware. Change for v0.1.1: BOOTX64.EFI is
  Debian's grubx64.efi directly (no shim) and the installer menu is plain text.
- integration (QEMU + OVMF, ISO as USB stick): v0.1.1 shows the text menu,
  boots the installer and starts downloading components: PASS.
  Real-hardware result for v0.1.1: pending.

## 2026-12-21 (real hardware, v0.1.1)
- hardware — v0.1.1 from the SD card: text installer menu shows: PASS.
  Disk picker chose sdb (APPLE SSD TS128C), not sda (SD Card Reader),
  confirmed from the installer shell before writing: PASS.
- install — completed. security.debian.org was unreachable during the install,
  so the installer commented it out of /etc/apt/sources.list: open item.
- first boot — kernel 6.12 boots from the SSD, autologin to Terminal mode with
  tmux, banner, zram (1029M) and swap (975M) active, ~277 MB RAM used: PASS.
- installed boot menu — screen stays blank with a cursor for the timeout,
  then the saved default starts: FAIL. Same firmware behaviour as the
  installer: gfxterm doesn't draw on this Air. Fix: GRUB_TERMINAL_OUTPUT=console
  (theme no longer used). Status bar showed "offline": Wi-Fi to check.
- installed boot menu, after GRUB_TERMINAL_OUTPUT=console + update-grub on the
  Air: text menu with the three modes shows: PASS. Wi-Fi connected after
  first boot (status bar shows the network name): PASS.
- update path — first update from GitHub on the Air (git clone + layer
  install.sh): all packages already current, update-grub ran, ended with
  "[travisos] done (user=travis-bug)". travisos-updateSYS now installed.
  Logged as PASS at the time, but this path also changed system folder
  ownership; see 2026-12-22.
- cloud mode — FAIL: chosen from the boot menu it stopped with "Not online
  yet", because it checked right after autologin, before Wi-Fi had joined.
  Fixed: travisos-session waits up to 30 s with nm-online. Starting it by hand
  once online: launcher and the Xbox site load: PASS. Boot-menu retest 2026-12-22 (travisos.mode=cloud): opens by
  itself: PASS.
- launcher text — the Xbox tile said only Game Pass Ultimate can stream;
  Essential and Premium can too. Text corrected.

## 2026-12-22 (real hardware over SSH)
- health check — no failed services, mbpfan/zramswap/fstrim active, Wi-Fi
  5 GHz (540 Mbit/s link rate), 3.1 of 110 GB used, fan 2003 rpm: PASS.
- battery reading — FAIL: status bar said 40% while the battery was full.
  Cause: "capacity" is relative to the design charge on this Mac. Fixed to
  charge_now / charge_full; the Air now reads 100%: PASS.
- cpu temp — FAIL: showed 31C from thermal_zone0 (the battery sensor) while the
  cores were at 53C. Fixed to coretemp; the Air reads 56C: PASS.
- security updates — still commented out from the install. install.sh now
  restores them; dry run on the Air's sources.list gives the right lines: PASS.
  Applied on the Air with travisos-updateSYS; Chromium and dbus updated: PASS.
- USB-A to USB-C cable to the newer Mac: no USB lines in dmesg; use SSH.
- Watch: nouveau "trapped read ... VRAM_LIMIT" about every 10-20 min in
  Terminal mode, no visible effect. GPU 66C at idle; mbpfan follows the CPU
  sensors only.

## 2026-12-22 (system folders owned by the user after an update)
- hardware — after travisos-updateSYS, dbus setup warned "unsafe path
  transition / (owned by travis-bug)": FAIL. /, /etc, /usr, /usr/local and the
  folders the layer installs into were travis-bug, mode 775. sudoers and shadow
  were not changed.
- Cause: install.sh used "cp -a" from a clone made by the normal user, which
  carries that owner and mode onto existing system folders. The first install
  from the SD card was not affected (files packed as root).
- Fix: layer/copy-files.sh always writes root:root without group write and
  repairs folders already changed. Test reproduces the damage: PASS (5/5).
  Repair on the Air with travisos-updateSYS: all folders root:root 755, no
  files outside /home owned by travis-bug: PASS.

## 2026-12-22 (a mode could not be started twice)
- hardware — travisos-session cloud, typed in Terminal mode, stopped with
  "unable to connect to X server": FAIL. Xorg log: "Cannot open virtual
  console 1 (Permission denied)". First misread as an Xbox server problem; the
  network tests from the Air to Xbox were fine.
- Cause: closing a graphical mode leaves /dev/tty1 owned by root, and a tmux
  window does not belong to the console login ("PID does not belong to any
  known session"). Either one stops X. Running it with sudo fails too, because
  Chromium refuses to run as root.
- Fix: a mode typed by hand now ends the console login and starts from the
  fresh autologin. sudo is refused with a message. tests/test-session.sh: PASS
  (6/6). Ending the login by hand over SSH on the Air: tty1 back to the user,
  Xorg and Chromium running: PASS. New command itself on the Air: pending
  (needs travisos-updateSYS).

## 2026-12-22 (mouse in Terminal mode)
- unit + window — tests/test-mouse.py on tmux 3.4 and 3.5a (the Air's version),
  and real pointer actions in a virtual 1440x900 screen: PASS (17/17).
- Found while testing: (1) a drag dropped the last letter, because tmux's emacs
  selection leaves out the letter under the pointer; fixed with vi selection.
  (2) xterm ignored colours and size passed on the command line; moved to
  xterm.ad. (3) one check expected new text after the clicked letter; it goes
  before it, as in any editor, so the check was wrong. (4) 8 failures on Debian
  came from the test system missing /proc and less, not from the feature.
- hardware — trackpad on the Air: pending (needs travisos-updateSYS).
- hardware, 14:09 — Terminal window, pointer and a USB mouse (Logitech G900)
  work on the Air: PASS. Copying worked (28 copies in tmux), but pasting typed
  "vvvv": FAIL. Cause: Command+V, the Mac habit, was not set up; only
  Ctrl+Shift+V and right click pasted. Fixed: Command+V pastes, other Command
  keys no longer type letters, and a "Copied" note shows after each copy.
  Virtual screen: PASS. On the Air: pending.
- external keyboard (X68HE) — kept dropping and rejoining within 0.7 s in the
  Xorg log: OPEN. Cable, port or power suspected; needs a kernel log.
- user test of Terminal mode, 14:12 — two bugs reported. (1) The highlight went
  away on letting go, so copying looked broken: FAIL. (2) Delete changed the
  highlight and then selected other text: FAIL. Cause: tmux copy mode closed
  after copying, and its keyboard shortcuts were active while the button was
  held. Fixed: the highlight stays, Delete / Command+X removes selected text
  from the command being typed, pasting replaces it, and any other key returns
  to typing. tests/test-mouse.py: PASS (30/30) in tmux 3.4; 28 of these also
  run on the Air itself in tmux 3.5a: PASS.
- copy cleanup (Travis's design review) — letting go in the empty area copied a
  hidden line break, and a drag over empty space replaced the last copy with
  blank lines: FAIL. Fixed with tmux-copy: spaces and line breaks at the end are
  stripped, and empty drags are ignored. tests/test-mouse.py: PASS (35/35) in
  tmux 3.4 and on the Air itself in tmux 3.5a. Installed on the Air: pending.

## 2026-12-22 (signed updates)
- tests/test-update.sh, with throw-away keys: PASS (20/20). Refused: unsigned
  commits, the words without a signature, another key with the same name, a
  forged copy of a real signature, later unapproved changes, older versions.
- virtual screen: pop-up, unclear answer asked again, yes, password, install,
  restart command: PASS. On-screen line for games: PASS (needs xfonts-75dpi).
- tools/approve-update with a throw-away key and repo: PASS.
- On the Air: first update approved with Travis's real GPG key installed: PASS.
  Pop-up on the Air: not seen yet.

## 2026-12-22 (first cloud game on the real Air)
- Fortnite on Xbox Cloud Gaming (free with ads), internal screen, mouse and
  keyboard: a full match played, placed #28: PASS.
- 15:37-15:39, streaming: about 42 new frames a second reached the screen
  (35.7-46.1). 25 pauses over 0.1 s in 104 s; the longest was 0.57 s. The probe
  took about 55 samples a second and used some CPU, so the real rate may be a
  little higher.
- CPU 95-98%, cores 85C, GPU 89C (limits 105C), fan 6000 of 6500 rpm, video
  4-6 Mbps, 0 packets dropped by the Air, 7 ms to the internet, 770 MB free.
- Bottleneck: the processor, mostly unpacking video inside Chromium.
  Next: the same test with the stream set to 720p.
- X68HE keyboard and G900 mouse stayed connected for the whole session.
- cause found for part of the load, 16:01: the clock source is hpet, because this
  processor's own clock (TSC) stops in deep sleep (C2/C3) and Linux then drops
  it. Measured on the Air: 1508 ns to read the time, against 20 ns for the TSC.
  Change: Cloud and Console boot with deep sleep off. tests/test-boot-screen.sh:
  PASS (9/9). Effect on frame rate: not measured yet; needs the update and a
  start from the boot menu. Expect more idle power use in those two modes.
- travisos-screen 720|full added to compare a 720p picture while playing. Not
  tried on the Air yet.
- Xbox's settings on the website have no resolution choice (checked by Travis).
  The stream used 4-6 Mbps, which fits Xbox's own figure for 720p.
- hardware, 16:39 — kernel crash 37 s into starting the Air, right after the
  update with the fast clock options: FAIL. "__list_add_valid_or_report" (damaged
  kernel list) while nouveau was still loading, then stalled tasks. The options
  are the main suspect because they were the newest change, but this is not
  proven. They are removed from the boot menu. Also seen: "efi_pstore writing
  error (-28)", so the crash report was not saved in the Mac's firmware memory.
- the Air started normally in Terminal mode at 16:40, on the same kernel and
  without the clock options. The crash report was saved after all, in
  /var/lib/systemd/pstore (needs sudo to read).
- second baseline, 17:40-17:47, Fortnite, same slow clock and full-size screen:
  samples with moving video (2 Mbps or more) averaged 53 frames a second at 80%
  CPU, against 42 at 97% earlier. A steady stretch from 17:43 held about 60 with
  almost no freezes, but at only 2 Mbps, so it may have been a quiet scene or the
  lobby. The two sessions are not directly comparable.

## 2026-12-22 (decoding video on the graphics chip)
- experiment/gpu-video, 17:52 — GeForce 320M decoder with nouveau, Mesa 25.0.7
  and firmware extracted on the Air: FAIL. It offers H.264, but a 10 s 720p60
  clip took 51.4 s (45 s of it in the kernel), against 4.7 s on the processor.
  The Air crashed during the next step, the picture check, and restarted fine.
- Decision: not used, and not tried in Chromium. Undo: gpu-video off (pending).
- Useful side result: the processor decoded that clip with 3.8 s of work for 10 s
  of video, about a fifth of its total power. The clip is simpler than a game,
  but it suggests much of the load while streaming is the browser around the
  video, not only the decoding. That corrects the earlier "mostly unpacking video".
- third Fortnite session, 17:58-18:03, decoder installed but never loaded by
  Chromium (checked every 10 s): 47.9 frames a second on average (40.6 to 56.0),
  95% CPU, 11 freezes over 0.1 s in 5.5 minutes, longest 0.19 s, 4.9 Mbps,
  hottest 85°C processor / 89°C graphics. So the decoder explains none of the
  difference between sessions. No crash.
- the browser process that runs the game page was the busiest by far (about 88%
  of one core averaged since launch, graphics process 25%, Xorg 10%). Software
  video decoding may happen inside it, so this does not yet separate the two.

## 2026-12-22 (delay while streaming)
- fourth Fortnite session, 18:12-18:25, screen at 1280x720, timing read from the
  browser's own stream numbers. CAUSE FOUND for "the delay is abysmal": frames
  queue on the Air before they are shown.
  - trip to Xbox and back: usually 21-39 ms, so not the network
  - wait on the Air: often 0.2 s or less, but up to 4.2 s in busy scenes
  - unpacking a frame: 5-12 ms in calm scenes, 15-20 ms in busy ones. At 60
    frames a second there are only 16.7 ms for each, so busy scenes pile up.
  - the stream was already 1280x720, so the smaller screen doesn't address this.
- Earlier frame rate results looked fine because the late frames were smooth.
- Next idea, not built: limit the stream to about 4 Mbps so frames are lighter.
- checked against a phone video of the same session (starts 18:21:03): letting go
  of the walk key at 0:27 stopped the character about 2.1 s later, and pressing
  one at 0:44 moved it about 0.25 s later. The browser's wait numbers for those
  stretches were 1.4 s and 0.15 s (10 s averages), so they track the real delay.

## 2026-12-22 (making the stream lighter: Travis's four ideas)
Tested on the Air with a blank browser profile.
- Blocking VP9/AV1: not needed. Xbox already sends H.264, and the feature names
  WebRtcAllowVP9Receive / WebRtcAllowAV1Receive aren't in Chromium 156.
- Browser graphics options, same 720p60 clip for 20 s, one run each: NOT USED.
  - none (as today): 64% CPU, 11 frames dropped of 1190
  - ignore-gpu-blocklist + gpu-rasterization: 72%, 22 of 1192
  - those + zero-copy + ANGLE: 81%, 71 of 1150
  - they also switch on video decoding with the graphics chip, which crashed the
    Air earlier. The tests above kept that part off.
- Better xCloud 6.7.13: loads, and holds 720p / simple H.264 / 4 Mbps. Not tried
  in a game yet. It only works on xbox.com/play, not the newer play.xbox.com.
- zram: already there (1 GB, zstd, used before the SSD). Barely touched.
- No heavy window manager: already the case (openbox only, no compositor).
- FOUND: X picks a different display driver between starts. The old one (nouveau,
  DRI2) leaves OpenGL to the processor (llvmpipe); modesetting uses the chip.
  This matters for RetroArch. tools/gpu-draw fixes the choice; not turned on yet.
