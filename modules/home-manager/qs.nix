{ inputs, pkgs, ... }:

{
  home.packages = [
    inputs.quickshell.packages.${pkgs.system}.default
    pkgs.qt6.qtdeclarative
    # theme switcher (qs/scripts/themectl): palettes from wallpapers
    pkgs.matugen
    pkgs.wallust
    pkgs.jq
  ];

  # Shipped themes and the switcher script come along with qs/. Your own themes go in ~/.config/quickshell-themes/ (writable, no rebuild).
  home.file.".config/quickshell"= {
    source = ../../qs;
    recursive = true;
  };

  # Wallpapers the generated themes read (themes point at ~/.config/quickshell/wallpapers/...)
  home.file.".config/quickshell/wallpapers/wallpaper.png".source = ../../wallpaper.png;
  home.file.".config/quickshell/wallpapers/wallpaper2.png".source = ../../wallpaper2.png;
}