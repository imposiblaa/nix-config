# Settings for Nix itself. Nothing here is specific to one machine, so every host
# can import it.
{
  inputs,
  lib,
  config,
  ...
}: let
  # Every flake input except this repo itself: pinning `self` made every commit,
  # even a README edit, produce a new system generation.
  flakeInputs = lib.filterAttrs (name: input: name != "self" && lib.isType "flake" input) inputs;
in {
  nix = {
    settings = {
      experimental-features = ["nix-command" "flakes"];
      # Don't look up flake names (`nix run nixpkgs#hello`) in the online registry;
      # use the pinned inputs below instead.
      flake-registry = "";
      # Workaround for https://github.com/NixOS/nix/issues/9574
      nix-path = config.nix.nixPath;
    };
    # Channels are the pre-flakes way of getting nixpkgs; this config doesn't use them.
    channel.enable = false;

    # `nixpkgs` in `nix shell nixpkgs#foo` and `<nixpkgs>` mean the exact nixpkgs
    # this system was built from, so they don't download a different one.
    registry = lib.mapAttrs (_: flake: {inherit flake;}) flakeInputs;
    nixPath = lib.mapAttrsToList (n: _: "${n}=flake:${n}") flakeInputs;

    # Delete old generations and unused store paths once a week, so the disk
    # and the boot menu don't fill up. Generations from the last 14 days stay,
    # so recent rollbacks still work.
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
    };
    # Deduplicate identical files in /nix/store (hard links), also weekly.
    optimise.automatic = true;
  };
}
