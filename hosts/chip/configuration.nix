# Chip: the laptop. Everything specific to this machine lives here; pieces
# another machine could reuse live in ../../modules.
{pkgs, ...}: {
  imports = [
    ./hardware-configuration.nix

    ../../modules/shared/nixpkgs.nix
    ../../modules/nixos/nix.nix

    ../../modules/nixos/nvidia.nix
    ../../modules/shared/stylix.nix
    ../../modules/nixos/hyprland.nix

    ../../modules/nixos/vim.nix
    ../../modules/nixos/eduroam.nix
  ];

  # GRUB on EFI, so it can find and boot Windows too (useOSProber).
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

  networking.hostName = "Chip"; # Define your hostname.
  networking.networkmanager.enable = true; # Easiest to use and most distros use this by default.

  time.timeZone = "America/Los_Angeles";
  time.hardwareClockInLocalTime = false;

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

  users.users.cn = {
    isNormalUser = true;
    extraGroups = ["wheel"]; # Enable ‘sudo’ for the user.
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

  services.displayManager.ly.enable = true;

  services.udisks2.enable = true;

  services.libinput = {
    enable = true;
    touchpad.accelProfile = "flat";
  };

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
