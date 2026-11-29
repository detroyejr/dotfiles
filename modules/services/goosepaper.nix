{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.goosepaper;

  paperConfig = pkgs.writers.writeJSON "goosepaper.json" ({ version = 2; } // cfg.settings);

  opdsCatalog =
    pkgs.writers.writePython3 "goosepaper-opds"
      {
        flakeIgnore = [
          "E501"
          "W503"
        ];
      }
      ''
        # Keep this Python at two-space indent: nix strips the closing
        # delimiter's indentation, and the writer needs it flush-left.
        import datetime
        import html
        import pathlib
        import sys
        import urllib.parse

        directory = pathlib.Path(sys.argv[1])
        entries = []
        for path in sorted(
            directory.glob("*.epub"), key=lambda p: p.stat().st_mtime, reverse=True
        ):
            updated = datetime.datetime.fromtimestamp(
                path.stat().st_mtime, datetime.timezone.utc
            ).strftime("%Y-%m-%dT%H:%M:%SZ")
            entries.append(
                "<entry>"
                "<id>urn:goosepaper:" + html.escape(path.name) + "</id>"
                "<title>" + html.escape(path.stem.replace("-", " ")) + "</title>"
                "<updated>" + updated + "</updated>"
                '<link rel="http://opds-spec.org/acquisition"'
                ' type="application/epub+zip"'
                ' href="' + urllib.parse.quote(path.name) + '"/>'
                "</entry>"
            )
        now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
        xml = (
            '<?xml version="1.0" encoding="UTF-8"?>'
            '<feed xmlns="http://www.w3.org/2005/Atom">'
            "<id>urn:goosepaper:daily</id>"
            "<title>Goosepaper</title>"
            "<updated>" + now + "</updated>"
            '<link rel="self" href="catalog.xml"'
            ' type="application/atom+xml;profile=opds-catalog;kind=acquisition"/>'
            + "".join(entries)
            + "</feed>"
        )
        (directory / "catalog.xml").write_text(xml)
      '';

  # AI curation: fetch every source once, ask the OpenCode server to dedup +
  # categorize into sections + write a briefing, then render with section
  # divider chapters. Keeps all stories unless they are duplicates.
  curate =
    pkgs.writers.writePython3 "goosepaper-curate"
      {
        libraries = [ cfg.package ];
        flakeIgnore = [
          "E501"
          "W503"
        ];
      }
      ''
        import json
        import os
        import re
        import sys

        import bs4
        import requests

        from goosepaper.goosepaper import Goosepaper
        from goosepaper.story import Story
        from goosepaper.storyprovider.storyprovider import StoryProvider
        from goosepaper.util import construct_story_providers_from_source_configs

        class PrefetchedStories(StoryProvider):
            def __init__(self, stories):
                self._stories = stories

            def get_stories(self):
                return self._stories

        def generate(base_url, password, prompt):
            response = requests.post(
                base_url.rstrip("/") + "/api/experimental/generate/text",
                auth=("opencode", password),
                json={"prompt": prompt},
                timeout=600,
            )
            response.raise_for_status()
            return response.json()["data"]["text"]

        # No legitimate morning-paper article is this long; anything over the
        # cap is a changelog or monitoring dump and would eat the whole issue.
        MAX_STORY_WORDS = 6000

        def truncate_story(story, cap=MAX_STORY_WORDS):
            if story.word_count() <= cap:
                return story
            soup = bs4.BeautifulSoup(story.body_html, "lxml")
            container = soup.body or soup
            budget = cap
            kept = []
            for node in list(container.children):
                text = node.get_text(" ", strip=True) if isinstance(node, bs4.Tag) else str(node)
                words = len(text.split())
                if words >= budget:
                    break
                budget -= words
                kept.append(str(node))
            kept.append("<p><em>(truncated — this entry is unusually long)</em></p>")
            story.body_html = "".join(kept)
            print(f"Truncated a story to {cap} words")
            return story

        def build_epub(paper, paper_cfg, brief_story, loose, groups, path):
            from uuid import uuid4

            from ebooklib import epub

            from goosepaper.goosepaper import _get_style

            style_obj = _get_style(paper_cfg.get("style", ""))
            book = epub.EpubBook()
            title = " ".join(f"{paper.title} - {paper.subtitle}".split()).strip(" -")
            book.set_title(title)
            book.set_language("en")
            book.add_item(
                epub.EpubItem(
                    uid="style_default",
                    file_name="style/default.css",
                    media_type="text/css",
                    content=style_obj.get_epub_css(
                        font_size=paper_cfg.get("font_size", 14),
                        body_font=paper_cfg.get("body_font"),
                    ),
                )
            )

            def chapter(story):
                story = truncate_story(story)
                ch = epub.EpubHtml(
                    title=story.headline,
                    file_name=f"{uuid4().hex}.xhtml",
                    lang="en",
                )
                ch.content = story.to_html()
                book.add_item(ch)
                return ch

            brief_ch = chapter(brief_story) if brief_story else None
            loose_chs = [chapter(story) for story in loose]
            group_chs = [
                (chapter(Story(name, body_text="")), [chapter(story) for story in items])
                for name, items in groups
            ]
            content = (
                ([brief_ch] if brief_ch else [])
                + loose_chs
                + [ch for divider, chs in group_chs for ch in [divider, *chs]]
            )

            # TOC: briefing and sections at the top level, stories nested
            # under their section divider. The nav page stays out of the
            # spine so the book opens on content, not a wall of links.
            book.toc = (
                ([brief_ch] if brief_ch else [])
                + loose_chs
                + [(divider, chs) for divider, chs in group_chs]
            )
            book.add_item(epub.EpubNcx())
            book.add_item(epub.EpubNav())
            book.spine = content
            epub.write_epub(path, book)

        config_path, epub_path = sys.argv[1], sys.argv[2]
        sections = [s for s in sys.argv[3].split("|") if s] if len(sys.argv) > 3 else []
        base_url = os.environ.get("CURATION_BASE_URL", "http://127.0.0.1:46279")
        model = os.environ.get("CURATION_MODEL") or None
        password = os.environ.get("OPENCODE_SERVER_PASSWORD", "")

        with open(config_path) as fh:
            cfg = json.load(fh)

        providers = construct_story_providers_from_source_configs(cfg["sources"])
        stories = []
        weather = []
        for provider in providers:
            try:
                got = provider.get_stories() or []
            except Exception as err:
                print(f"Sad honk :/ source failed: {err}")
                continue
            # The weather provider emits one self-titled story; it reads as
            # its own section, so it stays out of LLM curation entirely.
            if "Weather" in type(provider).__name__:
                weather.extend(got)
            else:
                stories.extend(got)

        briefing = ""
        assignment = {}
        if stories and base_url:
            articles = [
                {
                    "index": index,
                    "title": story.headline,
                    "source": story.byline or "",
                    "excerpt": " ".join(story.plain_text().split()[:200]),
                }
                for index, story in enumerate(stories)
            ]
            prompt = (
                "You are the editor of a personal daily morning paper. Deduplicate "
                "articles that cover the same event (keep the best one), assign each "
                "remaining article to exactly one section, and write a 3-5 sentence "
                "briefing of the day's most important stories. Only use these section "
                "names: " + ", ".join(sections) + ". Do not invent sections. Respond "
                "with ONLY a JSON object of shape {\"briefing\": str, \"assignments\": "
                "[{\"index\": int, \"section\": str}]} covering every article index. "
                "Articles: " + json.dumps(articles)
            )
            reply = generate(base_url, password, prompt)
            match = re.search(r"\{.*\}", reply, re.S)
            if match:
                data = json.loads(match.group(0))
                briefing = data.get("briefing", "")
                assignment = {
                    int(a["index"]): a.get("section", "") for a in data.get("assignments", [])
                }
            else:
                print("Sad honk :/ curation reply was not JSON; keeping flat order")

        # Structure: an optional briefing, unassigned stories in feed order,
        # then one divider per section with its stories nested underneath.
        brief_story = (
            Story("Morning Briefing", body_text=briefing, byline="The Editors")
            if briefing
            else None
        )
        loose = list(weather)
        grouped = {}
        for index, story in enumerate(stories):
            section = assignment.get(index, "")
            if section:
                grouped.setdefault(section, []).append(story)
            else:
                loose.append(story)
        extra = [s for s in grouped if s not in sections]
        groups = [
            (section, grouped.get(section) or [])
            for section in sections + extra
            if grouped.get(section)
        ]

        paper = Goosepaper(
            story_providers=[PrefetchedStories(stories)],
            title=cfg.get("paper", {}).get("title"),
            datetime_format=cfg.get("paper", {}).get("datetime_format"),
        )
        build_epub(paper, cfg, brief_story, loose, groups, epub_path)
      '';
in
{
  options.services.goosepaper = {
    enable = lib.mkEnableOption "Goosepaper daily EPUB news digest";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.goosepaper;
      description = "The goosepaper package to use.";
    };

    schedule = lib.mkOption {
      type = lib.types.str;
      default = "*-*-* 06:00:00";
      description = "Systemd calendar expression for the digest timer.";
    };

    outputDir = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/goosepaper";
      description = "Directory that receives daily EPUBs and the OPDS catalog.";
    };

    retentionDays = lib.mkOption {
      type = lib.types.int;
      default = 14;
      description = "Delete generated EPUBs older than this many days.";
    };

    syncTargets = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        rsync targets (user@host:path) that receive each daily EPUB, e.g. a
        BookOrbit library dock on another host.
      '';
    };

    syncKeyFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = "/home/${config.defaultUser}/.ssh/mini_rsa";
      description = "ssh private key used to reach syncTargets.";
    };

    vhost = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Nginx virtual host name that serves the EPUBs and OPDS catalog,
        e.g. goosepaper.odp-1. Requires the odp-CA certificates.
      '';
    };

    settings = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      description = ''
        Goosepaper config (everything except `version`): `paper` and `sources`.
        See https://github.com/j6k4m8/goosepaper.
      '';
    };

    curation = {
      enable = lib.mkEnableOption ''
        AI curation via the OpenCode server: dedup + section assignment +
        morning briefing. Stories become sections in the EPUB.
      '';

      model = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Provider/model for curation (providerID/modelID). Defaults to the server's default model.";
      };

      sections = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "World"
          "Business & Fintech"
          "AI & Tech"
          "Politics"
          "Opinion"
        ];
        description = "Section names the editor may use, in display order.";
      };
    };

    opencodeUrl = lib.mkOption {
      type = lib.types.str;
      default = "http://127.0.0.1:46279";
      description = "Base URL of the OpenCode server used for curation.";
    };

    passwordFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        File containing the OpenCode server password (basic auth, user
        `opencode`). Must be an OPENCODE_SERVER_PASSWORD= line when used with
        systemd's environmentFile, e.g. a sops template.
      '';
    };

    curationPasswordSecret = lib.mkOption {
      type = lib.types.str;
      default = "opencode/password";
      description = ''
        Name of the sops secret holding the OpenCode server password, used to
        generate the curation environment file. Requires curation to be enabled.
      '';
    };

    feedTokenSecret = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Name of the sops secret with the FreshRSS output-feed token. When set,
        `@FRESHRSS_TOKEN@` in `settings` source URLs is substituted at runtime
        and never lands in the store.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    fonts.packages = with pkgs; [ dejavu_fonts ];

    sops.secrets = lib.mkIf (cfg.feedTokenSecret != null) {
      ${cfg.feedTokenSecret} = {
        owner = config.defaultUser;
        group = config.defaultUser;
      };
    };

    sops.templates."goosepaper.env" = lib.mkIf (cfg.curation.enable || cfg.feedTokenSecret != null) {
      content = lib.concatStringsSep "\n" (
        lib.optional (cfg.curation.enable) "OPENCODE_SERVER_PASSWORD=${
          config.sops.placeholder.${cfg.curationPasswordSecret}
        }"
        ++ lib.optionals (cfg.feedTokenSecret != null) [
          "FRESHRSS_TOKEN=${config.sops.placeholder.${cfg.feedTokenSecret}}"
        ]
      );
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.outputDir} 0755 ${config.defaultUser} ${config.defaultUser} -"
    ];

    systemd.services.goosepaper = {
      description = "Build the daily goosepaper EPUB";
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      environment = {
        CURATION_BASE_URL = cfg.opencodeUrl;
        # requests uses its own CA bundle, not the system store the odp-CA
        # certificates live in.
        REQUESTS_CA_BUNDLE = "/etc/ssl/certs/ca-certificates.crt";
      }
      // lib.optionalAttrs (cfg.curation.model != null) {
        CURATION_MODEL = cfg.curation.model;
      };
      path = with pkgs; [
        coreutils
        findutils
        openssh
        rsync
      ];
      script =
        let
          syncKey = lib.optionalString (
            cfg.syncKeyFile != null
          ) "-e 'ssh -i ${cfg.syncKeyFile} -o BatchMode=yes -o StrictHostKeyChecking=accept-new'";
          # FreshRSS feed tokens never reach the store: the rendered config
          # lives in a private runtime dir, not next to the served EPUBs.
          renderCmd = lib.optionalString (cfg.feedTokenSecret != null) ''
            (umask 077 && sed "s/@FRESHRSS_TOKEN@/$FRESHRSS_TOKEN/g" ${paperConfig} > /run/goosepaper/goosepaper.json)
          '';
          sourceConfig =
            if cfg.feedTokenSecret != null then "/run/goosepaper/goosepaper.json" else "${paperConfig}";
          buildCmd =
            if cfg.curation.enable then
              "${curate} ${sourceConfig} ${cfg.outputDir}/goosepaper-$today.epub ${lib.escapeShellArg (lib.concatStringsSep "|" cfg.curation.sections)}"
            else
              "${cfg.package}/bin/goosepaper -c ${sourceConfig} -o ${cfg.outputDir}/goosepaper-$today.epub";
        in
        ''
          today=$(date +%F)
          ${renderCmd}
          ${buildCmd}
          find ${cfg.outputDir} -maxdepth 1 -name '*.epub' -mtime +${toString cfg.retentionDays} -delete
          ${opdsCatalog} ${lib.escapeShellArg cfg.outputDir}
          ${lib.concatMapStringsSep "\n" (
            target: "rsync -a ${syncKey} ${cfg.outputDir}/goosepaper-$today.epub ${lib.escapeShellArg target}/"
          ) cfg.syncTargets}
        '';
      serviceConfig = {
        Type = "oneshot";
        User = config.defaultUser;
        Group = config.defaultUser;
        RuntimeDirectory = "goosepaper";
        RuntimeDirectoryMode = "0700";
        EnvironmentFile = lib.mkIf (cfg.curation.enable || cfg.feedTokenSecret != null) (
          if cfg.passwordFile != null then cfg.passwordFile else config.sops.templates."goosepaper.env".path
        );
      };
    };

    systemd.timers.goosepaper = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = cfg.schedule;
        Persistent = true;
      };
    };

    services.nginx.virtualHosts = lib.mkIf (cfg.vhost != null) {
      ${cfg.vhost} = {
        forceSSL = true;
        sslCertificate = "/var/lib/odp-ca/edge.crt";
        sslCertificateKey = "/var/lib/odp-ca/edge.key";
        locations."/" = {
          root = cfg.outputDir;
          extraConfig = "autoindex on;\n";
        };
      };
    };
  };
}
