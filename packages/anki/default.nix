final: prev: {
  anki = prev.anki.overrideAttrs (old: {
    env = old.env // {
      # nixpkgs' orjson wheel is a compatibility alias that depends on meteorjson.
      # Include its wheel in Anki's offline uv wheelhouse.
      UV_FIND_LINKS = final.runCommand "anki-uv-wheels-with-meteorjson" { } ''
        mkdir -p $out
        ln -s ${old.env.UV_FIND_LINKS}/*.whl $out/
        ln -s ${final.python3Packages.meteorjson.dist}/*.whl $out/
      '';
    };
  });
}
