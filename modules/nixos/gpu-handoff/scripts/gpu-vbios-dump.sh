# gpu-vbios-dump [output-file]: save the RTX 4070's vBIOS from Linux, without booting Windows.
#
# On this laptop the firmware copies the vBIOS into reserved memory at boot, and
# the ACPI _ROM method serves it to the driver from there. This finds that
# memory in the ACPI tables and reads the same bytes. It only reads.
#
# The kernel hides that memory unless it was booted with `iomem=relaxed`, so do
# this once: in GRUB press e on the normal entry, add ` iomem=relaxed` to the end of the
# `linux` line, boot with Ctrl-X. The setting is gone at the next boot.
# (Don't reach for the phram module instead: it crashes in kernel 7.1.4.)

need_root
out="${1:-/var/lib/libvirt/vbios/rtx4070-xps9530.rom}"
tables="$SYSFS/firmware/acpi/tables"
mem="$DEVFS/mem"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

u16() { od -An -v -tu2 -j "$2" -N2 "$1" | tr -d ' '; }
u32() { od -An -v -tu4 -j "$2" -N4 "$1" | tr -d ' '; }
fail() { echo "gpu-vbios-dump: $*" >&2; exit 1; }

# OperationRegion (VBOR, SystemMemory, <address>, <length>), as compiled AML:
# 5B 80 "VBOR" 00 0C <address:4> 0C <length:4>
addr="" len=""
for t in "$tables"/DSDT "$tables"/SSDT*; do
  [[ -f "$t" ]] || continue
  cat "$t" > "$tmp/table"
  off=$(LC_ALL=C grep -obUaP '\x5b\x80VBOR\x00\x0c.{4}\x0c' "$tmp/table" 2>/dev/null | head -1 | cut -d: -f1) || true
  [[ -n "$off" ]] || continue
  addr=$(u32 "$tmp/table" $((off + 8)))
  len=$(u32 "$tmp/table" $((off + 13)))
  break
done
[[ -n "$addr" ]] || fail "no vBIOS region (VBOR) in this machine's ACPI tables."
if ((len < 1028 || len > 2097152)); then fail "implausible vBIOS region length $len."; fi

if ! dd if="$mem" of="$tmp/region" bs=4096 iflag=skip_bytes,count_bytes,fullblock \
  skip="$addr" count="$len" status=none 2>/dev/null; then
  fail "the kernel refused to show that memory. Boot once with iomem=relaxed added to the kernel line (GRUB: press e, add it to the end of the 'linux' line, Ctrl-X), then run this again."
fi
[[ "$(stat -c%s "$tmp/region")" == "$len" ]] || fail "short read of the vBIOS region."

# First 4 bytes: the vBIOS size. Then the image.
size=$(u32 "$tmp/region" 0)
if ((size < 1024 || size > len - 4)); then fail "implausible vBIOS size $size."; fi
tail -c +5 "$tmp/region" | head -c "$size" > "$tmp/rom" || true

[[ "$(u16 "$tmp/rom" 0)" == 43605 ]] || fail "the image doesn't start with 55 AA."
pcir=$(u16 "$tmp/rom" 24)
[[ "$(dd if="$tmp/rom" bs=1 skip="$pcir" count=4 status=none | tr -d '\0')" == PCIR ]] || fail "no PCIR header in the image."
id=$(printf '%04x:%04x' "$(u16 "$tmp/rom" $((pcir + 4)))" "$(u16 "$tmp/rom" $((pcir + 6)))")
want="$(sed 's/^0x//' "$DEV/vendor"):$(sed 's/^0x//' "$DEV/device")"
[[ "$id" == "$want" ]] || fail "the image is for $id, but the GPU is $want."

mkdir -p "$(dirname "$out")"
if [[ -e "$out" ]] && ! cmp -s "$tmp/rom" "$out"; then
  mv "$out" "$out.old"
  echo "Kept the previous file as $out.old"
fi
install -m 0644 "$tmp/rom" "$out"
echo "Saved $size bytes for $id to $out"
