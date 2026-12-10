#!/usr/bin/env bash
# Boot a tiny Linux guest in QEMU with the VM's PCIe layout and the guest SSDT,
# then read the vBIOS back through ACPI _ROM exactly as a driver would, and
# compare CRCs with the file. Needs: qemu-system-x86_64, iasl, busybox (static),
# and headers for the running kernel (the guest boots the host's own kernel).
#   ./run.sh [rom-file]     (default: a random 1 MiB test image)
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
kver=$(uname -r)
rom=${1:-$work/test.rom}
[[ -f "$rom" ]] || { head -c 1048576 /dev/urandom > "$rom"; printf '\x55\xaa' | dd of="$rom" conv=notrunc status=none; }

iasl -ve -p "$work/ssdt" "$here/../../vm/ssdt-xps9530-nvidia.asl" >/dev/null
mkdir -p "$work/mod" "$work/initrd/bin" "$work/initrd/proc" "$work/initrd/sys" "$work/initrd/dev"
cp "$here/romtest.c" "$here/Makefile" "$work/mod/"
make -s -C "/lib/modules/$kver/build" M="$work/mod" modules
cp "$(command -v busybox)" "$work/initrd/bin/busybox"
cp "$work/mod/romtest.ko" "$work/initrd/"
kernel=${KERNEL:-/boot/vmlinuz-$kver}
if [[ ! -r "$kernel" ]]; then sudo cat "$kernel" > "$work/vmlinuz"; kernel=$work/vmlinuz; fi
size=$(stat -c%s "$rom")
cat > "$work/initrd/init" <<INIT
#!/bin/busybox sh
/bin/busybox --install -s /bin
mount -t proc proc /proc; mount -t sysfs sys /sys; mount -t devtmpfs dev /dev
echo ===BEGIN===
ls /sys/class/power_supply
insmod /romtest.ko full_size=$size
dmesg | grep -E "ROMTEST|AE_|ACPI Error"
echo ===END===
poweroff -f
INIT
chmod +x "$work/initrd/init"
(cd "$work/initrd" && find . | cpio -o -H newc 2>/dev/null | gzip > "$work/initrd.gz")
kvm=(); [[ -w /dev/kvm ]] && kvm=(-enable-kvm -cpu host)
qemu-system-x86_64 "${kvm[@]}" -M q35 -m 1024 -nographic -no-reboot \
  -kernel "$kernel" -initrd "$work/initrd.gz" -append "console=ttyS0 quiet panic=-1" \
  -device pcie-root-port,id=rp1,bus=pcie.0,addr=0x1c.0,chassis=1,port=0x10 \
  -device e1000e,bus=rp1,addr=0x0,romfile= \
  -acpitable "file=$work/ssdt.aml" -fw_cfg "name=opt/com.imposiblaa/nvidia-rom,file=$rom" \
  | sed -n '/===BEGIN===/,/===END===/p'
python3 -c "import zlib,sys; d=open(sys.argv[1],'rb').read(); print('expected: off=0 crc=%08x  full crc=%08x' % (zlib.crc32(d[:4096]), zlib.crc32(d)))" "$rom"
