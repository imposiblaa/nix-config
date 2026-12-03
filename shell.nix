# Tools for working on this repo: `nix develop` (the flake's devShells.default).
# Useful on a fresh machine too, before home-manager is installed.
{
  pkgs,
  home-manager,
}:
pkgs.mkShell {
  packages = [
    home-manager # home-manager switch --flake .#cn@Chip
    pkgs.alejandra # formatter, also run by `nix fmt`
    pkgs.nixd # Nix language server (completion and errors in your editor)
    pkgs.nvd # nvd diff /run/current-system result: what a rebuild changes
    pkgs.git
  ];
}
