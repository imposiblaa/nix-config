# The Windows VM

## 1. Get the vBIOS (once)

A muxless laptop GPU's driver reads its vBIOS from ACPI, which a VM doesn't
have, so we hand it over as a file: `/var/lib/libvirt/vbios/rtx4070-xps9530.rom`.

**From Linux.** At boot the firmware copies the vBIOS into reserved memory, which is
where the ACPI method above reads it. The kernel hides that memory unless booted with
`iomem=relaxed`, so once: in GRUB press `e` on the normal entry, add ` iomem=relaxed` to the end of
the `linux` line, Ctrl-X, then

```bash
sudo gpu-vbios-dump     # checks it and saves it to the path above
```

**From your Windows install.** The NVIDIA driver keeps a copy in the registry. In an **admin** PowerShell:

```powershell
$base = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
Get-ChildItem $base -ErrorAction SilentlyContinue | ForEach-Object {
  $s = Join-Path $_.PSPath 'Session'
  if (Test-Path $s) {
    $k = Get-Item $s
    foreach ($n in $k.GetValueNames()) {
      $v = $k.GetValue($n)
      if ($v -is [byte[]] -and $v.Length -ge 65536 -and $v[0] -eq 0x55 -and $v[1] -eq 0xAA) {
        $out = "$env:USERPROFILE\Desktop\rtx4070-xps9530.rom"
        [IO.File]::WriteAllBytes($out, $v)
        "Saved $($v.Length) bytes from $($k.Name)\$n to $out"
      }
    }
  }
}
```

The PCI ROM BAR doesn't hold it on this laptop (I/O error), and neither does Dell's BIOS
update (checked in 1.29.0).

Check it: the file starts with `55 aa`, and `rom-parser` (or a hex search for
`PCIR`) shows vendor `10de`, device `2820`. Then:

```bash
sudo install -m 0644 rtx4070-xps9530.rom /var/lib/libvirt/vbios/
```

## 2. Define the VM

```bash
cp /etc/gpu-handoff/win11.xml ~/win11.xml   # then fix the CHECK lines:
#   Subsystem ID: lspci -nnk -s 01:00.0  ->  "Subsystem: Dell Device [1028:XXXX]"
#   CPU pinning:  lscpu -e  (P-core threads are normally CPUs 0-11)
sudo qemu-img create -f qcow2 /var/lib/libvirt/images/win11.qcow2 200G
# Windows 11 ISO from microsoft.com -> /var/lib/libvirt/images/Win11.iso
# (virtio-win.iso is linked there by the module)
# libvirt's "default" network starts by itself (the module sets that up)
sudo virsh define ~/win11.xml
```

## 3. Install Windows

1. Start it in virt-manager. The hook hands the 4070 over; the installer shows in
   the QXL window.
2. At "Where do you want to install Windows?", **Load driver**, then
   `virtio-win` → `viostor\w11\amd64`.
3. After setup, run `virtio-win-guest-tools.exe` from the virtio-win drive (network,
   guest agent, SPICE tools). **Untick "QEMU FwCfg"** in its installer (or disable
   "QEMU FwCfg Device" in Device Manager): it uses the same fw_cfg channel the
   vBIOS is read through, and reading both at once corrupts the vBIOS read.
4. Install the NVIDIA notebook driver (Windows Update or nvidia.com). Device
   Manager should show the RTX 4070 with **no Code 43**, and its hardware ID
   `SUBSYS_0BEB1028` (not `SUBSYS_00000000`). If you get Code 43, see Troubleshooting.
5. Turn off Fast Startup (`powercfg /h off` in an admin prompt).

## 4. Display: Looking Glass

The 4070 has no outputs, so Windows needs a virtual monitor on it.

- **B7 (matches nixpkgs' client today):** install the Looking Glass B7 *host* in
  Windows, plus a virtual display driver (e.g. VirtualDrivers/Virtual-Display-Driver),
  set to render on the NVIDIA GPU. On Linux run `looking-glass-client`.
- **B8 (rc1, Nov 2026):** its Indirect Display Driver replaces the host app and the
  virtual display driver. It needs a B8 client, so override
  `chip.gpuHandoff.lookingGlass.package` once nixpkgs has B8 (or package it).

When it works, replace the QXL `<video>` with `<model type='none'/>` so the 4070 is
Windows' only real GPU.

USB devices (FPGA/JTAG programmers, a 3D mouse for Fusion): add them as USB host
devices with `startupPolicy='optional'`, or redirect them through SPICE.

## Using the Windows you already have (its own SSD)

Fusion is already installed and signed in there, and the same Windows still boots
bare-metal. Off until you set the disk. **Not yet tried with a real Windows.**

```nix
chip.gpuHandoff.existingWindows.disk = "/dev/disk/by-id/nvme-eui.…";  # ls -l /dev/disk/by-id
# chip.gpuHandoff.existingWindows.partitions = [1 2 3 4];             # p5 is Linux's /boot
```

Rebuild, then `sudo virsh define /etc/gpu-handoff/win11-existing.xml` (same `win11` VM as
above, with the SSD instead of the fresh-install disks and the laptop's SMBIOS identity).

**What the VM gets.** Not the SSD itself: Linux's `/boot` is on it (`nvme0n1p5`), and
both SSDs share an IOMMU group behind Intel VMD, so it can't be passed as a PCI device.
The hook runs `windows-disk`, which assembles `/dev/mapper/win11-disk`: the real
partitions 1-4, a throwaway copy of the partition table, and zeros everywhere else.
Whatever Windows does, `/boot` and the real partition table can't change. Linux can't mount
the Windows partitions while it's up, and it refuses to start if one is mounted.

**Before the first start, in Windows booted normally:**

1. **BitLocker is on for C:.** Its key is sealed to the laptop's TPM, and the VM has a
   different one. Save the recovery key (aka.ms/myrecoverykey). Then either suspend it
   for good, `manage-bde -protectors -disable C: -RebootCount 0` (the disk is then
   readable by anyone who has the laptop), or keep it and expect to type the recovery key,
   possibly again each time you change between the VM and bare metal.
2. **Fast Startup and hibernation off:** `powercfg /h off`, then a full shutdown. A
   hibernated Windows booted the other way can corrupt its disk.
3. Know the account **password**: a PIN is tied to the TPM too and won't work in the VM.
4. Have a **backup** of anything on C: you can't lose.

**On the first start** Windows sees a SATA disk instead of the laptop's VMD. If it stops with
`INACCESSIBLE_BOOT_DEVICE`, let it reach the recovery menu and start Safe Mode once; that turns the
built-in SATA driver on. If the VM doesn't find Windows at all, pick
`\EFI\Microsoft\Boot\bootmgfw.efi` in its firmware menu (Boot Maintenance Manager, Boot From
File). It may ask to reactivate: a digital license on your Microsoft account
handles that. Dell services (SupportAssist, Optimizer) may complain; disable them if so.

## Troubleshooting

- **"nvidia_drm is still in use" after an `nv` app closed, with no app listed:** something
  still has a frame the 4070 drew (a shared dma-buf, which no device file shows; `sudo cat
  /sys/kernel/debug/dma_buf/bufinfo` lists it with exporter `drm`). For X11 apps that is Xwayland:
  when idle it keeps the last frames of a closed app. `gpu-holders` and `gpu-to-vm` now make it
  let go by themselves (`release-x11-frames`, reasons in `scripts/x11-nudge.c`). Wayland apps
  (eglgears, vkcube) left nothing behind. If the message still shows up, log out and back in.
  (`pkill Xwayland` does nothing: Hyprland starts it with SIGTERM blocked.)
- **Code 43:** check the subsystem ID override, that the vBIOS file is right, and that
  Windows sees a battery (Settings shows "100%, plugged in"). The ACPI table's GPU
  path assumes the root port at guest `00:1c.0`; don't let virt-manager move it.
- **Installer says no compatible hardware:** the hardware ID shows `SUBSYS_00000000`,
  so the subsystem override didn't apply.
- **VM won't start, "in use":** `gpu-holders` lists who has the 4070.
- **4070 doesn't come back after the VM:** `journalctl -t gpu-handoff`, and
  `dmesg | grep NVRM`. Try `openKernelModule = false;` (proprietary module).
