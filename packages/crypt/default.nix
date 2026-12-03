final: prev:
let
  version = "0.1.0";
  # dev branch, the "Ship the desktop beta" commit; there are no tags yet.
  rev = "b91b3164dae3cf118b4ce1ee0c7e44aee449d0eb";
in
{
  crypt = prev.rustPlatform.buildRustPackage {
    pname = "crypt";
    inherit version;

    src = prev.fetchFromGitHub {
      owner = "anomalyco";
      repo = "crypt";
      inherit rev;
      hash = "sha256-2phocwOX6ajeM/uFtdNdssIX1lNYSJiHKa6sPlkIAa4=";
    };

    cargoHash = "sha256-KdxjgtucVZrPuantn+Ml9yChm3pV/sniTE3XFH3v53M=";

    # The desktop app and the CLI, as scripts/bundle-linux.sh builds them. --no-default-features
    # drops the `lab` test mode; a release build then opens the real profile (guard.rs) and
    # refuses test profiles, INBOX_PROFILE and headless runs.
    cargoBuildFlags = [
      "--package"
      "inbox-desktop"
      "--package"
      "inboxctl"
      "--no-default-features"
    ];

    # Upstream bundles without running cargo test; the suite is development-build (lab) tests.
    doCheck = false;

    # Stamps `Crypt 0.1.0 (14)` into --version and About, as scripts/bundle-linux.sh does from
    # Git (the dev branch's commit count). The Nix store is not a "direct" install, so the
    # app's self-updater defers to nix instead of staging its own.
    CRYPT_RELEASE_COMMIT = rev;
    CRYPT_BUILD_NUMBER = "14";

    nativeBuildInputs = [
      prev.copyDesktopItems
      prev.desktop-file-utils
      prev.makeWrapper
      prev.pkg-config
      # stylo's build script runs its mako templates through python3.
      prev.python3
    ];

    # fontconfig, wayland, vulkan-loader and mesa are not linked (nothing uses -l for them, as
    # upstream's .deb Depends show); the sys-crates that dlopen them still probe them through
    # pkg-config, and the wrapper below puts them on LD_LIBRARY_PATH at runtime.
    buildInputs = [
      prev.fontconfig
      prev.libxkbcommon
      prev.mesa
      prev.sqlite
      prev.vulkan-loader
      prev.wayland
    ];

    postInstall = ''
      install -Dm644 apps/desktop/assets/Inbox-512.png \
        "$out/share/icons/hicolor/512x512/apps/ly.anoma.inbox.png"
      install -Dm644 apps/desktop/assets/Inbox-192.png \
        "$out/share/icons/hicolor/192x192/apps/ly.anoma.inbox.png"
    '';

    # The app dlopens fontconfig, wayland, Vulkan and libGL (nothing links them, as its .deb's
    # Depends show), so they belong on LD_LIBRARY_PATH, not in buildInputs. Links and attachments
    # open through xdg-open.
    postFixup = ''
      wrapProgram "$out/bin/inbox" \
        --prefix PATH : ${final.lib.makeBinPath [ prev.xdg-utils ]} \
        --prefix LD_LIBRARY_PATH : ${
          final.lib.makeLibraryPath [
            prev.fontconfig
            prev.mesa
            prev.vulkan-loader
            prev.wayland
          ]
        }
    '';

    # scripts/bundle-linux.sh's ly.anoma.inbox.desktop, verbatim.
    desktopItems = [
      (prev.makeDesktopItem {
        name = "ly.anoma.inbox";
        exec = "inbox %u";
        icon = "ly.anoma.inbox";
        desktopName = "Crypt";
        categories = [
          "Network"
          "Email"
        ];
        mimeTypes = [
          "x-scheme-handler/mailto"
          "x-scheme-handler/inbox"
        ];
        startupWMClass = "ly.anoma.inbox";
        startupNotify = true;
      })
    ];

    meta = {
      description = "A local-first mail client: a server on each of your machines, any app as a window onto it";
      homepage = "https://github.com/anomalyco/crypt";
      license = final.lib.licenses.mit;
      mainProgram = "inbox";
      platforms = final.lib.platforms.linux;
    };
  };
}
