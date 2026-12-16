{
  description = "Noura, the open workspace for humans and AI (local-first notes, tasks and projects)";

  # Offers the binary cache to `nix run` / `nix build` on this flake. Nix asks before using
  # it unless you're a trusted user; see the README for adding it permanently.
  nixConfig = {
    extra-substituters = [ "https://noura-flake.cachix.org" ];
    extra-trusted-public-keys = [
      "noura-flake.cachix.org-1:5uvOWd//yAkuAK2Ep1ll3ff59hfHgOlYWlmSu3mne+0="
    ];
  };

  inputs = {
    nixpkgs = {
      url = "github:NixOS/nixpkgs/nixos-unstable";
    };
  };

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;

      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = lib.genAttrs supportedSystems;
    in
    {
      packages = forAllSystems (
        system:
        let
          noura = nixpkgs.legacyPackages.${system}.callPackage ./package.nix { };
        in
        {
          inherit noura;
          default = noura;
        }
      );

      overlays.default = final: _prev: {
        noura = final.callPackage ./package.nix { };
      };

      apps = forAllSystems (system: {
        default = {
          type = "app";
          program = lib.getExe self.packages.${system}.noura;
          meta.description = self.packages.${system}.noura.meta.description;
        };
      });

      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);
    };
}
