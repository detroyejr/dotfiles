final: prev:
let
  version = "0.0.0-dev-505";

  # The betteroffice git dependency's font crates read their font packs from
  # the repo's workspace layout (`packages/fonts-*/assets`), which flat cargo
  # vendoring loses; the fetched repo supplies them again in preBuild below.
  betteroffice = prev.fetchFromGitHub {
    owner = "openooxml";
    repo = "betteroffice";
    rev = "ed0a3cea5bd24119c4f2e144a978849177e06fcd";
    hash = "sha256-ecJl+NCMKWX1NDNKh5qf7/P1chMS1oiCRmQfzYh6RXI=";
  };

  src = prev.fetchFromGitHub {
    owner = "anomalyco";
    repo = "opencode-rune";
    tag = "v${version}";
    hash = "sha256-fmT3huiHtpBQ9L4JCOBFHUp2Rz4ZPRHDFI3BhlQo9vE=";
  };

  cargoDeps = prev.rustPlatform.fetchCargoVendor {
    pname = "opencode-rune";
    inherit version src;
    hash = "sha256-KWYHrDQby1k1o8EBXFG30MWIhSqUL6s4sZD90v1yBi0=";
  };

  # The terminal crate normally fetches or zig-builds libghostty-vt inside its
  # build.rs (with network); instead use the nix packaging that ghostty's own
  # repo ships (nix/libghostty-vt.nix), which builds it offline from
  # hash-pinned zig package deps. GHOSTTY_VT_LIB below hands the static
  # archive to that build script.
  libghostty-vt = prev.callPackage "${ghostty-src}/nix/libghostty-vt.nix" {
    revision = "83fb95624b";
    optimize = "ReleaseFast";
  };

  ghostty-src = prev.fetchFromGitHub {
    owner = "ghostty-org";
    repo = "ghostty";
    rev = "83fb95624b0439ee660c2679b43b38c8b63769cd";
    hash = "sha256-ywmIjwix0P5TC8kD/zTmt82CNrLXMFETaWZj0NirpoM=";
  };
in
{
  opencode-rune = prev.rustPlatform.buildRustPackage {
    pname = "opencode-rune";
    inherit version src cargoDeps;

    # Build only the desktop app: the workspace also has a wasm32 member (apps/web).
    cargoBuildFlags = [
      "--package"
      "opencode-desktop"
    ];

    # Upstream's [profile.release] uses fat LTO with one codegen unit (25-60 min
    # and ~10 GB RAM for one rustc); neutralize both for a tractable nix build.
    env.CARGO_PROFILE_RELEASE_LTO = "off";
    env.CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";
    # The static Ghostty-VT terminal library, built by libghostty-vt above.
    env.GHOSTTY_VT_LIB = "${libghostty-vt.dev}/lib/libghostty-vt.a";

    # Upstream ships no automated tests.
    doCheck = false;

    nativeBuildInputs = with prev; [
      copyDesktopItems
      desktop-file-utils
      makeWrapper
      pkg-config
    ];

    # wgpu/winit stack: dbus, GBM/EGL, Vulkan and Wayland, plus the X11
    # libraries winit dlopens on X11.
    buildInputs = with prev; [
      dbus
      libgbm
      libx11
      libxcb
      libxcursor
      libxi
      libxkbcommon
      libxrandr
      mesa
      sqlite
      vulkan-loader
      wayland
      zstd
    ];

    desktopItems = [
      (prev.makeDesktopItem {
        name = "opencode-rune";
        exec = "opencode-desktop";
        icon = "opencode-rune";
        desktopName = "OpenCode (Rune)";
        categories = [
          "Development"
          "Utility"
        ];
        terminal = false;
      })
    ];

    # The vendored betteroffice font crates prefer `<crate>/assets/manifest.json`
    # before falling back to the repo's workspace layout; wire the real font packs
    # into the writable vendor copy so their build scripts find them. Note
    # cargoDepsCopy is unset after the postPatch hook, so recompute the copy path
    # from cargoDeps (stripHash is stdenv's own helper).
    preBuild = ''
      vendorCopy="$NIX_BUILD_TOP/$(stripHash "$cargoDeps")"
      for pack in fonts-intl fonts-latin; do
        for crate in "$vendorCopy"/source-git-*/betteroffice-"$pack"-*; do
          test -d "$crate" || { echo "vendor crate for $pack not found" >&2; exit 1; }
          ln -sfn "${betteroffice}/packages/$pack/assets" "$crate/assets"
          test -f "$crate/assets/manifest.json" || {
            echo "font pack manifest not linked into $crate" >&2
            exit 1
          }
        done
      done
    '';

    installPhase = ''
      runHook preInstall

      # The cargo build hook always passes --target <rustc target spec>, so the
      # artifacts land under target/<triple>/, not target/.
      install -Dm755 target/x86_64-unknown-linux-gnu/release/opencode-desktop \
        "$out/bin/opencode-desktop"
      install -Dm644 LICENSE "$out/share/licenses/opencode-rune/LICENSE"

      for size in 16 22 24 32 48 64 128 256; do
        install -Dm644 "apps/desktop/assets/icon/linux/$size.png" \
          "$out/share/icons/hicolor/$size"x"$size/apps/opencode-rune.png"
      done
      install -Dm644 apps/desktop/assets/icon/art-512.png \
        "$out/share/icons/hicolor/512x512/apps/opencode-rune.png"

      # With no local service running, the app starts `opencode serve --service`
      # itself from the installed CLI (docs/trying-opencode-rune.md).
      wrapProgram "$out/bin/opencode-desktop" \
        --prefix PATH : "${final.opencode}/bin"

      runHook postInstall
    '';

    meta = {
      description = "OpenCode Desktop rewritten in Rust on the Rune engine";
      homepage = "https://github.com/anomalyco/opencode-rune";
      license = prev.lib.licenses.mit;
      mainProgram = "opencode-desktop";
      platforms = [ "x86_64-linux" ];
    };
  };
}
