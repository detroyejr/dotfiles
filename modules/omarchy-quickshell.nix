{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.omarchy-quickshell;
  firefoxKiosk = pkgs.writeShellScriptBin "firefox-kiosk" ''
    profile="''${XDG_DATA_HOME:-$HOME/.local/share}/firefox-kiosk"
    mkdir -p "$profile"
    # The idle service dismisses the kiosk with SIGTERM, which Firefox treats
    # as a crash. Keep it from prompting to restore sessions or enter safe
    # mode on the next launch.
    cat > "$profile/user.js" <<'EOF'
    user_pref("browser.sessionstore.resume_from_crash", false);
    user_pref("toolkit.startup.max_resumed_crashes", 9999);
    EOF
    exec firefox \
      --no-remote \
      --profile "$profile" \
      --name firefox-kiosk \
      --class firefox-kiosk \
      --new-window \
      --kiosk "$@"
  '';
  omarchy = pkgs.omarchy-quickshell.overrideAttrs (attrs: {
    # The native screensaver package provides omarchy-launch-screensaver and
    # omarchy-screensaver, which would shadow the kiosk overrides below.
    runtimeInputs = builtins.filter (input: (input.pname or "") != "omarchy-screensaver") (
      attrs.runtimeInputs or [ ]
    );

    postPatch = (attrs.postPatch or "") + ''
      # Hyprpaper doesn't work with  webp so we'll convert.
      find themes -type f -iname "*.webp" -exec sh -c '${lib.getBin pkgs.imagemagick}/bin/magick "$1" "''${1%.*}.jpg"' _ {} \; \
        && find themes -type f -iname "*.webp" -delete

      substituteInPlace bin/omarchy-theme-bg-switcher \
        --replace-fail \
          'omarchy-menu-images \' \
          'omarchy-menu-images --lazy-thumbnails \'

      # Keep Apps as the apps-provider submenu; an action takes precedence over provider.
      substituteInPlace default/omarchy/omarchy-menu.jsonc \
        --replace-fail \
          ',"action":"omarchy-shell omarchy.dock apps"' \
          ""

      substituteInPlace shell/plugins/services/idle/Service.qml \
        --replace-fail \
          'command: ["pkill", "-f", "[/]usr/lib/omarchy-screensaver/omarchy-screensaver"]' \
          'command: ["pkill", "-f", "[f]irefox.*--class firefox-kiosk"]'

      # The fullscreen kiosk registers a Wayland idle-inhibit when it maps,
      # and Hyprland answers every inhibitor-obeying notifier with a "resumed"
      # event, so the idle monitor reads the kiosk launch itself as the user
      # returning and pkills the screensaver when the launch grace expires.
      # The lock service already uses the input-only (v2) notifier; use it
      # here too so only real input dismisses the screensaver. D-Bus app
      # inhibits are still honored via the screensaver helper.
      substituteInPlace shell/plugins/services/idle/Service.qml \
        --replace-fail \
          'respectInhibitors: true' \
          'respectInhibitors: false'

      # The idle service launches through a login shell, and the upstream
      # wrapper puts the native omarchy-screensaver package ahead of this one
      # on PATH. Call the kiosk directly so the native binary can't win.
      # substituteInPlace shell/plugins/services/idle/Service.qml \
      #   --replace-fail \
      #     ']] || omarchy-launch-screensaver' \
      #     ']] || firefox-kiosk https://kiosk.odp-1'

      substituteInPlace shell/plugins/services/idle/Service.qml \
        --replace-fail \
          'readonly property int lockTimeoutSeconds: secondsFromConfig(idleConfig.lock, defaultLockSeconds)' \
          'readonly property int lockTimeoutSeconds: root.screensaverEnabled
        ? root.screensaverTimeoutSeconds + 3600
        : secondsFromConfig(idleConfig.lock, defaultLockSeconds)'

      # Hyprland's animations master switch stays on so owed keeps playing
      # its background loops and intros (the daemon and Omarchy's intro
      # scripts animate only while animations:enabled reads true). Pin the
      # shell to reduce-motion so dock, bar and panel transitions stay
      # instant, as they were with the master switch off.
      substituteInPlace shell/Commons/Style.qml \
        --replace-fail \
        'root.reduceMotion = json.bool === false' \
        'root.reduceMotion = true'

      cat > bin/omarchy-launch-screensaver <<'EOF'
      #!/usr/bin/env bash
      if omarchy-toggle-enabled screensaver-off && [[ "''${1:-}" != "force" ]]; then
        exit 1
      fi
      if [[ "''${1:-}" == "force" ]]; then
        shift
      fi
      exec firefox-kiosk https://kiosk.odp-1 "$@"
      EOF
      chmod +x bin/omarchy-launch-screensaver

      cat > bin/omarchy-screensaver <<'EOF'
      #!/usr/bin/env bash
      exec firefox-kiosk https://kiosk.odp-1 "$@"
      EOF
      chmod +x bin/omarchy-screensaver

      substituteInPlace bin/omarchy-system-lock \
        --replace-fail \
          "screensaver='[/]usr/lib/omarchy-screensaver/omarchy-screensaver'" \
          "screensaver='[f]irefox.*--class firefox-kiosk'"
    '';

    postInstall = (attrs.postInstall or "") + ''
      install -d "$out/share/omarchy/shell/plugins/splash"
      cp -r ${../dotfiles/omarchy/plugins/splash}/. "$out/share/omarchy/shell/plugins/splash"
    '';
  });
in
{
  config = lib.mkIf cfg.enable {
    sops.secrets."glance/piholePassword" = {
      owner = "detroyejr";
    };
    programs.omarchy-quickshell = {
      package = omarchy;
      background = {
        enable = true;
        # Theme background stills, switch intros and the loops owe plays.
        assets.enable = true;
      };
      owe.enable = true;
      menu.enable = true;
      settings.disabledPlugins = [ "omarchy.notifications" ];
      launcher.hiddenEntries = [
        "Amap"
        "Basecamp"
        "Bilibili"
        "DeepSeek"
        "Discord"
        "Google Contacts"
        "Google Maps"
        "Google Messages"
        "Google Photos"
        "HEY"
        "Qwen"
        "Weibo"
        "WhatsApp"
        "Zoom"
      ];
    };

    users.users.${config.defaultUser}.packages =
      with pkgs;
      [
        foot
        chromium
        firefox
      ]
      ++ [ firefoxKiosk ];

    fonts.packages = lib.mkBefore [ omarchy ];
  };
}
