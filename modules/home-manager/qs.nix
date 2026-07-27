{ inputs, pkgs, ... }:

{
  home.packages = [
    inputs.quickshell.packages.${pkgs.system}.default
    pkgs.qt6.qtdeclarative
  ];

  home.file.".config/quickshell"= {
    source = ../../qs;
    recursive = true;
  };
}