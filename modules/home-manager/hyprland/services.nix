{pkgs, ...}: {
  programs.kitty.enable = true;
  programs.wofi.enable = true;
  services.hyprpaper.enable = true;
  services.hyprpolkitagent.enable = true;

  home.packages = with pkgs; [
    libnotify
    # Screenshots
    grim
    slurp
    grimblast
    # Lock / idle
    hyprlock
    hypridle
    # Media / audio
    playerctl
    pavucontrol
    wireplumber
    # Brightness
    brightnessctl
    # Clipboard
    wl-clipboard
    # Network
    networkmanagerapplet
    # System monitor
    btop
    # File manager
    yazi
  ];

  services.hypridle = {
    enable = true;
    settings = {
      general = {
        after_sleep_cmd = "hyprctl dispatch dpms on";
        ignore_dbus_inhibit = false;
        lock_cmd = "hyprlock";
      };
      listener = [
        {
          timeout = 300;
          on-timeout = "brightnessctl -s set 10%";
          on-resume = "brightnessctl -r";
        }
        {
          timeout = 600;
          on-timeout = "hyprlock";
        }
        {
          timeout = 900;
          on-timeout = "hyprctl dispatch dpms off";
          on-resume = "hyprctl dispatch dpms on";
        }
      ];
    };
  };

  programs.hyprlock.enable = true;
}
