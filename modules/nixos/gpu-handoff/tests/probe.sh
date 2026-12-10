#!/usr/bin/env bash
# Read-only (it only toggles the GPU ROM BAR on and back off to peek at it): prints what the gpu-handoff plan needs to know about this laptop.
# Changes nothing. Run with sudo for the full output:  sudo ./probe.sh > probe.txt
# fuser (psmisc) and efibootmgr aren't on a stock NixOS PATH: re-run inside a nix shell that has them.
if [[ -z "${PROBE_IN_SHELL:-}" ]] && ! { command -v fuser && command -v efibootmgr; } >/dev/null 2>&1; then
  PROBE_IN_SHELL=1 exec nix --extra-experimental-features 'nix-command flakes' shell nixpkgs#psmisc nixpkgs#efibootmgr nixpkgs#pciutils -c bash "$0" "$@"
fi
D=/sys/bus/pci/devices/0000:01:00.0
section() { printf '\n## %s\n' "$1"; }
section system; uname -r; nixos-version 2>/dev/null; cat /proc/cmdline
section "GPU 01:00.0"; lspci -nnk -s 01:00.0
lspci -vvv -s 01:00.0 2>/dev/null | grep -iE 'Subsystem|FLReset|PowerManagement|LnkCap:|ACS|Expansion ROM'
section "root port 00:01.0"; lspci -vvv -s 00:01.0 2>/dev/null | grep -iE 'ACS|SltCap|LnkCap:'
section "IOMMU groups"
for g in /sys/kernel/iommu_groups/*; do echo "group ${g##*/}: $(ls "$g/devices" | tr '\n' ' ')"; done
section "GPU power and reset"
for f in reset_method power_state d3cold_allowed power/control power/runtime_status firmware_node/path; do echo "$f: $(cat "$D/$f" 2>&1)"; done
ls "$D/firmware_node/" 2>&1
section "NVIDIA driver"
cat /proc/driver/nvidia/version 2>&1
for p in modeset fbdev; do echo "nvidia_drm.$p: $(cat /sys/module/nvidia_drm/parameters/$p 2>&1)"; done
cat /proc/driver/nvidia/params 2>/dev/null | grep -iE 'DynamicPower|EnableGpuFirmware'
lsmod | grep -E '^(nvidia|vfio|i915|xe|kvmfr)'
section "who holds the GPU"; fuser -v /dev/nvidia* /dev/dri/* 2>&1
section "CPU layout (P/E cores)"; lscpu -e=CPU,CORE,MAXMHZ 2>&1
section "disks (where Windows and its boot files live)"; lsblk -o NAME,SIZE,FSTYPE,PARTTYPENAME,MOUNTPOINTS 2>&1
efibootmgr -v 2>&1 | head -20
for n in /sys/class/nvme/nvme*; do echo "$(basename "$n"): $(cat "$n/model") at $(basename "$(readlink -f "$n/device")")"; done
section "vBIOS via PCI ROM BAR (often empty on muxless laptops)"
if [[ -w "$D/rom" ]]; then
  echo 1 > "$D/rom"; head -c 2 "$D/rom" 2>&1 | od -An -tx1; echo 0 > "$D/rom"
else echo "(needs sudo)"; fi
section "kernel log"; dmesg 2>/dev/null | grep -iE 'DMAR|IOMMU|NVRM|vfio' | tail -40
