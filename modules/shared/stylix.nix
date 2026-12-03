# The theme (Stylix). Imported by both the NixOS host and home-manager, so the
# wallpaper, colors, fonts and cursor are set in one place for both.
{pkgs, ...}: {
  stylix = {
    enable = true;
    image = ../../wallpaper1.png;
    base16Scheme = "${pkgs.base16-schemes}/share/themes/gruvbox-dark.yaml";
    imageScalingMode = "fill";
    opacity = {
      applications = 0.9;
      terminal = 0.8;
      popups = 0.9;
    };

    cursor = {
      package = pkgs.bibata-cursors;
      name = "Bibata-Modern-Classic";
      size = 24;
    };

    fonts = {
      monospace = {
        package = pkgs.nerd-fonts.jetbrains-mono;
        name = "JetBrainsMono Nerd Font Mono";
      };
    };
  };
}
