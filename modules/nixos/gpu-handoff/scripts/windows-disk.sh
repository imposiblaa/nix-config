# windows-disk up|down|status: the disk the VM boots when it uses the Windows
# that is already installed on its own SSD.
#
# The VM never gets the real disk. It gets /dev/mapper/win11-disk, assembled so
# that only Windows' own partitions are real:
#   partition table (both copies) -> a throwaway copy in RAM
#   WINDOWS_PARTITIONS            -> the real partitions
#   everything else (Linux's /boot included) -> reads as zeros, writes vanish
# The table and partition IDs are the same as on the real disk, so Windows
# recognizes itself. While this is up, the kernel refuses to mount those
# partitions in Linux, and this refuses to start if one is already in use.

need_root
MAP=win11-disk
RUNDIR="${GPU_HANDOFF_RUNDIR:-/run/gpu-handoff}"
EDGE=2048 # sectors (1 MiB) copied at each end of the disk: MBR + GPT

mapped() { dmsetup info "$MAP" >/dev/null 2>&1; }

detach_copy() {
  local l
  while read -r l; do
    if [[ -n "$l" ]]; then losetup -d "$l" 2>/dev/null || true; fi
  done < <(losetup -n -O NAME -j "$RUNDIR/$MAP.edges" 2>/dev/null)
  rm -f "$RUNDIR/$MAP.edges"
}

down() {
  if mapped; then
    dmsetup remove --retry "$MAP" || die "The Windows disk is still in use; is the VM still running?"
  fi
  detach_copy
}

up() {
  local disk name sys total start size p end=0 next table loop part
  [[ -n "${WINDOWS_DISK:-}" ]] || die "No Windows disk is set (chip.gpuHandoff.existingWindows.disk)."
  [[ -b "$WINDOWS_DISK" ]] || die "The Windows disk $WINDOWS_DISK is not there."
  if mapped; then
    [[ "$(dmsetup info -c --noheadings -o open "$MAP" | tr -d ' ')" == 0 ]] || die "The Windows disk is already in use by a VM."
    down
  fi
  disk=$(readlink -f "$WINDOWS_DISK")
  name=$(basename "$disk")
  sys="/sys/class/block/$name"
  [[ -d "$sys" && ! -e "$sys/partition" ]] || die "$WINDOWS_DISK is not a whole disk."
  [[ "$(cat "$sys/queue/logical_block_size")" == 512 ]] || die "Only disks with 512-byte sectors are supported."
  total=$(cat "$sys/size")

  mkdir -p "$RUNDIR"
  detach_copy
  dd if="$disk" of="$RUNDIR/$MAP.edges" bs=512 count=$EDGE status=none
  dd if="$disk" of="$RUNDIR/$MAP.edges" bs=512 skip=$((total - EDGE)) seek=$EDGE count=$EDGE status=none
  chmod 600 "$RUNDIR/$MAP.edges"
  [[ "$(dd if="$RUNDIR/$MAP.edges" bs=512 skip=1 count=1 status=none | head -c 8)" == "EFI PART" ]] || {
    detach_copy
    die "$WINDOWS_DISK has no GPT partition table."
  }

  # Check everything before mapping anything.
  local -a rows=()
  for p in $WINDOWS_PARTITIONS; do
    part=$(lsblk -nrpo NAME,PARTN "$disk" | awk -v n="$p" '$2 == n {print $1}')
    [[ -n "$part" ]] || { detach_copy; die "Partition $p is missing on the Windows disk."; }
    if findmnt -n -S "$part" >/dev/null || grep -q "^$part " /proc/swaps ||
      [[ -n "$(ls "/sys/class/block/$(basename "$part")/holders")" ]]; then
      detach_copy
      die "Linux is using $part; unmount it before starting Windows."
    fi
    rows+=("$(cat "/sys/class/block/$(basename "$part")/start") $(cat "/sys/class/block/$(basename "$part")/size") $part")
  done

  loop=$(losetup --find --show "$RUNDIR/$MAP.edges")
  table="0 $EDGE linear $loop 0"$'\n'
  next=$EDGE
  while read -r start size part; do
    if ((start < next)); then detach_copy; die "Unexpected partition layout at $part."; fi
    if ((start > next)); then table+="$next $((start - next)) zero"$'\n'; fi
    table+="$start $size linear $part 0"$'\n'
    next=$((start + size))
  done < <(printf '%s\n' "${rows[@]}" | sort -n)
  end=$((total - EDGE))
  if ((next > end)); then detach_copy; die "The last Windows partition runs into the backup partition table."; fi
  if ((next < end)); then table+="$next $((end - next)) zero"$'\n'; fi
  table+="$end $EDGE linear $loop $EDGE"

  modprobe -q dm_zero || true
  if ! printf '%s\n' "$table" | dmsetup create "$MAP"; then
    detach_copy
    die "Could not assemble the Windows disk (is one of its partitions in use?)."
  fi
  udevadm settle --timeout=5 || true
  log "Windows disk ready: partitions $WINDOWS_PARTITIONS of $disk as /dev/mapper/$MAP"
}

case "${1:-}" in
  up) up ;;
  down) down ;;
  status)
    if mapped; then dmsetup table "$MAP"; else echo "not assembled"; fi
    ;;
  *)
    echo "usage: windows-disk up|down|status" >&2
    exit 2
    ;;
esac
