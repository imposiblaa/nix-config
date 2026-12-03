{pkgs, lib, ...}: {
  programs.kitty = {
    enable = true;
    settings = {
      # lets the theme switcher recolor running terminals (qs/scripts/themectl)
      allow_remote_control = "socket-only";
      listen_on = "unix:/tmp/kitty-{kitty_pid}";
    };
    # new terminals start in the last chosen theme. mkAfter puts this after Stylix's own `include`, so it wins;
    # the rose-pine theme writes exactly Stylix's colors, so with it kitty looks as Stylix made it.
    extraConfig = lib.mkAfter "include ~/.local/state/quickshell/theme/kitty.conf";
  };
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
        before_sleep_cmd = "loginctl lock-session";
        after_sleep_cmd = "hyprctl dispatch \"hl.dsp.dpms({ action = 'on' })\"";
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
          on-timeout = "hyprctl dispatch \"hl.dsp.dpms({ action = 'off' })\"";
          on-resume = "hyprctl dispatch \"hl.dsp.dpms({ action = 'on' })\"";
        }
      ];
    };
  };

  programs.hyprlock.enable = true;
}
