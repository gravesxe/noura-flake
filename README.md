# noura-flake

A Nix flake for [Noura](https://github.com/lobbystack/noura), the open workspace for humans and AI: local-first notes, tasks and projects stored as markdown files.

Noura is built from source, from upstream's tagged releases. The package adds a desktop entry and icons, and points the app at the graphics, Wayland, X11 and tray libraries it loads at runtime, so it starts on NixOS without extra setup.

A GitHub Action checks for a new release every day. It builds the new version, including upstream's tests, before committing it. You get new versions on your next `nix flake update`.

## Quick try

No install needed:

```sh
nix run github:gravesxe/noura-flake
```

Nix offers to use the binary cache for this flake. Answer `y` to download Noura prebuilt instead of compiling it. See [Binary cache](#binary-cache).

## Packages

Supported systems: `x86_64-linux`, `aarch64-linux`.

| Output | Contents |
| --- | --- |
| `packages.<system>.noura` (also `default`) | Noura, latest release, with its first-party plugins |
| `packages.<system>.noura-minimal` | Noura without the first-party plugins |
| `overlays.default` | Adds `pkgs.noura` |
| `apps.<system>.default` | Runs `noura`, for `nix run` |

## Plugins

Noura's tasks, projects, calendar, AI, dictation and transcription features are first-party plugins: `ai`, `calendar`, `dictation`, `projects`, `tasks` and `transcription`. The `noura` package ships all six, and Noura installs them at launch with everything they ask for approved. To ship fewer, override `plugins`:

```nix
# Only Tasks and Calendar
(inputs.noura.packages.${pkgs.stdenv.hostPlatform.system}.noura.override {
  plugins = [ "tasks" "calendar" ];
})
```

`plugins = [ ]` is the same as `noura-minimal`. The overlay's `pkgs.noura` takes the same override.

- **Noura itself doesn't rebuild.** Every choice of plugins uses the same Noura build, from the binary cache, and builds only the plugins you pick, which takes about a minute.
- **Some plugins use others.** Projects calls Tasks, and Transcription calls Tasks and Projects. Leave one out and those features don't work.
- **Leaving a plugin out doesn't uninstall it.** Noura keeps its own copy of each plugin it installed. Uninstall one in Settings > Plugins.
- **AI, Dictation and Transcription need setup in Noura.** AI needs a provider in Settings, and Dictation and Transcription download a speech model.

## Requirements

- Linux (x86_64 or arm64).
- Nix with flakes enabled. Check with `nix --version` (2.19 or newer).
  - **NixOS:** add `nix.settings.experimental-features = [ "nix-command" "flakes" ];` to your configuration.
  - **Other systems:** add `experimental-features = nix-command flakes` to `~/.config/nix/nix.conf`.

## Install on NixOS

### 1. Add the input

In your `flake.nix`, add `noura` alongside your other inputs, and pass `inputs` to your modules with `specialArgs`. Without `specialArgs`, the module examples below fail with `undefined variable 'inputs'`.

```nix
# flake.nix
{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    noura = {
      url = "github:gravesxe/noura-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, ... }@inputs: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {  # "myhost" = your host name
      specialArgs = { inherit inputs; };
      modules = [ ./configuration.nix ];
    };
  };
}
```

If you use Home Manager as a NixOS module, also set `home-manager.extraSpecialArgs = { inherit inputs; };`.

### 2. Add the package

Pick one:

```nix
# configuration.nix: system-wide, for all users
{ pkgs, inputs, ... }:
{
  environment.systemPackages = [
    inputs.noura.packages.${pkgs.stdenv.hostPlatform.system}.noura
  ];
}
```

```nix
# home.nix: Home Manager, for your user only
{ pkgs, inputs, ... }:
{
  home.packages = [
    inputs.noura.packages.${pkgs.stdenv.hostPlatform.system}.noura
  ];
}
```

Or use the overlay, which adds `pkgs.noura`:

```nix
{ pkgs, inputs, ... }:
{
  nixpkgs.overlays = [ inputs.noura.overlays.default ];
  environment.systemPackages = [ pkgs.noura ];
}
```

With `inputs.nixpkgs.follows`, or with the overlay, Noura is built against your nixpkgs, so it won't come from the [binary cache](#binary-cache).

### 3. Rebuild

From the directory with your `flake.nix`:

```sh
sudo nixos-rebuild switch --flake .#myhost     # replace myhost with your host name
```

For standalone Home Manager, run `home-manager switch --flake .#<your-user>` instead.

## Install on other Linux distros

1. Install Nix with the [official installer](https://nixos.org/download/) or the [Determinate Systems installer](https://determinate.systems/nix-installer/).
2. Enable flakes (see [Requirements](#requirements)).
3. Install:

   ```sh
   nix profile install github:gravesxe/noura-flake
   ```

The package installs a desktop entry, so Noura appears in your launcher. If it doesn't appear, log out and back in.

Noura draws with Vulkan or OpenGL. On NixOS the drivers come from `hardware.graphics.enable`. On other distros, Nix-built apps can't see the system's GPU drivers. If Noura fails to open a window there, run it through [nixGL](https://github.com/nix-community/nixGL).

## Updating and uninstalling

**NixOS / Home Manager:** run `nix flake update noura`, then rebuild. Nothing updates on its own.

**Other systems:**

```sh
nix profile list                  # find the entry name
nix profile upgrade --all         # update
nix profile remove <name>         # uninstall
```

## Binary cache

CI builds every version for both systems and pushes it to [noura-flake.cachix.org](https://noura-flake.cachix.org). Without the cache, Nix compiles Noura from source, which takes a while: it's a large Rust app that also builds the transcribe.cpp speech library and the rav1d AV1 decoder.

On NixOS, add the cache to your configuration:

```nix
nix.settings = {
  extra-substituters = [ "https://noura-flake.cachix.org" ];
  extra-trusted-public-keys = [ "noura-flake.cachix.org-1:5uvOWd//yAkuAK2Ep1ll3ff59hfHgOlYWlmSu3mne+0=" ];
};
```

On other systems, run `nix run nixpkgs#cachix -- use noura-flake`, or add the same two settings to `/etc/nix/nix.conf`.

The cache only has builds made against this flake's own nixpkgs. If you set `inputs.nixpkgs.follows = "nixpkgs"` or use the overlay, Noura is built against your nixpkgs and won't be in the cache, so it compiles locally. Leave out `follows` to use the cache.

## Limitations

- **aarch64 Linux is built in CI but hasn't been launched on real hardware.**
- **The tray icon needs a StatusNotifier host.** KDE Plasma and most Wayland bars have one. GNOME needs the AppIndicator extension.
- **Updates are committed without a person reviewing them.** The workflow only commits a new version if it builds and upstream's tests pass.

## For maintainers and forks

### How it works

| File | Purpose |
| --- | --- |
| `flake.nix` | Exposes the package, overlay, app and formatter for each system. |
| `package.nix` | Builds Noura with `rustPlatform.buildRustPackage`. Adds the desktop entry, icons and the runtime library path. This is `noura-minimal`, and what `nix-update` updates. |
| `plugins.nix` | Builds the chosen first-party plugins as WebAssembly components, as upstream's `scripts/build-shipped-plugins.sh` does, with a `wasm32-wasip2` Rust toolchain from [rust-overlay](https://github.com/oxalica/rust-overlay). It reuses the app's source and vendored crates. |
| `with-plugins.nix` | `noura`: copies Noura's binary, wraps it as `package.nix` does, and puts the plugins in `lib/.noura-wrapped/plugins`. Noura finds the plugins it ships from its executable's real path, so they can't be symlinked onto `noura-minimal`. Copying the binary keeps Noura from rebuilding when the plugins change. |
| `.github/workflows/ci.yml` | On every push and PR: evaluates the flake for both systems, checks formatting, then builds on x86_64 and arm64 runners and checks the output. |
| `.github/workflows/update.yml` | Daily, runs `nix-update` to bump the version and hashes in `package.nix`. If anything changed, it updates the `rust-overlay` input, builds the new version and commits it, then runs `ci.yml` on that commit. A keepalive job adds an empty commit when the last commit is over 45 days old, because GitHub turns off scheduled workflows in a public repo after 60 days without activity. |

To update by hand:

```sh
nix run nixpkgs#nix-update -- --flake noura-minimal --version-regex '^v(\d+\.\d+\.\d+)$'
```

### Binary cache

CI pushes builds to Cachix when the `CACHIX_CACHE` variable (the cache name) and the `CACHIX_AUTH_TOKEN` secret (a write token) are set under **Settings → Secrets and variables → Actions**. In a fork without them, CI still builds but pushes nothing. Change the cache in `flake.nix`'s `nixConfig` to your own.

### Running the workflows in a fork

Set **Settings → Actions → General → Workflow permissions** to **Read and write permissions**, so the update workflow can push its commit.

## License

The Nix files in this repository are under the MIT License. Noura itself is under its own [MIT License](https://github.com/lobbystack/noura/blob/main/LICENSE).
