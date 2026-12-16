#!/usr/bin/env bash
# Move .194's running Ubuntu from the Samsung 860 SATA SSD (/dev/sda) to the PNY CS2243 NVMe (/dev/nvme0n1), file-level.
# Run by Mark with sudo, one stage at a time:   sudo bash migrate_194_nvme.sh <stage>
#   check      read-only: confirms the target is the empty PNY drive, prints the plan
#   prepare    GPT on the NVMe: p1 1 GiB EFI (vfat), p2 the rest (ext4). Refuses if the NVMe has any partition or signature.
#   copy       rsync / (one filesystem) and /boot/efi to the NVMe. Long (~816 GB). Safe to re-run; it resumes.
#   sync       a last delta pass with --delete, run right before configure (stop anything busy first)
#   configure  new fstab + swap file on the NVMe, initramfs + GRUB inside a chroot WITHOUT touching NVRAM, then ONE new
#              boot entry "Ubuntu NVMe" placed first; every existing entry (the SATA Ubuntu ones) stays as the fallback
#   verify     after the reboot: shows which disk / came from
# It never writes to /dev/sda. If the firmware cannot boot NVMe, the next boot entry (SATA Ubuntu) boots as before.
set -euo pipefail
SRC=/dev/sda; DST=/dev/nvme0n1; P1=${DST}p1; P2=${DST}p2; MNT=/mnt/nvme; MODEL="PNY CS2243 1TB SSD"
say() { printf '\n== %s\n' "$*"; }
need_root() { [ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }; }
check_target() {
  [ -b "$DST" ] || { echo "no $DST"; exit 1; }
  m=$(cat /sys/class/nvme/nvme0/model | xargs); [ "$m" = "$MODEL" ] || { echo "nvme0 is '$m', not '$MODEL' -- stop"; exit 1; }
  [ "$(findmnt -n -o SOURCE / )" = "${SRC}2" ] || { echo "/ is not ${SRC}2 -- stop (already migrated?)"; exit 1; }
}
mount_dst() { mkdir -p $MNT; mountpoint -q $MNT || mount $P2 $MNT; mkdir -p $MNT/boot/efi; mountpoint -q $MNT/boot/efi || mount $P1 $MNT/boot/efi; }
case "${1:-}" in
check)
  check_target
  say "target"; lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS $DST; wipefs -n $DST 2>/dev/null || true
  say "source"; lsblk -o NAME,SIZE,FSTYPE,FSUSED,MOUNTPOINTS $SRC
  say "boot entries now"; efibootmgr
  say "plan: prepare -> copy -> (quiet moment) sync -> configure -> reboot -> verify" ;;
prepare)
  need_root; check_target
  [ -z "$(lsblk -n -o NAME $DST | tail -n +2)" ] || { echo "$DST already has partitions -- refusing"; exit 1; }
  [ -z "$(wipefs -n $DST 2>/dev/null | tail -n +2)" ] || { echo "$DST carries a signature -- refusing"; wipefs -n $DST; exit 1; }
  sgdisk -o -n1:0:+1G -t1:ef00 -c1:EFI-NVME -n2:0:0 -t2:8304 -c2:root-nvme $DST
  partprobe $DST; sleep 2
  mkfs.vfat -F32 -n EFI-NVME $P1
  mkfs.ext4 -q -L root-nvme $P2
  lsblk -o NAME,SIZE,FSTYPE,LABEL,UUID $DST ;;
copy|sync)
  need_root; check_target; mount_dst
  extra=(); [ "$1" = sync ] && extra=(--delete)
  # -x: the root filesystem only (no /proc /sys /dev /run /boot/efi); the swap file is recreated in configure
  rsync -aAXHx --numeric-ids --info=progress2 "${extra[@]}" --exclude=/swap.img --exclude=/lost+found / $MNT/
  rsync -rltD "${extra[@]}" --info=progress2 /boot/efi/ $MNT/boot/efi/
  say "$1 done"; df -h $MNT $MNT/boot/efi ;;
configure)
  need_root; check_target; mount_dst
  ur=$(blkid -s UUID -o value $P2); ue=$(blkid -s UUID -o value $P1)
  [ -f $MNT/etc/fstab.sata-original ] || cp $MNT/etc/fstab $MNT/etc/fstab.sata-original   # keep the first original
  cat > $MNT/etc/fstab <<EOF
# migrated from the Samsung 860 (sda) to the PNY NVMe by migrate_194_nvme.sh; the old file is fstab.sata-original
/dev/disk/by-uuid/$ur / ext4 defaults 0 1
/dev/disk/by-uuid/$ue /boot/efi vfat defaults 0 1
/swap.img	none	swap	sw	0	0
EOF
  [ -f $MNT/swap.img ] || { fallocate -l 8G $MNT/swap.img; chmod 600 $MNT/swap.img; mkswap -q $MNT/swap.img; }
  trap 'for d in sys/firmware/efi/efivars run sys proc dev/pts dev; do umount $MNT/$d 2>/dev/null || true; done' EXIT
  for d in dev dev/pts proc sys run; do mountpoint -q $MNT/$d || mount --bind /$d $MNT/$d; done
  mountpoint -q $MNT/sys/firmware/efi/efivars || mount --bind /sys/firmware/efi/efivars $MNT/sys/firmware/efi/efivars
  chroot $MNT update-initramfs -u -k all
  chroot $MNT grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=ubuntu --no-nvram --recheck
  chroot $MNT update-grub
  grep -q "$ur" $MNT/boot/efi/EFI/ubuntu/grub.cfg || { echo "ESP grub.cfg does not point at the NVMe root -- stop"; cat $MNT/boot/efi/EFI/ubuntu/grub.cfg; exit 1; }
  grep -q "root=UUID=$ur" $MNT/boot/grub/grub.cfg || { echo "grub.cfg kernel line does not use the NVMe root -- stop"; exit 1; }
  old=$(efibootmgr | sed -n 's/^BootOrder: //p')
  efibootmgr -q -c -d $DST -p 1 -L "Ubuntu NVMe" -l '\EFI\ubuntu\shimx64.efi'
  new=$(efibootmgr | sed -n 's/^Boot\([0-9A-F]\{4\}\)\* Ubuntu NVMe.*/\1/p' | head -1)
  efibootmgr -q -o "$new,$old"
  say "configured: root UUID $ur, ESP $ue; boot order now:"; efibootmgr | head -4
  echo "reboot when ready; if the firmware cannot boot NVMe it falls through to the SATA entries" ;;
verify)
  say "root is on: $(findmnt -n -o SOURCE /)"; findmnt -n -o SOURCE /boot/efi; efibootmgr | head -3; swapon --show ;;
*) sed -n 2,14p "$0"; exit 1 ;;
esac
