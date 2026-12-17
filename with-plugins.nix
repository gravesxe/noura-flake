{
  lib,
  stdenv,
  callPackage,
  wrapGAppsHook3,
  # Noura alone, from package.nix.
  noura,
  # rust-overlay's `rust-bin`, for building the plugins, which are
  # WebAssembly components.
  rust-bin,
  # IDs of the first-party plugins to ship: any of ai, calendar, dictation,
  # projects, tasks and transcription. [ ] gives Noura alone.
  plugins ? [
    "ai"
    "calendar"
    "dictation"
    "projects"
    "tasks"
    "transcription"
  ],
}:

let
  shipped = callPackage ./plugins.nix { inherit noura rust-bin plugins; };
in
if plugins == [ ] then
  noura
else
  # Noura installs the plugins it ships from the `plugins` folder among its
  # resources: on Linux, lib/<executable's name> beside the folder that holds
  # the executable, found from the executable's real path. So the plugins
  # can't be added to Noura's output by symlinks. This copies Noura's binary,
  # wraps it as package.nix does, and puts the plugins beside it, so changing
  # the plugins rebuilds only them, never Noura.
  stdenv.mkDerivation {
    pname = "noura";
    inherit (noura) version;
    __structuredAttrs = true;

    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;

    nativeBuildInputs = [ wrapGAppsHook3 ];
    # The GTK libraries and schemas the wrapper points at, as in package.nix.
    buildInputs = noura.buildInputs;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/bin $out/lib/noura
      # wrapGAppsHook3 renames this to .noura-wrapped and puts the wrapper
      # here, as in package.nix.
      cp ${noura}/bin/.noura-wrapped $out/bin/noura
      chmod u+w $out/bin/noura
      ln -s ${noura}/share $out/share
      ln -s ${shipped} $out/lib/noura/plugins
      # The executable's name once wrapped, so Noura finds lib/noura either way.
      ln -s noura $out/lib/.noura-wrapped
      runHook postInstall
    '';

    # The copied binary is already stripped, and its RUNPATH holds the
    # libraries Noura loads at runtime, which shrinking it would drop.
    dontStrip = true;
    dontPatchELF = true;

    passthru = {
      inherit noura plugins;
      shippedPlugins = shipped;
    };

    meta = noura.meta // {
      description = "${noura.meta.description}. With the first-party plugins ${toString plugins}";
    };
  }
