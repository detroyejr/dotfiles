final: prev: {
  gdm = prev.gdm.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./timed-login.patch ];
  });
}
