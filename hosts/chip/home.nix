# cn's home on Chip (standalone home-manager: `home-manager switch --flake .#cn@Chip`).
{pkgs, ...}: {
  imports = [
    ../../modules/shared/nixpkgs.nix
    ../../modules/shared/stylix.nix

    ../../modules/home-manager/hyprland
    ../../modules/home-manager/ags.nix
    ../../modules/home-manager/freecad.nix
    ../../modules/home-manager/vscode.nix
    ../../modules/home-manager/qs.nix
  ];

  home = {
    username = "cn";
    homeDirectory = "/home/cn";
    pointerCursor.enable = true;

    packages = [
      pkgs.nerd-fonts.jetbrains-mono
      pkgs.brave
      pkgs.sxiv
      pkgs.claude-code
      pkgs.temurin-bin
      pkgs.mpv
      pkgs.zathura
      pkgs.prismlauncher
    ];
  };

  programs.git = {
    enable = true;
    settings.user.email = "imposiblaa@gmail.com";
    settings.user.name = "Colin Nelson";
  };

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
  };

  services.udiskie = {
    enable = true;
    automount = true;
    tray = "always";
  };

  fonts.fontconfig.enable = true;

  # Lets home-manager manage itself (puts the `home-manager` command on PATH)
  programs.home-manager.enable = true;

  # Nicely reload system units when changing configs
  systemd.user.startServices = "sd-switch";

  # https://nixos.wiki/wiki/FAQ/When_do_I_update_stateVersion
  home.stateVersion = "23.05";
}
