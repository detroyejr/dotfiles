_final: _prev: {
  nvidiaOpenDmaMappingFix =
    package:
    package.overrideAttrs (old: {
      passthru = old.passthru // {
        open = old.passthru.open.overrideAttrs (open: {
          patches = (open.patches or [ ]) ++ [ ./mapping-fix.patch ];
        });
      };
    });
}
