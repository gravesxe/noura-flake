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
    # A Rust toolchain with the wasm32-wasip2 target, for the first-party
    # plugins. Only they use it; Noura itself builds with nixpkgs' Rust.
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      rust-overlay,
    }:
    let
      inherit (nixpkgs) lib;

      # Noura with its first-party plugins, all by default. Override `plugins`
      # to ship fewer: noura.override { plugins = [ "tasks" "calendar" ]; },
      # or [ ] for Noura alone. Either way Noura itself is the same build.
      nouraFor =
        pkgs:
        pkgs.callPackage ./with-plugins.nix {
          noura = pkgs.callPackage ./package.nix { };
          rust-bin = rust-overlay.lib.mkRustBin { } pkgs;
        };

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
          noura = nouraFor nixpkgs.legacyPackages.${system};
        in
        {
          inherit noura;
          # Noura without its first-party plugins. nix-update updates this one.
          noura-minimal = noura.noura;
          default = noura;
        }
      );

      overlays.default = final: _prev: {
        noura = nouraFor final;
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
