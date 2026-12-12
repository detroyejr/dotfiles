final: prev: {
  rustdesk = prev.rustdesk.overrideAttrs (old: {
    buildInputs = old.buildInputs ++ [ prev.pipewire ];
    postFixup = (old.postFixup or "") + ''
      substituteInPlace $out/share/applications/rustdesk.desktop \
        --replace-fail 'Exec=rustdesk' 'Exec=env GDK_BACKEND=x11 rustdesk'
    '';
  });
}
