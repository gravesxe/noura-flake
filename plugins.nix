{
  lib,
  makeRustPlatform,
  rust-bin,
  noura,
  # IDs of the first-party plugins to build, a subset of `all` below.
  plugins,
}:

let
  # The plugins that ship with Noura, from upstream's
  # scripts/build-shipped-plugins.sh and app_core::SHIPPED_PLUGINS.
  all = [
    "ai"
    "calendar"
    "dictation"
    "projects"
    "tasks"
    "transcription"
  ];
  unknown = lib.subtractLists all plugins;

  # Plugins are WebAssembly components, built for wasm32-wasip2, which
  # nixpkgs' rustc doesn't target. rust-overlay's prebuilt toolchain does.
  toolchain = rust-bin.stable.latest.minimal.override { targets = [ "wasm32-wasip2" ]; };
  rustPlatform = makeRustPlatform {
    cargo = toolchain;
    rustc = toolchain;
  };
in
assert lib.assertMsg (
  unknown == [ ]
) "noura: unknown plugins ${toString unknown}; choose from ${toString all}";
rustPlatform.buildRustPackage {
  pname = "noura-plugins";
  inherit (noura) version src;
  __structuredAttrs = true;

  # The same Cargo.lock as the app, so the same vendored crates.
  inherit (noura) cargoDeps;

  # A cross build, so build by hand as upstream's script does, skipping the
  # host-target setup buildRustPackage does for the app.
  buildPhase = ''
    runHook preBuild
    ${lib.optionalString (plugins != [ ]) ''
      CARGO_PROFILE_RELEASE_STRIP=debuginfo \
        cargo build --release --frozen --offline --target wasm32-wasip2 \
        ${lib.concatMapStringsSep " " (id: "--package ${id}-plugin") plugins}
    ''}
    runHook postBuild
  '';

  # Upstream tests these plugins inside its plugin host, which needs the rest
  # of the workspace. The app's own tests cover loading them.
  doCheck = false;

  # One folder per plugin, holding its manifest and component: the layout
  # Noura installs shipped plugins from.
  installPhase = ''
    runHook preInstall
    mkdir -p $out
    ${lib.concatMapStringsSep "\n" (id: ''
      mkdir -p $out/${id}
      cp crates/plugins/${id}/plugin.toml $out/${id}/
      cp target/wasm32-wasip2/release/${id}_plugin.wasm $out/${id}/
    '') plugins}
    runHook postInstall
  '';

  dontFixup = true;

  passthru = { inherit all; };

  meta = {
    inherit (noura.meta)
      homepage
      license
      platforms
      maintainers
      ;
    description = "The first-party plugins that ship with Noura: ${toString plugins}";
  };
}
