final: prev:
let
  py = prev.python3Packages;

  remarkapy = py.buildPythonPackage rec {
    pname = "remarkapy";
    version = "0.3.1";
    pyproject = true;
    src = prev.fetchPypi {
      inherit pname version;
      hash = "sha256-lpSZ7JimAdqrM2jgmJg9rpVeS1Mw4Ypt54gDtWyc/NA=";
    };
    build-system = with py; [ setuptools ];
    dependencies = with py; [
      crc32c
      httpx
      pydantic
      pydantic-settings
    ];
    doCheck = false;
  };
in
{
  goosepaper = py.buildPythonPackage {
    pname = "goosepaper";
    version = "0.8.1-unstable-2026-11-13";
    pyproject = true;
    src = prev.fetchFromGitHub {
      owner = "j6k4m8";
      repo = "goosepaper";
      rev = "9b3a3f018c189313a4e3f4ebdeed6cdd2a46ba52";
      hash = "sha256-uIIXRoFF79SxcpRGVlPU+eVO8HX4UB83IhfwrlNrtkk=";
    };
    # Sections end-to-end: per-source `section` titles on RSS stories, and
    # section-grouped chapters (nested TOC, divider pages, no nav in the
    # spine) in the EPUB renderer.
    patches = [ ./sections.patch ];
    build-system = with py; [ setuptools ];
    # Register extra source types ("onthisday", "recentdeaths") through
    # goosepaper's own plugin registry. The module is copied in and imported
    # from the package __init__ (console scripts inject site-packages via
    # sys.path at runtime, where .pth files are NOT processed).
    postInstall = ''
            site=$out/${py.python.sitePackages}
            cp ${./onthisday.py} $site/goosepaper_onthisday.py
            cat >> $site/goosepaper/__init__.py <<'PYEOF'

      try:
          import goosepaper_onthisday  # noqa: E402,F401
      except Exception:
          pass
      PYEOF
    '';
    dependencies = with py; [
      beautifulsoup4
      ebooklib
      feedparser
      lxml
      lxml-html-clean
      pillow
      readability-lxml
      remarkapy
      requests
      weasyprint
    ];
    doCheck = false;
    pythonImportsCheck = [
      "goosepaper"
      "goosepaper.goosepaper"
    ];
    meta = {
      description = "Generate and deliver a daily newspaper PDF or EPUB";
      homepage = "https://github.com/j6k4m8/goosepaper";
      license = prev.lib.licenses.asl20;
      mainProgram = "goosepaper";
    };
  };
}
