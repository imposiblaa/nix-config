{
  description = "Colin's NixOS and home-manager configs";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    # Newer packages when needed, as pkgs.unstable.<name> (see overlays/default.nix)
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Hyprland keeps its own nixpkgs on purpose: its binary cache
    # (hyprland.cachix.org) only has builds made with that nixpkgs.
    hyprland.url = "github:hyprwm/Hyprland";
    hyprsplit = {
      url = "github:shezdy/hyprsplit";
      # Only its init.lua is read today; without these it pulled in a second
      # copy of Hyprland and of nixpkgs into flake.lock.
      inputs.hyprland.follows = "hyprland";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    quickshell = {
      url = "git+https://git.outfoxxed.me/outfoxxed/quickshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    stylix = {
      url = "github:danth/stylix/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    home-manager,
    stylix,
    ...
  } @ inputs: let
    # Systems the per-system outputs (packages, formatter, devShells) are made for.
    # aarch64 is here for an ARM server, such as an Oracle Cloud VPS.
    systems = ["x86_64-linux" "aarch64-linux"];
    forAllSystems = nixpkgs.lib.genAttrs systems;

    # One NixOS machine, configured in hosts/<dir>/configuration.nix.
    mkHost = dir:
      nixpkgs.lib.nixosSystem {
        specialArgs = {inherit inputs;};
        modules = [
          stylix.nixosModules.stylix
          ./hosts/${dir}/configuration.nix
        ];
      };

    # One user's standalone home-manager config, in hosts/<dir>/home.nix.
    mkHome = {
      dir,
      system ? "x86_64-linux",
    }:
      home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgs.legacyPackages.${system};
        extraSpecialArgs = {inherit inputs;};
        modules = [
          stylix.homeModules.stylix
          ./hosts/${dir}/home.nix
        ];
      };
  in {
    # Custom packages from ./pkgs: `nix build .#<name>`
    packages = forAllSystems (system: import ./pkgs nixpkgs.legacyPackages.${system});
    # `nix fmt` formats every .nix file
    formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.alejandra);
    # `nix develop` gives a shell with the tools for working on this repo
    devShells = forAllSystems (system: {
      default = import ./shell.nix {
        pkgs = nixpkgs.legacyPackages.${system};
        home-manager = home-manager.packages.${system}.default;
      };
    });
    overlays = import ./overlays {inherit inputs;};

    # sudo nixos-rebuild switch --flake .#Chip
    nixosConfigurations = {
      Chip = mkHost "chip";
    };

    # home-manager switch --flake .#cn@Chip  (no sudo)
    homeConfigurations = {
      "cn@Chip" = mkHome {dir = "chip";};
    };
  };
}
