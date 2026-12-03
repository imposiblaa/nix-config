# The Windows VM

## 1. Get the vBIOS (once)

A muxless laptop GPU's driver reads its vBIOS from ACPI, which a VM doesn't
have, so we hand it over as a file: `/var/lib/libvirt/vbios/rtx4070-xps9530.rom`.

**From your Windows install (easiest).** The NVIDIA driver keeps a copy in the
registry. In an **admin** PowerShell:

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

Alternatives: on Linux, `sudo tests/probe.sh` shows whether the PCI ROM BAR
holds it (copy it with `echo 1 > …/rom; cat …/rom > file; echo 0 > …/rom`), or
extract it from a Dell BIOS update with VBiosFinder.

Check it: the file starts with `55 aa`, and `rom-parser` (or a hex search for
`PCIR`) shows vendor `10de`, device `2860`. Then:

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
sudo virsh net-autostart default && sudo virsh net-start default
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

Possible later, and appealing: Fusion is already installed and signed in, and the
same Windows still boots bare-metal. Do the fresh VM first, since a broken
experiment there costs nothing.

- **Pass the whole Windows NVMe** (not a partition): replace the qcow2 `<disk>` with
  a `<hostdev>` for that NVMe controller. It must be alone in its IOMMU group
  (`tests/probe.sh`) and never mounted on Linux while the VM runs.
- **Its boot files must be on that SSD.** `tests/probe.sh` shows which disk holds
  "Windows Boot Manager". If they're on the Linux SSD's EFI partition, the VM can't boot it.
- **BitLocker / Device Encryption:** the VM's TPM is a different TPM, so Windows will
  ask for the recovery key. Have it first (aka.ms/myrecoverykey), or suspend
  BitLocker before the first VM boot.
- **Activation:** add `<sysinfo type='smbios' mode='host'/>` and
  `<smbios mode='host'/>` (inside `<os>`) so the VM shows the laptop's identity. It may
  still ask to reactivate; a digital license on your Microsoft account handles that.
- **Fast Startup and hibernation off**, always: a hibernated Windows booted in the
  other mode can corrupt its disk.
- Dell services (SupportAssist, Optimizer) may complain inside the VM; disable them
  if so.

## Troubleshooting

- **Code 43:** check the subsystem ID override, that the vBIOS file is right, and that
  Windows sees a battery (Settings shows "100%, plugged in"). The ACPI table's GPU
  path assumes the root port at guest `00:1c.0`; don't let virt-manager move it.
- **Installer says no compatible hardware:** the hardware ID shows `SUBSYS_00000000`,
  so the subsystem override didn't apply.
- **VM won't start, "in use":** `gpu-holders` lists who has the 4070.
- **4070 doesn't come back after the VM:** `journalctl -t gpu-handoff`, and
  `dmesg | grep NVRM`. Try `openKernelModule = false;` (proprietary module).
