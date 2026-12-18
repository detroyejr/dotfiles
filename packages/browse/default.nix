final: prev: {
  browse = prev.rustPlatform.buildRustPackage {
    pname = "browse";
    version = "0.5.1";

    src = prev.fetchFromGitHub {
      owner = "anomalyco";
      repo = "browse";
      tag = "v0.5.1";
      hash = "sha256-JOKNQzI4jmu0IQMHq+Mxc8ClE9qSlSW4a++SdBrCJig=";
    };

    sourceRoot = "source/rust";
    cargoHash = "sha256-HSyv6K3/fY44Rs4VdXEZsj9XPO9sQBzEaHs+ww12Gbk=";
    cargoBuildFlags = [
      "--package"
      "browse"
      "--bin"
      "browse"
    ];

    # One integration test attempts to execute an installed package binary,
    # which the Nix sandbox does not allow.
    doCheck = false;

    installPhase = ''
      runHook preInstall

      install -Dm755 \
        "target/${prev.stdenv.hostPlatform.rust.cargoShortTarget}/release/browse" \
        "$out/bin/browse"
      install -Dm644 ../LICENSE "$out/share/licenses/browse/LICENSE"

      runHook postInstall
    '';

    meta = {
      description = "Browser automation CLI and MCP server for your real browser";
      homepage = "https://github.com/anomalyco/browse";
      license = final.lib.licenses.mit;
      mainProgram = "browse";
      platforms = final.lib.platforms.linux;
    };
  };
}
