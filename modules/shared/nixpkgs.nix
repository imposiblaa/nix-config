# How nixpkgs is set up: overlays and unfree packages.
# NixOS and home-manager have the same `nixpkgs.*` options, so both import this
# one file instead of each keeping its own copy.
{inputs, ...}: {
  nixpkgs = {
    overlays = [
      inputs.self.overlays.additions # packages from ./pkgs
      inputs.self.overlays.modifications # patches to nixpkgs packages
      inputs.self.overlays.unstable-packages # pkgs.unstable.<name>
    ];
    config.allowUnfree = true;
  };
}
