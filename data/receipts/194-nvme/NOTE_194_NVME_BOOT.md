# .194 now runs from a PNY CS2243 1TB NVMe (2026-12-16/17)

**Hardware:** PNY CS2243 1TB (Phison E21T, DRAM-less) on a PCIe adapter in CPU1 slot 5 of the X10DGQ, linked at PCIe 3.0 x4
(8 GT/s, the board's limit). Direct-I/O read of an 8.4 GB model file: 2.1 GB/s (the Samsung 860 SATA it replaces: ~0.55).

**Migration:** file-level copy of the running system with `migrate_194_nvme.sh` (fresh GPT: 1 GiB ESP labelled EFI-NVME +
ext4 root; rsync of /, a final sync, new fstab, initramfs and GRUB in a chroot). The SATA disk was never written by the script.

**Booting it was the hard part.** BIOS 1.0a (2015) has no NVMe UEFI driver:
- a boot entry for the NVMe ESP is deleted by the firmware at every POST (AMI "fixed boot order" drops entries it cannot see);
- `Driver####` options for the EDK2 `NvmExpressDxe.efi` (Clover 5176, sha256 4f13816f...b78dab), with or without
  LOAD_OPTION_FORCE_RECONNECT, are not acted on: the PNY never appears in the BIOS boot lists;
- the driver itself works: in the built-in EFI Shell (2.31), `load` + `connect -r` + `map -r` maps the PNY's ESP, and
  booting `\EFI\ubuntu\shimx64.efi` from it brings up Ubuntu on the NVMe;
- a `startup.nsh` cannot automate that: `map -r` (and `connect -r`) invalidates the running script's file handle
  ("Cannot read from file - Media Changed");
- **what works:** rEFInd 0.14.2 (Ubuntu's `refind_0.14.2-2.1_amd64.deb`, unpacked, not installed) on the SATA ESP with the
  driver in `drivers_x64/` and `refind.conf` (`default_selection "EFI-NVME"`, 3 s, text only, `use_nvram false`). The firmware
  keeps its boot entry because the SATA ESP is visible to it. First automatic NVMe boot 2026-12-16 23:41.

**Also fixed:** a 2-minute `systemd-networkd-wait-online` stall at every boot (the unplugged second port `enp4s0f1`), by
`/etc/netplan/99-optional.yaml` marking it optional.

**Next:** move rEFInd to a USB microSD reader (at `\EFI\BOOT\BOOTX64.EFI`) so the SATA disk is free. Never rerun the
migration's `sync`: the NVMe is the live system now.

**SD card (2026-12-17 00:0x):** rEFInd moved onto a 2 GB SD card (FAT, in a USB reader) at `EFI/BOOT/BOOTX64.EFI` (sha256 54a08ab0...), with `refind.conf` and `drivers_x64/NvmExpressDxe.efi` (4f13816f...) beside it. The card already held a June 2026 attempt at the same thing (a UEFI Shell as BOOTX64, a different NvmExpressDxe build at the root, and a startup.nsh using `map -u`), kept renamed (`*.shell-2026-06`, `startup.nsh.2026-06`); that attempt is where the BIOS's "NVME" Driver0000 entry came from. To test: card in .194, Boot Option #1 = UEFI USB, the SATA rEFInd entry as fallback; then the SATA disk can go.

**SD card boots (2026-12-17 00:48):** BootCurrent 0001 = the June "nvme" entry, `HD(1,MBR,0xfaf5e387)/\EFI\BOOT\BOOTX64.efi`, which is now rEFInd; root on nvme0n1p2. Two things it took: (1) Boot Mode Select had been left on DUAL, where the reader is offered only as a legacy "USB Key" device and fails with "invalid boot media"; set back to UEFI. (2) Even in UEFI mode the firmware listed no UEFI device for the card until the MBR partition type was changed from 0x0C (FAT32 LBA) to 0xEF (EFI System) with `sfdisk --part-type /dev/sdb 1 ef`; after that the June entries appeared under UEFI Hard Disk. A fresh `efibootmgr -c` entry for the card did not survive; the June entry is the one in use. With the system up from the card, fstab references only the NVMe UUIDs, /boot/efi is nvme0n1p1, and nothing is mounted from sda: the SATA disk can be removed. Recovery if the boot entry is ever lost: the BIOS built-in EFI Shell, then the card's `fsN:\EFI\BOOT\BOOTX64.EFI` by hand; the rEFInd tree is also in ~/refind_tree on .194.
