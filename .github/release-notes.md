Installer for **TravisOS** on a Late 2010 13" MacBook Air (MacBookAir3,2).

**Download `travisos.iso`** below (about 64 MB). It fits on a 1 GB SD card.

### Put it on an SD card (macOS Terminal)

1. Insert the card, run `diskutil list`, and find the card's disk (about 1 GB, e.g. `/dev/disk2`).
   **Double-check this.** The next command erases whatever disk you name.
2. `diskutil unmountDisk /dev/diskN`
3. `sudo dd if=~/Downloads/travisos.iso of=/dev/rdiskN bs=1m`
4. When it finishes, eject the card.

### Install

1. Plug in the charger. Shut down, hold **Option (⌥)** while powering on, pick **EFI Boot**.
2. Choose **Install TravisOS (erase the whole Mac drive)**.
3. Answer: Wi-Fi network + password, your name, username, password. Confirm "Write the changes to disks?".
4. At **Installation complete**, take the SD card out, then press Continue.

Check the download with `shasum -a 256 travisos.iso` and compare it with `travisos.iso.sha256`.
