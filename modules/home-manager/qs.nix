{ inputs, pkgs, lib, config, ... }:

let
  quickshell = inputs.quickshell.packages.${pkgs.system}.default;
in
{
  options.qs.liveEdit = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    example = "/home/cn/nix-config/qs";
    description = ''
      Absolute path of this repo's qs/ directory. When set, ~/.config/quickshell links straight to it (outside the Nix store),
      so saving a QML file reloads the running shell instantly, no rebuild. Leave null for the normal, reproducible store copy.
    '';
  };

  config = {
    home.packages = [
      quickshell
      pkgs.qt6.qtdeclarative
      # theme switcher (qs/scripts/themectl): palettes from wallpapers
      pkgs.matugen
      pkgs.wallust
      pkgs.jq
    ];

    # Quickshell config. Your own themes go in ~/.config/quickshell-themes/ (writable, no rebuild).
    xdg.configFile."quickshell" =
      if config.qs.liveEdit != null
      then { source = config.lib.file.mkOutOfStoreSymlink config.qs.liveEdit; }
      else { source = ../../qs; recursive = true; };

    # Wallpapers the themes point at (~/.config/quickshell-wallpapers/...), kept out of the quickshell dir so live editing can link that dir
    xdg.configFile."quickshell-wallpapers/wallpaper.png".source = ../../wallpaper.png;
    xdg.configFile."quickshell-wallpapers/wallpaper2.png".source = ../../wallpaper2.png;

    # The shell runs as a user service instead of being started by Hyprland: `home-manager switch` (or nixos-rebuild) restarts it
    # when the config changes, and it comes back by itself if it crashes. Hyprland's start hook (hyprland/settings.nix) hands it
    # the session's environment and (re)starts it.
    systemd.user.services.quickshell = {
      Unit = {
        Description = "Quickshell (dynamic island shell)";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
        # change in the config => sd-switch restarts the service on switch. (Not needed when liveEdit is on, quickshell reloads itself.)
        X-Restart-Triggers = lib.optional (config.qs.liveEdit == null) "${../../qs}";
      };
      Service = {
        ExecStart = "${quickshell}/bin/qs";
        Restart = "on-failure";
        RestartSec = 2;
        # QS_DEBUG=1 logs island state changes: journalctl --user -u quickshell -f
        # PATH is explicit so the shell finds its tools whatever environment the service was started in: the theme tools by store
        # path, the rest from the usual profiles (hyprctl, kitty, brightnessctl, wpctl, playerctl ...).
        Environment = [
          "QS_DEBUG=0"
          "PATH=${lib.makeBinPath [ pkgs.matugen pkgs.wallust pkgs.jq pkgs.coreutils pkgs.findutils pkgs.gnused pkgs.gawk pkgs.bash ]}:${config.home.profileDirectory}/bin:/etc/profiles/per-user/${config.home.username}/bin:/run/wrappers/bin:/run/current-system/sw/bin"
        ];
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
