final: prev:
let
  pname = "plexamp";
  version = "5.0.2";

  src = prev.fetchurl {
    url = "https://plexamp.plex.tv/desktop/Plexamp-${version}-x86_64.AppImage";
    name = "${pname}-${version}.AppImage";
    hash = "sha256-kkmuwZEcMRZhEcsoFSNGAPZavqLWQEzkPzbdBdQhMi0=";
  };

  appimageContents = prev.appimageTools.extract {
    inherit pname version src;

    # The bundled libwayland-client is too old for recent Mesa EGL and causes
    # "Could not create default EGL display: EGL_BAD_PARAMETER. Aborting...".
    # Let WebKitGTK use the newer one from the FHS environment instead.
    postExtract = ''
      rm -f $out/usr/lib/libwayland-client.so*
    '';
  };
in
{
  plexamp = prev.symlinkJoin {
    name = "plexamp-wrapped";
    paths = [
      (prev.appimageTools.wrapAppImage {
        inherit pname version;
        contents = appimageContents;

        extraInstallCommands = ''
          install -m 444 -D ${appimageContents}/Plexamp.desktop \
            $out/share/applications/Plexamp.desktop
          cp -r ${appimageContents}/usr/share/icons/hicolor $out/share/icons/
          substituteInPlace $out/share/applications/Plexamp.desktop \
            --replace 'Exec=Plexamp' 'Exec=plexamp'
        '';

        meta = (prev.plexamp.meta or { }) // {
          mainProgram = "plexamp";
        };
      })
    ];
    buildInputs = [ prev.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/plexamp \
        --set XDG_CONFIG_HOME "/home/detroyejr/.config"
    '';
  };
}
