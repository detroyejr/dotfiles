final: prev: {
  sigil = prev.sigil.overrideAttrs (
    finalAttrs: previousAttrs: {
      version = "2.8.6";

      src = prev.fetchFromGitHub {
        owner = "Sigil-Ebook";
        repo = "Sigil";
        tag = finalAttrs.version;
        hash = "sha256-NMQs6yeg7ZnenoSmTNHpFeHipVjLMIMDNrv3ERlfvTY=";
      };
    }
  );
}
