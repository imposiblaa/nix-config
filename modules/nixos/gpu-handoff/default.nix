# Hand the RTX 4070 between Linux and a Windows VM without rebooting.
#
# Off by default: set `chip.gpuHandoff.enable = true;` to turn it on.
# Design and the reasons behind each choice: ./README.md
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.chip.gpuHandoff;
  nvidiaBin = config.hardware.nvidia.package.bin;

  common = builtins.readFile ./scripts/common.sh;

  mkScript = name: extraInputs:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs = with pkgs;
        [
          coreutils
          findutils
          gawk
          gnugrep
          gnused
          kmod
          procps
          psmisc
          systemd
          util-linux
          libnotify
          lvm2 # dmsetup
          nvidiaBin
        ]
        ++ extraInputs;
      # SC2317/SC2329/SC2034: shared helpers and variables a given script doesn't use.
      excludeShellChecks = ["SC2317" "SC2329" "SC2034"];
      text = common + builtins.readFile (./scripts + "/${name}.sh");
    };

  # Gets an idle Xwayland to drop the last frames of closed windows (x11-nudge.c).
  x11-nudge = pkgs.runCommandCC "x11-nudge" {buildInputs = [pkgs.libx11];} ''
    mkdir -p $out/bin
    $CC -O2 -Wall -Werror ${./scripts/x11-nudge.c} -lX11 -o $out/bin/x11-nudge
  '';
  release-x11-frames = pkgs.writeShellApplication {
    name = "release-x11-frames";
    runtimeInputs = [x11-nudge pkgs.coreutils pkgs.gnugrep pkgs.procps pkgs.util-linux];
    text = builtins.readFile ./scripts/release-x11-frames.sh;
  };

  gpu-holders = mkScript "gpu-holders" [release-x11-frames];
  gpu-to-host = mkScript "gpu-to-host" [];
  gpu-to-vm = mkScript "gpu-to-vm" [gpu-holders];
  gpu-status = mkScript "gpu-status" [gpu-holders config.virtualisation.libvirtd.package];
  gpu-vbios-dump = mkScript "gpu-vbios-dump" [pkgs.diffutils];
  windows-disk = mkScript "windows-disk" [];
  nv = mkScript "nv" [];
  libvirt-hook = mkScript "libvirt-hook" [gpu-to-vm gpu-to-host windows-disk];

  # win11.xml with the installed Windows' SSD in place of the fresh-install disks,
  # and the laptop's own SMBIOS identity (Windows activation looks at it).
  existingWindowsXml = pkgs.runCommand "win11-existing.xml" {nativeBuildInputs = [pkgs.libxml2];} ''
    sed -e '/BEGIN fresh-install disks/r ${./vm/existing-windows-disk.xml}' \
        -e '/BEGIN fresh-install disks/,/END fresh-install disks/d' \
        -e "/<boot dev='cdrom'\/>/d" \
        -e "s|<boot dev='hd'/>|&\n    <smbios mode='host'/>|" ${./vm/win11.xml} > $out
    xmllint --noout $out
    grep -q /dev/mapper/win11-disk $out
    grep -q "smbios mode='host'" $out
    ! grep -qE "qcow2'|Win11.iso" $out
  '';

  mesaEgl = lib.concatStringsSep ":" [
    "/run/opengl-driver/share/glvnd/egl_vendor.d/50_mesa.json"
    "/run/opengl-driver-32/share/glvnd/egl_vendor.d/50_mesa.json" # 32-bit apps (Steam)
  ];
  # The stock nvidia-offload only flips GLX, so under intelByDefault it would
  # leave EGL and Vulkan apps on Intel. Same name, nv's behaviour.
  nvidia-offload = pkgs.runCommand "nvidia-offload" {} ''
    mkdir -p $out/bin
    ln -s ${lib.getExe nv} $out/bin/nvidia-offload
  '';

  # Guest ACPI table: battery, AC adapter, and the GPU's _ROM method.
  ssdt = pkgs.runCommand "ssdt-xps9530-nvidia.aml" {nativeBuildInputs = [pkgs.acpica-tools];} ''
    cp ${./vm/ssdt-xps9530-nvidia.asl} ssdt.asl
    iasl -ve -p ssdt ssdt.asl
    cp ssdt.aml $out
  '';
in {
  options.chip.gpuHandoff = {
    enable = lib.mkEnableOption "handing the NVIDIA dGPU between the host and a Windows VM";

    gpuAddress = lib.mkOption {
      type = lib.types.str;
      default = "0000:01:00.0";
      description = "PCI address of the NVIDIA dGPU (full form, with domain).";
    };

    gpuId = lib.mkOption {
      type = lib.types.str;
      default = "10de:2820";
      description = "vendor:device ID of the dGPU (RTX 4070 Laptop = 10de:2820; check `lspci -nn`). Only the boot-time fallback uses it.";
    };

    igpuAddress = lib.mkOption {
      type = lib.types.str;
      default = "0000:00:02.0";
      description = "PCI address of the iGPU that drives every display.";
    };

    vmName = lib.mkOption {
      type = lib.types.str;
      default = "win11";
      description = "libvirt domain that gets the dGPU.";
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "cn";
      description = "Desktop user: gets libvirt access, notifications, and the Looking Glass shared memory.";
    };

    intelByDefault = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Make the iGPU the default for EGL, GLX, Vulkan and Hyprland, so nothing opens
        the dGPU unless started with `nv`. Without this, ordinary apps (browsers,
        Electron) quietly hold the dGPU and the switch to the VM refuses.
      '';
    };

    openKernelModule = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Use NVIDIA's open kernel modules (recommended for Ada; the proprietary module is the fallback).";
    };

    returnToHost = lib.mkOption {
      type = lib.types.bool;
      default = true;
      internal = true;
      description = "Give the dGPU back to the host driver when the VM stops (off in the gpu-vfio-at-boot entry).";
    };

    d3coldTimeout = lib.mkOption {
      type = lib.types.ints.positive;
      default = 30;
      description = "Seconds gpu-to-host waits for the dGPU to power off (its cleanest reset) before falling back to a PCI reset.";
    };

    existingWindows = {
      disk = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "/dev/disk/by-id/nvme-eui.0123456789abcdef";
        description = ''
          Whole-disk path of the SSD with an installed Windows, to run that
          Windows in the VM (define /etc/gpu-handoff/win11-existing.xml).
          null: the VM uses its own fresh install instead.
        '';
      };
      partitions = lib.mkOption {
        type = lib.types.listOf lib.types.ints.positive;
        default = [1 2 3 4];
        description = ''
          Partition numbers on that disk that belong to Windows. Only these are
          given to the VM. Leave out anything Linux uses, such as /boot.
        '';
      };
    };

    lookingGlass = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Install the Looking Glass client and create its shared-memory file.";
      };
      package = lib.mkOption {
        type = lib.types.package;
        default = pkgs.looking-glass-client;
        defaultText = lib.literalExpression "pkgs.looking-glass-client";
        description = "Must match the Windows side's version (nixpkgs ships B7; the B8 IDD needs a B8 client).";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    boot.kernelParams = ["intel_iommu=on" "iommu=pt"];
    boot.kernelModules = ["vfio_pci" "vfio_iommu_type1" "vfio"];

    hardware.nvidia = {
      open = lib.mkForce cfg.openKernelModule;
      # RTD3: the dGPU powers off when idle. Needed for battery, and the same
      # power-off path is the reset gpu-to-host relies on.
      powerManagement.finegrained = lib.mkDefault true;
      # The dGPU drives no outputs; an fbdev console on it only pins nvidia_drm.
      moduleParams.nvidia-drm.fbdev = lib.mkForce 0;
    };

    environment.etc."gpu-handoff.conf".text = ''
      GPU=${lib.escapeShellArg cfg.gpuAddress}
      VM_NAME=${lib.escapeShellArg cfg.vmName}
      DESKTOP_USER=${lib.escapeShellArg cfg.user}
      D3COLD_TIMEOUT=${toString cfg.d3coldTimeout}
      HEALTH_TIMEOUT=30
      RETURN_TO_HOST=${if cfg.returnToHost then "1" else "0"}
      WINDOWS_DISK=${lib.escapeShellArg (toString cfg.existingWindows.disk)}
      WINDOWS_PARTITIONS=${lib.escapeShellArg (lib.concatMapStringsSep " " toString cfg.existingWindows.partitions)}
    '';

    environment.etc."gpu-handoff/ssdt-xps9530-nvidia.aml".source = ssdt;
    environment.etc."gpu-handoff/win11.xml".source = ./vm/win11.xml;
    environment.etc."gpu-handoff/win11-existing.xml" = lib.mkIf (cfg.existingWindows.disk != null) {source = existingWindowsXml;};

    environment.systemPackages =
      [gpu-holders gpu-to-vm gpu-to-host gpu-status gpu-vbios-dump windows-disk nv]
      ++ lib.optional cfg.intelByDefault nvidia-offload
      ++ lib.optional cfg.lookingGlass.enable cfg.lookingGlass.package;

    # iGPU by default. `nv <app>` flips these for one program.
    hardware.nvidia.prime.offload.enableOffloadCmd = lib.mkIf cfg.intelByDefault (lib.mkForce false);

    environment.sessionVariables = lib.mkIf cfg.intelByDefault {
      __EGL_VENDOR_LIBRARY_FILENAMES = mesaEgl;
      __GLX_VENDOR_LIBRARY_NAME = "mesa";
      VK_LOADER_DRIVERS_SELECT = "*intel*";
      # Aquamarine (Hyprland) opens every DRM card unless pinned. The udev symlink
      # avoids the colons in /dev/dri/by-path names, which break its parser.
      AQ_DRM_DEVICES = "/dev/dri/igpu";
    };
    services.udev.extraRules = ''
      SUBSYSTEM=="drm", KERNEL=="card[0-9]*", KERNELS=="${cfg.igpuAddress}", SYMLINK+="dri/igpu"
    '';

    virtualisation.libvirtd = {
      enable = true;
      qemu.swtpm.enable = true; # Windows 11 wants a TPM
      # "suspend" would try to save the VM's state to disk, which can't work
      # with a passed-through GPU. Shut Windows down cleanly instead.
      onShutdown = "shutdown";
      shutdownTimeout = 120;
      hooks.qemu.gpu-handoff = lib.getExe libvirt-hook;
    };
    programs.virt-manager.enable = true;
    users.users.${cfg.user}.extraGroups = ["libvirtd" "kvm"];

    systemd.tmpfiles.rules =
      [
        # Put your vBIOS dump here as rtx4070-xps9530.rom (see vm/README.md).
        "d /var/lib/libvirt/vbios 0755 root root -"
        "d /var/lib/libvirt/images 0711 root root -"
        "L+ /var/lib/libvirt/images/virtio-win.iso - - - - ${pkgs.virtio-win.src}"
        # Start libvirt's NAT network by itself; without it the VM refuses to start.
        "d /var/lib/libvirt/qemu/networks/autostart 0755 root root -"
        "L+ /var/lib/libvirt/qemu/networks/autostart/default.xml - - - - /var/lib/libvirt/qemu/networks/default.xml"
      ]
      ++ lib.optional cfg.lookingGlass.enable
      "f /dev/shm/looking-glass 0660 ${cfg.user} qemu-libvirtd -";

    # Fallback boot entry: vfio-pci claims the dGPU before nvidia can, for when
    # the live switch misbehaves. Pick "gpu-vfio-at-boot" in GRUB.
    specialisation.gpu-vfio-at-boot.configuration = {
      system.nixos.tags = ["gpu-vfio"];
      # The point of this entry is never running the live switch: keep the
      # dGPU on vfio-pci after the VM too.
      chip.gpuHandoff.returnToHost = false;
      boot.extraModprobeConfig = ''
        options vfio-pci ids=${cfg.gpuId}
        softdep nvidia pre: vfio-pci
      '';
      boot.initrd.kernelModules = ["vfio_pci" "vfio_iommu_type1" "vfio"];
    };
  };
}
