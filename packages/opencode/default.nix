{ inputs, system }:
final: _prev:
let
  upstreamDesktopHashes =
    (builtins.fromJSON (builtins.readFile "${inputs.opencode}/nix/hashes.json")).desktop;
  desktopHashes = upstreamDesktopHashes // {
    cargoGit = upstreamDesktopHashes.cargoGit // {
      "https://github.com/anomalyco/rune#ec7aade8c856af229a291162ddd38b85c564b8e7" =
        "sha256-+Rz0qc5w9M44MHaebts5+ESDIIjxGLvcOQo6mT03a+c=";
    };
  };
in
{
  opencode = inputs.opencode.packages.${system}.default;

  opencode-desktop =
    (inputs.opencode.packages.${system}.opencode-desktop.override {
      opencode = final.opencode;
      inherit desktopHashes;
    }).overrideAttrs
      (old: {
        env = old.env // {
          OPENCODE_RUNE_EMBED_I18N = "1";
          OPENCODE_RUNE_PACKAGED = "1";
        };
        buildInputs = (old.buildInputs or [ ]) ++ [ final.aws-lc ];
        postInstall =
          let
            start = "# Externalized non-English locales emitted by crates/opencode-i18n/build.rs when";
            end = "install -Dm644 LICENSE";
            sections = final.lib.splitString start old.postInstall;
            trailing = final.lib.splitString end (builtins.elemAt sections 1);
          in
          if builtins.length sections != 2 || builtins.length trailing != 2 then
            throw "OpenCode Nix packaging: failed to locate the external i18n install block"
          else
            builtins.head sections + end + builtins.elemAt trailing 1;
      });
}
