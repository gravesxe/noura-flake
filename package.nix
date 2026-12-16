{
  lib,
  rustPlatform,
  fetchFromGitHub,
  cmake,
  nasm,
  pkg-config,
  wrapGAppsHook3,
  copyDesktopItems,
  makeDesktopItem,
  atk,
  aws-lc,
  cairo,
  fontconfig,
  gdk-pixbuf,
  glib,
  gtk3,
  libpulseaudio,
  libxkbcommon,
  openssl,
  pango,
  sqlite,
  vulkan-loader,
  alsa-lib,
  wayland,
  libGL,
  libx11,
  libxcursor,
  libxi,
  libxrandr,
  libayatana-appindicator,
  nix-update-script,
}:

let
  # Loaded with dlopen at runtime (by winit, wgpu and tray-icon), so they never show
  # up as NEEDED and the fixup phase would otherwise strip them from the RUNPATH
  runtimeLibs = [
    wayland
    libxkbcommon
    vulkan-loader
    libGL
    libx11
    libxcursor
    libxi
    libxrandr
    libayatana-appindicator
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "noura";
  version = "0.4.9";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "lobbystack";
    repo = "noura";
    tag = "v${finalAttrs.version}";
    hash = "sha256-zTcuCfRBqiNoua/cVFhsexaw0sceciBHpW3zxINUJvA=";
  };

  cargoHash = "sha256-ZFJH0cGkPFgsJcYTkKjdGfSa4DsHlwSfC9oyVT+XRzk=";

  nativeBuildInputs = [
    # transcribe-cpp-sys builds its C++ library with cmake from a build script
    cmake
    # rav1d assembles its SIMD routines with nasm
    nasm
    pkg-config
    wrapGAppsHook3
    copyDesktopItems
  ];

  buildInputs = [
    atk
    aws-lc
    cairo
    fontconfig
    gdk-pixbuf
    glib
    gtk3
    libpulseaudio
    libxkbcommon
    openssl
    pango
    sqlite
    vulkan-loader
    alsa-lib
    wayland
  ];

  # cmake is only for the crate build scripts, not a cmake project to configure
  dontUseCmakeConfigure = true;

  # Only the desktop app (the `noura` binary, which also serves MCP). The rest of the
  # workspace is the sync server, dev tools and integration suites that need network,
  # Postgres or a running server, none of which the sandbox has.
  cargoBuildFlags = [
    "--package"
    "desktop"
  ];
  cargoTestFlags = [
    "--package"
    "desktop"
  ];

  # Tests open workspaces under $HOME, which the sandbox doesn't provide
  preCheck = ''
    export HOME=$(mktemp -d)
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "noura";
      desktopName = "Noura";
      comment = "The open workspace for humans and AI";
      exec = "noura %U";
      icon = "noura";
      # eframe uses the app name passed to run_native as the Wayland app id
      startupWMClass = "Noura";
      categories = [
        "Office"
        "Utility"
      ];
      keywords = [
        "notes"
        "tasks"
        "markdown"
      ];
    })
  ];

  postInstall = ''
    icons=apps/desktop/icons
    for size in 32 64 128; do
      install -Dm644 $icons/''${size}x''${size}.png $out/share/icons/hicolor/''${size}x''${size}/apps/noura.png
    done
    install -Dm644 $icons/128x128@2x.png $out/share/icons/hicolor/256x256/apps/noura.png
    install -Dm644 assets/brand/noura-icon-1024.png $out/share/icons/hicolor/1024x1024/apps/noura.png
  '';

  # After fixup, which shrinks the RUNPATH, and after wrapGAppsHook3 has moved the
  # real binary to .noura-wrapped
  postFixup = ''
    bin=$out/bin/.noura-wrapped
    [ -e "$bin" ] || bin=$out/bin/noura
    patchelf --add-rpath ${lib.makeLibraryPath runtimeLibs} "$bin"
  '';

  # Upstream also tags toolchain releases (toolchains-1, ...), so only take vX.Y.Z
  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version-regex"
      "^v(\\d+\\.\\d+\\.\\d+)$"
    ];
  };

  meta = {
    description = "The open workspace for humans and AI. Local-first notes, tasks, and projects in markdown files. Everything is a plugin";
    homepage = "https://github.com/lobbystack/noura";
    changelog = "https://github.com/lobbystack/noura/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.mit;
    maintainers = [ ];
    mainProgram = "noura";
    platforms = lib.platforms.linux;
  };
})
