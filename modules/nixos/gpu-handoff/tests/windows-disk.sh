#!/usr/bin/env bash
# Checks windows-disk on a made-up disk (a loop device laid out like the laptop's
# Windows SSD). Never touches a real disk. Needs root, sgdisk, dmsetup, mkfs.vfat.
#   sudo ./windows-disk.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
w=$(mktemp -d); loop=""
script() { bash -euo pipefail <(cat "$here/../scripts/common.sh" "$here/../scripts/windows-disk.sh") "$@"; }
cleanup() { umount "$w/mnt" 2>/dev/null || true; dmsetup remove win11-disk 2>/dev/null || true
  losetup -n -O NAME -j "$w/run/win11-disk.edges" 2>/dev/null | xargs -r -n1 losetup -d || true
  if [[ -n "$loop" ]]; then losetup -d "$loop"; fi; rm -rf "$w"; }
trap cleanup EXIT
if dmsetup info win11-disk >/dev/null 2>&1; then echo "win11-disk already exists; not testing here"; trap - EXIT; exit 1; fi
ok() { echo "PASS $1"; }
bad() { echo "FAIL $1"; exit 1; }
sum() { sha256sum "$1" | cut -d' ' -f1; }

truncate -s 256M "$w/ssd"
sgdisk -n1:2048:+20M -t1:ef00 -n2:0:+4M -t2:0c01 -n3:0:+100M -t3:0700 -n4:0:+20M -t4:2700 -n5:0:+40M -t5:ef00 "$w/ssd" >/dev/null
loop=$(losetup --find --show -P "$w/ssd"); udevadm settle
for p in 1 5; do mkfs.vfat "${loop}p$p" >/dev/null; done
head -c 1M /dev/urandom > "$w/secret"; mkdir "$w/mnt"
mount "${loop}p5" "$w/mnt"; cp "$w/secret" "$w/mnt/kernel"; sync
cat > "$w/conf" <<CONF
GPU=0000:01:00.0
VM_NAME=win11
DESKTOP_USER=nobody
WINDOWS_DISK=$loop
WINDOWS_PARTITIONS='1 2 3 4'
CONF
export GPU_HANDOFF_CONF="$w/conf" GPU_HANDOFF_RUNDIR="$w/run"

script up 2>/dev/null && [[ -b /dev/mapper/win11-disk ]] && ok "assembles while Linux has /boot (p5) mounted" || bad "up"
D=/dev/mapper/win11-disk
[[ "$(blockdev --getsz $D)" == "$(blockdev --getsz "$loop")" ]] && ok "same size as the real disk" || bad size
[[ "$(sfdisk -d $D 2>/dev/null | sed 's/^[^:]*: //;/^device/d' | grep -o 'uuid=[^,]*\|start=[^,]*')" == \
   "$(sfdisk -d "$loop" | sed 's/^[^:]*: //;/^device/d' | grep -o 'uuid=[^,]*\|start=[^,]*')" ]] && ok "same partition table and IDs" || bad table
sgdisk -v $D | grep -q 'No problems found' && ok "both partition table copies valid" || bad gpt
s5=$(cat "/sys/class/block/$(basename "$loop")p5/start"); s3=$(cat "/sys/class/block/$(basename "$loop")p3/start")
[[ -z "$(dd if=$D bs=512 skip="$s5" count=$((40*2048)) status=none | tr -d '\0' | head -c 1)" ]] && ok "/boot reads as zeros" || bad "/boot visible"
before=$(sum "${loop}p5")
dd if=/dev/urandom of=$D bs=1M seek=$((s5 / 2048)) count=40 oflag=direct status=none
dd if=/dev/urandom of=$D bs=512 seek=0 count=34 oflag=direct status=none
echo hello-from-vm | dd of=$D bs=512 seek="$s3" conv=sync,notrunc oflag=direct status=none
[[ "$(sum "${loop}p5")" == "$before" ]] && cmp -s "$w/secret" "$w/mnt/kernel" && ok "writes over /boot never reach it" || bad "/boot damaged"
sync; blockdev --flushbufs "$loop"
sgdisk -v "$loop" | grep -q 'No problems found' && ok "a wiped partition table in the VM leaves the real one alone" || bad "real table damaged"
[[ "$(dd if="${loop}p3" iflag=direct bs=512 count=1 status=none | head -c 13)" == hello-from-vm ]] && ok "writes to Windows' partition do reach it" || bad p3
mkdir "$w/m2"; ! mount "${loop}p1" "$w/m2" 2>/dev/null && ok "Linux can't mount Windows' partitions meanwhile" || { umount "$w/m2"; bad "p1 mountable"; }
exec 9<$D; ! script up 2>/dev/null && ok "refuses while something has it open" || bad busy; exec 9<&-
script down && [[ ! -e $D && -z "$(losetup -n -O NAME -j "$w/run/win11-disk.edges" 2>/dev/null)" ]] && ok "down leaves nothing behind" || bad down
mount "${loop}p1" "$w/m2"; ! script up 2>/dev/null && [[ ! -e $D ]] && ok "refuses when a Windows partition is mounted" || bad "mounted p1"; umount "$w/m2"
sed -i "s/'1 2 3 4'/'1 2 3 4 5'/" "$w/conf"; ! script up 2>/dev/null && [[ ! -e $D ]] && ok "refuses to hand over a mounted /boot" || bad "p5"
