#!/usr/bin/env bash
# Checks gpu-vbios-dump against a made-up ACPI table and memory image. Runs anywhere.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
G=0000:01:00.0; dev="$w/sys/bus/pci/devices/$G"
mkdir -p "$w/sys/firmware/acpi/tables" "$dev" "$w/dev"
echo "GPU=$G" > "$w/conf"; echo 0x10de > "$dev/vendor"; echo 0x2860 > "$dev/device"
python3 - "$w" <<'PY'
import os, struct, sys
w = sys.argv[1]; addr, length = 0x3018, 0x40004
rom = bytearray(os.urandom(0x40000)); rom[0:2] = b"\x55\xaa"; rom[0x18:0x1a] = struct.pack("<H", 0x40)
rom[0x40:0x48] = b"PCIR" + struct.pack("<HH", 0x10de, 0x2860)
open(f"{w}/want.rom", "wb").write(rom)
open(f"{w}/dev/mem", "wb").write(os.urandom(addr) + struct.pack("<I", len(rom)) + rom + os.urandom(5000))
aml = b"\x5b\x80VBOR\x00\x0c" + struct.pack("<I", addr) + b"\x0c" + struct.pack("<I", length)
t = f"{w}/sys/firmware/acpi/tables"
open(f"{t}/DSDT", "wb").write(b"DSDT" + os.urandom(999)); open(f"{t}/SSDT12", "wb").write(b"SSDT\nVBOR\n" + os.urandom(77) + aml + os.urandom(99))
PY
run() { GPU_HANDOFF_CONF="$w/conf" GPU_HANDOFF_SYSFS="$w/sys" GPU_HANDOFF_DEVFS="$w/dev" \
  bash -euo pipefail <(cat "$here/../scripts/common.sh" "$here/../scripts/gpu-vbios-dump.sh") "$w/out/got.rom" 2>&1; }
run | grep -q '10de:2860' && cmp "$w/want.rom" "$w/out/got.rom" && echo "PASS finds and saves the exact image" || { echo "FAIL dump"; exit 1; }
echo 0x1234 > "$dev/device"; ! run >/dev/null && echo "PASS refuses an image for another GPU" || { echo "FAIL id"; exit 1; }
echo 0x2860 > "$dev/device"; mv "$w/dev/mem" "$w/mem"; mkdir "$w/dev/mem"
out=$(run) && { echo "FAIL unreadable"; exit 1; }; grep -q 'iomem=relaxed' <<<"$out" && echo "PASS says how to unlock the memory" || { echo "FAIL advice"; exit 1; }
