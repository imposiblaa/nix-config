# gpu-handoff: the RTX 4070 between Linux and a Windows VM, no reboot

Linux keeps every screen on the Intel iGPU. The RTX 4070 serves Linux apps that
ask for it (`nv <app>`) until the Windows VM starts; then it goes to the VM, and
comes back when Windows shuts down.

**Status:** steps 1-4 of [the test plan](#test-plan) passed on the laptop (Dec 10):
20+ clean round trips. On Dec 29 a Linux VM took the 4070 through the same hook and VM
definition, ran its NVIDIA driver and a compute load, and gave it back, 11 times out of 11.
Nothing with Windows in the VM has been tried yet.

## Turn it on

In `nixos/configuration.nix`:

```nix
chip.gpuHandoff.enable = true;
```

then `sudo nixos-rebuild switch --flake .#Chip` and reboot (IOMMU and module
options only apply at boot). Options are in `default.nix`; the defaults fit this
XPS 15 9530. Check `gpuAddress`, `gpuId` and `vmName` against `tests/probe.sh`.

What enabling it changes:

| Change | Why |
|---|---|
| `intel_iommu=on iommu=pt` | VFIO needs the IOMMU |
| NVIDIA open kernel modules (`openKernelModule`) | Recommended for Ada; the 2026 PRIME+VFIO guides require them |
| RTD3 (`powerManagement.finegrained`) | dGPU powers off when idle: battery, and the power-cut reset used after the VM |
| `nvidia-drm.fbdev=0` | The dGPU drives no outputs; an fbdev console on it only pins `nvidia_drm` |
| Intel-only EGL/GLX/Vulkan defaults, `AQ_DRM_DEVICES=/dev/dri/igpu` | Otherwise browsers, Electron apps and Hyprland quietly hold the dGPU and the switch refuses |
| libvirt + swtpm + virt-manager, hook for `vmName` | Starting the VM does the handoff |
| `onShutdown = "shutdown"` | Saving a VM with a passed-through GPU can't work |
| GRUB entry `gpu-vfio-at-boot` | Fallback: vfio-pci claims the dGPU at boot |

## Use

| | |
|---|---|
| Start the VM in virt-manager | The hook hands the 4070 over first. If anything holds it, the VM doesn't start and a notification names the apps |
| Shut Windows down | The 4070 returns to Linux by itself (after a few seconds of power-off) |
| `nv <app>` (or `nvidia-offload <app>`) | Run one Linux program on the 4070 (PRIME offload). Everything else uses Intel, Steam and games included unless started with `nv` |
| `gpu-status` | Driver, power state, holders, VM state |
| `gpu-holders` | What holds the 4070 |
| `sudo gpu-vbios-dump` | Save the 4070's vBIOS for the VM, from Linux (once; see `vm/README.md`) |
| `sudo gpu-to-vm [--kill]`, `sudo gpu-to-host` | Manual switching (`--kill` closes holders) |

Status-bar widgets that poll the GPU (nvidia-smi/NVML) hold it too. Make them
skip the GPU unless `gpu-status` says `nvidia`.

## How the handoff works, and the rules it keeps

1. **Never sysfs-unbind `nvidia`.** With anything holding the GPU, the unbind
   blocks forever, and NVIDIA bug
   [#1374](https://github.com/NVIDIA/open-gpu-kernel-modules/issues/1374) can
   block it even after the holder exits. That is a reboot. So `gpu-to-vm`
   refuses while anything holds the GPU, then **unloads** the NVIDIA modules
   (`modprobe -r` says "in use" instead of blocking), and only then binds vfio-pci.
   That's also why the VM uses `managed='no'`: libvirt's managed mode would do
   the unbind.
2. **Reset by cutting power.** After Windows, `gpu-to-host` waits for vfio-pci to
   put the idle GPU into D3cold (ACPI powers it off), then loads `nvidia`. That
   avoids GSP refusing a GPU left in a dirty state ("WPR2 already up"). Without
   D3cold it falls back to a PCI reset; if the driver still won't start, it tries
   one PCI remove/rescan and otherwise tells you to reboot. Linux keeps running on
   Intel either way.
3. **No sleep while the VM runs.** The hook holds a sleep and lid-switch inhibitor.
   (`systemd-inhibit --list` shows it; the hook logs if it didn't start.)
4. **Shut Windows down cleanly.** A forced stop is what leaves the GPU dirty.
5. **One switch at a time.** `gpu-to-vm` and `gpu-to-host` share a lock, so starting
   the VM again while the GPU is still on its way back waits instead of racing it.

## Test plan

Stop at the first failure; each step is cheap.

1. `sudo tests/probe.sh > probe.txt`: GPU alone in its IOMMU group, reset methods, D3cold.
2. Enable, rebuild, reboot. Use the desktop, browser and bar normally, then
   `gpu-holders` should print nothing.
3. `sudo gpu-to-vm && sudo gpu-to-host`, 20 times, with `nv nvidia-smi` (or a small
   CUDA job) between rounds. **This answers the driver-handoff question.**
4. Start a CUDA job, run `sudo gpu-to-vm`: it must refuse cleanly.
5. Windows VM (`vm/README.md`): driver installs, no Code 43.
6. VM start → Windows shutdown → `nv nvidia-smi`, 10 times: the GPU comes back.
7. Looking Glass and Fusion 360.
8. Guest reboots ×10, then one forced stop, and check how `gpu-to-host` recovers.

Tests that run anywhere:

- `python3 tests/simulate.py`: the switch scripts against a simulated kernel
  (holders, refusing modules, GPU that won't come back, hooks).
- `sudo tests/windows-disk.sh`: the installed-Windows disk on a made-up SSD: `/boot` and the
  real partition table survive anything the VM writes.
- `tests/vbios-dump.sh`: `gpu-vbios-dump` against a made-up ACPI table and memory.
- `tests/acpi-rom/run.sh [vbios.rom]`: boots a tiny QEMU guest with the VM's PCIe
  layout and checks that the SSDT's `_ROM` returns the vBIOS byte for byte.

## If the live switch breaks

Pick **gpu-vfio-at-boot** in GRUB: vfio-pci owns the dGPU from boot and keeps it
after the VM (no live switching at all), the VM works, and Linux runs on Intel only. Then `journalctl -t gpu-handoff` says what failed.

## Files

- `default.nix`: the module
- `scripts/`: `gpu-to-vm`, `gpu-to-host`, `gpu-holders`, `gpu-status`, `gpu-vbios-dump`, `windows-disk`, `nv`, the libvirt hook (`common.sh` is shared),
  `release-x11-frames` with `x11-nudge.c` (gets Xwayland to drop closed apps' last frames)
- `vm/win11.xml`, `vm/ssdt-xps9530-nvidia.asl`, `vm/README.md`: the Windows VM
- `tests/`: `simulate.py`, `acpi-rom/`, `probe.sh`
