# This is your system's configuration file.
# Use this to configure your system environment (it replaces /etc/nixos/configuration.nix)
{
  inputs,
  lib,
  config,
  pkgs,
  ...
}: {
  # You can import other NixOS modules here
  imports = [
    # If you want to use modules your own flake exports (from modules/nixos):
    # inputs.self.nixosModules.example

    # Or modules from other flakes (such as nixos-hardware):
    # inputs.hardware.nixosModules.common-cpu-amd
    # inputs.hardware.nixosModules.common-ssd

    # You can also split up your configuration and import pieces of it here:
    # ./users.nix

    # Import your generated (nixos-generate-config) hardware configuration

    #../modules/nixos/awesomewm.nix
    ../modules/nixos/nvidia.nix
    ../modules/nixos/gpu-handoff
    ../modules/nixos/stylix.nix
    ../modules/nixos/hyprland.nix

    ../modules/nixos/vim.nix
    ../modules/nixos/eduroam.nix

    ./hardware-configuration.nix
  ];

  nixpkgs = {
    # You can add overlays here
    overlays = [
      # Add overlays your own flake exports (from overlays and pkgs dir):
      inputs.self.overlays.additions
      inputs.self.overlays.modifications
      inputs.self.overlays.unstable-packages

      # You can also add overlays exported from other flakes:
      # neovim-nightly-overlay.overlays.default

      # Or define it inline, for example:
      # (final: prev: {
      #   hi = final.hello.overrideAttrs (oldAttrs: {
      #     patches = [ ./change-hello-to-hi.patch ];
      #   });
      # })
    ];
    # Configure your nixpkgs instance
    config = {
      # Disable if you don't want unfree packages
      allowUnfree = true;
    };
  };

  nix = let
    flakeInputs = lib.filterAttrs (_: lib.isType "flake") inputs;
  in {
    settings = {
      # Enable flakes and new 'nix' command
      experimental-features = "nix-command flakes";
      # Opinionated: disable global registry
      flake-registry = "";
      # Workaround for https://github.com/NixOS/nix/issues/9574
      nix-path = config.nix.nixPath;
    };
    # Opinionated: disable channels
    channel.enable = false;

    # Opinionated: make flake registry and nix path match flake inputs
    registry = lib.mapAttrs (_: flake: {inherit flake;}) flakeInputs;
    nixPath = lib.mapAttrsToList (n: _: "${n}=flake:${n}") flakeInputs;
  };

  # Use the systemd-boot EFI boot loader.
  boot.loader = {
    efi.canTouchEfiVariables = true;
    grub = {
      enable = true;
      device = "nodev";
      efiSupport = true;

      useOSProber = true;
      default = "saved";

      fontSize = 96;
      gfxmodeEfi = "1280x1024";
    };
  };

  boot.kernelPackages = pkgs.linuxPackages_latest;

  # Hand the RTX 4070 between Linux and a Windows VM without rebooting.
  # See modules/nixos/gpu-handoff/README.md before turning this on.
  chip.gpuHandoff.enable = false;

  networking.hostName = "Chip"; # Define your hostname.
  networking.networkmanager.enable = true; # Easiest to use and most distros use this by default.

  time.timeZone = "America/Los_Angeles";
  # Dual-booting with Windows: Windows keeps the hardware clock (RTC) in local time, so make Linux do the same.
  # Otherwise whichever OS booted last leaves the RTC in the wrong format for the other, shifting the clock by the UTC offset.
  # (Alternative that leaves this at false: set HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation\RealTimeIsUniversal = 1 (DWORD) in Windows.)
  time.hardwareClockInLocalTime = true;

  i18n.defaultLocale = "en_US.UTF-8";

  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    pulse.enable = true;
  };

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General = {
        Experimental = true;
        FastConnectable = true;
      };
    };
  };

  # Lets members of the video group change the backlight without logind (brightnessctl ships the rules).
  # The island sets brightness from the Hyprland session, which works either way, but this also makes `brightnessctl` work from anywhere.
  services.udev.packages = [pkgs.brightnessctl];

  users.users.cn = {
    isNormalUser = true;
    extraGroups = ["wheel" "video"]; # wheel: sudo. video: write access to the backlight (see the brightnessctl udev rules above).
    home = "/home/cn";
    packages = with pkgs; [
      tree
    ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAID1rmrr/GBEXRgr2WTRu+bRBtH+SXnwCq6JdhCIbt9gO claw@openclaw"
    ];
  };

  environment.systemPackages = [
    #pkgs.vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
    pkgs.wget
    pkgs.git
    pkgs.killall
    pkgs.fastfetch
    pkgs.htop
  ];

  fonts.packages = [
    (pkgs.google-fonts.override { fonts = [ "Bitter" ]; })
  ];


  services.displayManager.ly.enable = true;

  services.udisks2.enable = true;

  services.libinput = {
    enable = true;
    touchpad.accelProfile = "flat";
  };

  services.upower.enable = true;

  programs.gnupg.agent = {
    enable = true;
    pinentryPackage = pkgs.pinentry-qt;
    enableSSHSupport = true;
  };

  programs.nix-ld.enable = true;

  programs.steam.enable = true;

  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "no";
    };
  };

  services.tailscale = {
    enable = true;
  };

  services.expressvpn.enable = true;

  networking.firewall.enable = false;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "25.05"; # Did you read the comment?
}
