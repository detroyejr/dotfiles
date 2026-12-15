# Helper definitions for Steam media shortcuts and artwork.
{
  pkgs,
  config,
  lib,
  chromium,
  apps ? null,
  includeNativeApps ? (apps == null),
  profileNamespace ? "falcon-media",
}:
let
  immichKioskScreensaver = pkgs.writeText "immich-kiosk-screensaver.html" ''
    <!doctype html>
    <html lang="en">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <meta http-equiv="refresh" content="0; url=https://kiosk.odp-1?filter_favorites=true" />
        <title>Immich Kiosk</title>
        <style>
          html, body {
            margin: 0;
            width: 100%;
            height: 100%;
            background: #000;
            color: #fff;
          }
        </style>
        <script>
          window.location.replace("https://kiosk.odp-1?filter_favorites=true");
        </script>
      </head>
      <body></body>
    </html>
  '';

  # Web apps exposed as non-Steam shortcuts in Steam Gaming Mode.
  chromiumMajor = lib.versions.major chromium.version;

  allMediaApps = {
    hulu = {
      name = "Hulu";
      url = "https://www.hulu.com/";
    };
    netflix = {
      name = "Netflix";
      url = "https://www.netflix.com/";
    };
    youtube = {
      name = "YouTube";
      url = "https://www.youtube.com/";
    };
    twitch = {
      name = "Twitch";
      url = "https://www.twitch.tv/";
    };
    disney-plus = {
      name = "Disney+";
      url = "https://www.disneyplus.com/";
    };
    prime-video = {
      name = "Prime Video";
      url = "https://www.amazon.com/gp/video/storefront";
    };
    luna = {
      name = "Luna";
      url = "https://luna.amazon.com/";
    };
    max = {
      name = "Max";
      url = "https://play.max.com/";
    };
    xbox-cloud-gaming = {
      name = "Xbox Cloud Gaming";
      url = "https://www.xbox.com/play";
      # xCloud throttles the Linux User-Agent; Chromium's Widevine support is
      # sufficient, so present an Edge/Windows user agent instead of installing Edge.
      chromiumArgs = [
        "--user-agent=Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/${chromiumMajor}.0.0.0 Safari/537.36 Edg/${chromiumMajor}.0.0.0"
      ];
    };
    immich-kiosk = {
      name = "Immich Kiosk";
      url = "https://kiosk.odp-1?filter_favorites=true";
    };
  };

  mediaApps = if apps == null then allMediaApps else lib.genAttrs apps (name: allMediaApps.${name});

  mkMediaApp =
    slug: app:
    let
      extraArgs = lib.concatMapStringsSep " " lib.escapeShellArg (app.chromiumArgs or [ ]);
    in
    pkgs.writeShellScript "falcon-media-${slug}" ''
      set -eu
      profile_dir="''${HOME}/.local/share/${profileNamespace}/${slug}"
      mkdir -p "$profile_dir"
      exec ${chromium}/bin/chromium \
        --app=${lib.escapeShellArg app.url} \
        --user-data-dir="$profile_dir" \
        --start-fullscreen \
        --no-first-run \
        --no-default-browser-check \
        --disable-session-crashed-bubble \
        --password-store=basic ${extraArgs}
    '';

  # The repo-wide plex-desktop overlay forces NVIDIA GL variables, which breaks
  # OpenGL on this Intel-only OptiPlex. Use an un-overridden build instead.
  plexDesktop = pkgs.plex-desktop.override { extraEnv = { }; };

  mkNativeApp =
    slug: exe:
    pkgs.writeShellScript "falcon-${slug}" ''
      set -eu
      unset LD_PRELOAD LD_LIBRARY_PATH LD_AUDIT
      unset QT_QPA_PLATFORM QT_STYLE_OVERRIDE
      exec ${exe} "$@"
    '';

  artworkPython = pkgs.python3.withPackages (ps: [ ps.pillow ]);

  allArtworkSpecs = [
    {
      slug = "hulu";
      name = "Hulu";
      mark = "hulu";
      label = "STREAMING";
      background = "#04100B";
      accent = "#1CE783";
    }
    {
      slug = "netflix";
      name = "Netflix";
      mark = "N";
      label = "STREAMING";
      background = "#0B0B0B";
      accent = "#E50914";
    }
    {
      slug = "youtube";
      name = "YouTube";
      mark = "YT";
      label = "VIDEO";
      background = "#0F0F0F";
      accent = "#FF0033";
    }
    {
      slug = "twitch";
      name = "Twitch";
      mark = "TW";
      label = "LIVE";
      background = "#0E0E10";
      accent = "#9146FF";
    }
    {
      slug = "disney-plus";
      name = "Disney+";
      mark = "D+";
      label = "STREAMING";
      background = "#030B45";
      accent = "#4A8BFF";
    }
    {
      slug = "prime-video";
      name = "Prime Video";
      mark = "pv";
      label = "STREAMING";
      background = "#061A24";
      accent = "#00A8E1";
    }
    {
      slug = "luna";
      name = "Luna";
      mark = "LU";
      label = "CLOUD GAMING";
      background = "#071B2B";
      accent = "#7FC8FF";
    }
    {
      slug = "max";
      name = "Max";
      mark = "max";
      label = "STREAMING";
      background = "#05092E";
      accent = "#7B5CFF";
    }
    {
      slug = "xbox-cloud-gaming";
      name = "Xbox Cloud Gaming";
      mark = "XB";
      label = "CLOUD GAMING";
      background = "#052B0E";
      accent = "#9BF00B";
    }
    {
      slug = "immich-kiosk";
      name = "Immich Kiosk";
      mark = "IK";
      label = "FAVORITES";
      background = "#0A1E2B";
      accent = "#67D7FF";
    }
    {
      slug = "plex";
      name = "Plex";
      mark = "▶";
      label = "MEDIA";
      background = "#101010";
      accent = "#E5A00D";
    }
    {
      slug = "plex-htpc";
      name = "Plex HTPC";
      mark = "▶";
      label = "HOME THEATER";
      background = "#101010";
      accent = "#E5A00D";
    }
  ];

  artworkSpecs = lib.filter (
    spec:
    builtins.elem spec.slug (
      builtins.attrNames mediaApps
      ++ lib.optionals includeNativeApps [
        "plex"
        "plex-htpc"
      ]
    )
  ) allArtworkSpecs;

  artworkSpecsJson = pkgs.writeText "falcon-artwork-specs.json" (builtins.toJSON artworkSpecs);

  renderArtwork = pkgs.writeScript "falcon-render-artwork" ''
    #!${artworkPython}/bin/python3
    import json
    import os
    import sys

    from PIL import Image, ImageDraw, ImageFilter, ImageFont

    bold_font = "${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans-Bold.ttf"
    regular_font = "${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf"

    def hex_rgb(value):
        value = value.lstrip("#")
        return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))

    def mix(a, b, t):
        return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))

    def contrast(color):
        r, g, b = color
        luminance = 0.299 * r + 0.587 * g + 0.114 * b
        return (8, 10, 12) if luminance > 145 else (255, 255, 255)

    def make_background(size, background_hex, accent_hex):
        width, height = size
        background = hex_rgb(background_hex)
        accent = hex_rgb(accent_hex)
        image = Image.new("RGB", size, background)
        draw = ImageDraw.Draw(image)
        blended = mix(background, accent, 0.28)
        for y in range(height):
            t = y / max(height - 1, 1)
            draw.line([(0, y), (width, y)], fill=mix(background, blended, t))

        glow = Image.new("RGBA", size, (0, 0, 0, 0))
        glow_draw = ImageDraw.Draw(glow)
        radius = int(min(width, height) * 0.75)
        glow_draw.ellipse(
            (width - radius, -radius, width + radius // 3, radius),
            fill=accent + (65,),
        )
        glow_draw.ellipse(
            (-radius // 2, height - radius, radius, height + radius // 3),
            fill=accent + (38,),
        )
        glow = glow.filter(ImageFilter.GaussianBlur(int(min(width, height) * 0.16)))
        return Image.alpha_composite(image.convert("RGBA"), glow).convert("RGB")

    def fit_font(draw, text, font_path, max_width, start_size, minimum=18):
        size = start_size
        while size > minimum:
            font = ImageFont.truetype(font_path, size)
            left, top, right, bottom = draw.textbbox((0, 0), text, font=font)
            if right - left <= max_width:
                return font
            size -= 2
        return ImageFont.truetype(font_path, minimum)

    def draw_badge(image, center, size, accent, mark):
        cx, cy = center
        left = cx - size // 2
        top = cy - size // 2
        shadow = Image.new("RGBA", image.size, (0, 0, 0, 0))
        shadow_draw = ImageDraw.Draw(shadow)
        shadow_draw.rounded_rectangle(
            (
                left + size // 18,
                top + size // 12,
                left + size + size // 18,
                top + size + size // 12,
            ),
            radius=size // 5,
            fill=(0, 0, 0, 110),
        )
        shadow = shadow.filter(ImageFilter.GaussianBlur(size // 16))
        result = Image.alpha_composite(image.convert("RGBA"), shadow).convert("RGB")
        draw = ImageDraw.Draw(result)
        draw.rounded_rectangle(
            (left, top, left + size, top + size),
            radius=size // 5,
            fill=accent,
        )
        font = fit_font(draw, mark, bold_font, int(size * 0.72), int(size * 0.52), 20)
        draw.text((cx, cy - size // 24), mark, font=font, fill=contrast(accent), anchor="mm")
        return result

    specs = json.loads(open(sys.argv[1], encoding="utf-8").read())
    out = sys.argv[2]
    os.makedirs(out, exist_ok=True)

    for spec in specs:
        slug = spec["slug"]
        name = spec["name"]
        mark = spec["mark"]
        label = spec["label"]
        background = spec["background"]
        accent_hex = spec["accent"]
        accent = hex_rgb(accent_hex)
        white = (255, 255, 255)
        outline = mix(accent, hex_rgb(background), 0.45)

        portrait = make_background((600, 900), background, accent_hex)
        draw = ImageDraw.Draw(portrait)
        draw.rounded_rectangle((28, 28, 572, 872), radius=44, outline=outline, width=3)
        portrait = draw_badge(portrait, (300, 330), 260, accent, mark)
        draw = ImageDraw.Draw(portrait)
        title_font = fit_font(draw, name, bold_font, 500, 96, 42)
        draw.text((300, 590), name, font=title_font, fill=white, anchor="mm")
        label_font = ImageFont.truetype(regular_font, 28)
        draw.text((300, 672), label, font=label_font, fill=accent, anchor="mm")
        draw.rounded_rectangle((250, 718, 350, 724), radius=3, fill=accent)
        portrait.save(os.path.join(out, f"{slug}_portrait.png"))

        wide = make_background((920, 430), background, accent_hex)
        draw = ImageDraw.Draw(wide)
        draw.rounded_rectangle((18, 18, 902, 412), radius=36, outline=outline, width=3)
        wide = draw_badge(wide, (225, 215), 220, accent, mark)
        draw = ImageDraw.Draw(wide)
        title_font = fit_font(draw, name, bold_font, 520, 82, 36)
        draw.text((620, 185), name, font=title_font, fill=white, anchor="mm")
        label_font = ImageFont.truetype(regular_font, 24)
        draw.text((620, 258), label, font=label_font, fill=accent, anchor="mm")
        wide.save(os.path.join(out, f"{slug}_wide.png"))

        hero = make_background((1920, 620), background, accent_hex).convert("RGBA")
        overlay = Image.new("RGBA", hero.size, (0, 0, 0, 0))
        overlay_draw = ImageDraw.Draw(overlay)
        for index in range(4):
            ring = 180 + index * 110
            overlay_draw.ellipse(
                (1450 - ring, 310 - ring, 1450 + ring, 310 + ring),
                outline=accent + (34,),
                width=10,
            )
        mark_font = fit_font(overlay_draw, mark, bold_font, 420, 380, 80)
        overlay_draw.text((1420, 320), mark, font=mark_font, fill=accent + (36,), anchor="mm")
        hero = Image.alpha_composite(hero, overlay).convert("RGB")
        hero.save(os.path.join(out, f"{slug}_hero.png"))

        logo = Image.new("RGBA", (1280, 720), (0, 0, 0, 0))
        draw = ImageDraw.Draw(logo)
        logo_font = fit_font(draw, name, bold_font, 1040, 170, 60)
        draw.text((640, 330), name, font=logo_font, fill=(255, 255, 255, 255), anchor="mm")
        label_font = ImageFont.truetype(regular_font, 36)
        draw.text((640, 494), label, font=label_font, fill=accent + (255,), anchor="mm")
        draw.rounded_rectangle((580, 548, 700, 556), radius=4, fill=accent + (255,))
        logo.save(os.path.join(out, f"{slug}_logo.png"))

        icon = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        draw = ImageDraw.Draw(icon)
        draw.rounded_rectangle((0, 0, 255, 255), radius=54, fill=accent + (255,))
        icon_font = fit_font(draw, mark, bold_font, 188, 138, 36)
        draw.text((128, 122), mark, font=icon_font, fill=contrast(accent) + (255,), anchor="mm")
        icon.save(os.path.join(out, f"{slug}_icon.png"))
  '';

  steamArtwork = pkgs.runCommand "falcon-steam-artwork" { } ''
    ${renderArtwork} ${artworkSpecsJson} $out
  '';

  artworkFor = slug: {
    Portrait = "${steamArtwork}/${slug}_portrait.png";
    Wide = "${steamArtwork}/${slug}_wide.png";
    Hero = "${steamArtwork}/${slug}_hero.png";
    Logo = "${steamArtwork}/${slug}_logo.png";
    Icon = "${steamArtwork}/${slug}_icon.png";
  };

  mediaShortcuts =
    map (slug: {
      AppName = mediaApps.${slug}.name;
      Exe = "${mkMediaApp slug mediaApps.${slug}}";
      StartDir = "/home/${config.defaultUser}";
      LaunchOptions = "";
      Icon = (artworkFor slug).Icon;
      Artwork = artworkFor slug;
      Tags = [ "Streaming" ];
    }) (builtins.attrNames mediaApps)
    ++ lib.optionals includeNativeApps [
      {
        AppName = "Plex";
        Exe = "${mkNativeApp "plex" (lib.getExe plexDesktop)}";
        StartDir = "/home/${config.defaultUser}";
        LaunchOptions = "";
        Icon = (artworkFor "plex").Icon;
        Artwork = artworkFor "plex";
        AllowOverlay = 0;
        Tags = [ "Streaming" ];
      }
      {
        AppName = "Plex HTPC";
        Exe = "${mkNativeApp "plex-htpc" (lib.getExe pkgs.plex-htpc)}";
        StartDir = "/home/${config.defaultUser}";
        LaunchOptions = "";
        Icon = (artworkFor "plex-htpc").Icon;
        Artwork = artworkFor "plex-htpc";
        AllowOverlay = 0;
        Tags = [ "Streaming" ];
      }
    ];

  mediaShortcutsJson = pkgs.writeText "falcon-media-shortcuts.json" (builtins.toJSON mediaShortcuts);

  pythonEnv = pkgs.python3.withPackages (ps: [ ps.vdf ]);

  addMediaShortcuts = pkgs.writeScript "falcon-add-media-shortcuts" ''
    #!${pythonEnv}/bin/python3
    import json
    import os
    import shutil
    import sys
    import time
    import zlib

    import vdf

    with open(sys.argv[1], encoding="utf-8") as manifest_file:
        managed = json.load(manifest_file)

    home = os.path.expanduser("~")
    roots = [
        os.path.join(home, ".local", "share", "Steam", "userdata"),
        os.path.join(home, ".steam", "steam", "userdata"),
        os.path.join(home, ".steam", "root", "userdata"),
    ]

    def make_appid(exe, name):
        crc = zlib.crc32((exe + name).encode("utf-8") + b"\0") & 0xFFFFFFFF
        appid = crc | 0x80000000
        return appid - 0x100000000 if appid >= 0x80000000 else appid

    artwork_suffixes = {
        "Portrait": "p.png",
        "Wide": ".png",
        "Hero": "_hero.png",
        "Logo": "_logo.png",
        "Icon": "_icon.png",
    }

    def sync_file(source, destination):
        with open(source, "rb") as source_file:
            source_data = source_file.read()
        if os.path.exists(destination):
            with open(destination, "rb") as destination_file:
                if destination_file.read() == source_data:
                    return
        temp_path = destination + ".tmp"
        with open(temp_path, "wb") as destination_file:
            destination_file.write(source_data)
        os.replace(temp_path, destination)

    seen = set()
    for root in roots:
        if not os.path.isdir(root):
            continue
        for user_id in sorted(os.listdir(root)):
            if not user_id.isdigit():
                continue
            user_dir = os.path.join(root, user_id)
            real_user_dir = os.path.realpath(user_dir)
            if real_user_dir in seen:
                continue
            seen.add(real_user_dir)

            shortcut_path = os.path.join(user_dir, "config", "shortcuts.vdf")
            os.makedirs(os.path.dirname(shortcut_path), exist_ok=True)
            original = None
            data = {}
            if os.path.exists(shortcut_path):
                with open(shortcut_path, "rb") as shortcut_file:
                    original = shortcut_file.read()
                if original.strip():
                    try:
                        data = vdf.binary_loads(original)
                    except Exception as exc:
                        backup = f"{shortcut_path}.bak.{int(time.time())}"
                        shutil.copy2(shortcut_path, backup)
                        print(f"Could not parse {shortcut_path}; backed up to {backup}: {exc}")
                        data = {}

            shortcuts = data.get("shortcuts")
            if not isinstance(shortcuts, dict):
                shortcuts = {}
                data["shortcuts"] = shortcuts

            grid_dir = os.path.join(user_dir, "config", "grid")

            for entry in managed:
                name = entry["AppName"]
                exe = entry["Exe"]
                appid = make_appid(exe, name)
                unsigned_appid = appid & 0xFFFFFFFF
                launch_id = (unsigned_appid << 32) | 0x02000000
                icon_path = entry.get("Icon", "")
                artwork = entry.get("Artwork", {})
                if artwork:
                    os.makedirs(grid_dir, exist_ok=True)
                    for slot, source in artwork.items():
                        suffix = artwork_suffixes.get(slot)
                        if suffix is None:
                            continue
                        for base_name in (str(unsigned_appid), str(launch_id)):
                            sync_file(source, os.path.join(grid_dir, base_name + suffix))
                    if "Icon" in artwork:
                        icon_path = os.path.join(grid_dir, f"{unsigned_appid}_icon.png")

                existing_key = None
                for key, value in shortcuts.items():
                    if isinstance(value, dict) and (
                        value.get("AppName") == name or value.get("appname") == name
                    ):
                        existing_key = key
                        break

                last_play_time = 0
                if existing_key is not None and isinstance(shortcuts.get(existing_key), dict):
                    last_play_time = shortcuts[existing_key].get("LastPlayTime", 0)

                shortcut = {
                    "appid": appid,
                    "AppName": name,
                    "Exe": exe,
                    "StartDir": entry.get("StartDir", home),
                    "icon": icon_path,
                    "ShortcutPath": "",
                    "LaunchOptions": entry.get("LaunchOptions", ""),
                    "IsHidden": 0,
                    "AllowDesktopConfig": 1,
                    "AllowOverlay": entry.get("AllowOverlay", 1),
                    "OpenVR": 0,
                    "Devkit": 0,
                    "DevkitGameID": "",
                    "LastPlayTime": last_play_time,
                    "FlatpakAppID": "",
                    "tags": {
                        str(index): tag
                        for index, tag in enumerate(entry.get("Tags", []))
                    },
                }

                if existing_key is None:
                    numeric_keys = [
                        int(key) for key in shortcuts if str(key).isdigit()
                    ]
                    key = str(max(numeric_keys, default=-1) + 1)
                else:
                    key = existing_key
                shortcuts[str(key)] = shortcut

            encoded = vdf.binary_dumps(data)
            if encoded != original:
                temp_path = shortcut_path + ".tmp"
                with open(temp_path, "wb") as shortcut_file:
                    shortcut_file.write(encoded)
                os.replace(temp_path, shortcut_path)
                print(f"Updated {shortcut_path}")
  '';
in
{
  inherit
    immichKioskScreensaver
    mediaShortcutsJson
    addMediaShortcuts
    plexDesktop
    ;
}
