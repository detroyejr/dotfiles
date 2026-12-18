{
  inputs,
  pkgs,
  config,
  lib,
  ...
}:
let
  cfg = config.programs.hyprland;
  inherit (import ./utils.nix { inherit pkgs lib; }) mkHyprlandConfig;

  # The Omarchy boot splash: the Plymouth theme the shell package ships
  # (share/omarchy/default/plymouth), moved to NixOS's theme path, as
  # plymouthd reads themes from /etc/plymouth/themes, not /usr/share. The
  # theme's shutdown icon resolves ../../../../../var/lib/omarchy/login/
  # shutdown.png against its dir, which from /etc/plymouth/themes/omarchy
  # lands on the same /var path omarchy-theme-set-splash-colors writes.
  omarchyPlymouth =
    let
      omarchy = config.programs.omarchy-quickshell.finalPackage;
    in
    pkgs.runCommand "omarchy-plymouth-theme" { } ''
      install -d "$out/share/plymouth/themes/omarchy"
      cp -r "${omarchy}/share/omarchy/default/plymouth/." "$out/share/plymouth/themes/omarchy/"
      substituteInPlace "$out/share/plymouth/themes/omarchy/omarchy.plymouth" \
        --replace-fail "/usr/share/plymouth/themes/omarchy" "/etc/plymouth/themes/omarchy"
    '';
in
{
  imports = [
    ./gtk.nix
    ./omarchy-quickshell.nix
  ];

  options = {
    font = lib.mkOption {
      default = {
        name = "Input Mono";
        size = "11";
        scale = "1";
      };
      type = lib.types.attrs;
      description = "Font settings used across the UI (name, size, scale).";
    };
    cursor = lib.mkOption {
      default = {
        name = "Bibata-Modern-Ice";
        size = "14";
        package = pkgs.bibata-cursors;
      };
      type = lib.types.attrs;
      description = "Cursor theme settings (cursor name, size and package).";
    };
  };

  config = lib.mkIf cfg.enable {

    # The Omarchy loading screen at boot: the theme's logo and progress bar
    # from the bootloader until the login screen, which the shell's startup
    # cover (shell/startup-cover.qml) then carries until the desktop is
    # ready. Upstream draws the same look on the firmware framebuffer with
    # its own initcpio splash; Plymouth is the NixOS equivalent.
    boot = {
      # Keep the console dark around the splash, matching upstream's kernel
      # parameters (default/boot/cmdline-defaults.conf); "splash" itself is
      # added by the plymouth enable below. consoleLogLevel is the option
      # behind the loglevel= param, so 0 wins over its default of 4, which
      # would otherwise land after the list below and take it back.
      consoleLogLevel = 0;
      kernelParams = [
        "quiet"
        "systemd.show_status=false"
        "rd.udev.log_level=0"
        "vt.global_cursor_default=0"
      ];
      plymouth = {
        enable = true;
        theme = "omarchy";
        themePackages = [ omarchyPlymouth ];
      };
    };

    environment.etc."xdg/hypr/hyprland.lua".source = mkHyprlandConfig config;
    environment.sessionVariables = {
      OMARCHY_PATH = "/etc/omarchy";
      XDG_CONFIG_HOME = "/etc/xdg";
    };

    xdg.icons.fallbackCursorThemes = [ config.cursor.name ];

    # Set Firefox as default browser
    xdg.mime = {
      enable = true;
      defaultApplications = lib.mkIf config.programs.firefox.enable {
        "text/html" = "firefox.desktop";
        "text/pdf" = "firefox.desktop";
        "x-scheme-handler/http" = "firefox.desktop";
        "x-scheme-handler/https" = "firefox.desktop";
        "x-scheme-handler/about" = "firefox.desktop";
        "x-scheme-handler/unknown" = "firefox.desktop";
      };
    };

    environment.etc."xdg/user-dirs.dirs".text = ''
      XDG_DESKTOP_DIR="$HOME/Desktop"
      XDG_DOCUMENTS_DIR="$HOME/Documents"
      XDG_DOWNLOAD_DIR="$HOME/Downloads"
      XDG_MUSIC_DIR="$HOME/Music"
      XDG_PICTURES_DIR="$HOME/Documents/Sync/Pictures"
      XDG_PUBLICSHARE_DIR="$HOME/Public"
      XDG_TEMPLATES_DIR="$HOME/Templates"
      XDG_VIDEOS_DIR="$HOME/Documents/Videos"
    '';

    xdg.portal = {
      config.common.default = "*";
      enable = true;
      extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
      xdgOpenUsePortal = true;
    };

    programs = {
      hyprland = {
        withUWSM = true;
        xwayland.enable = true;
      };
      uwsm.enable = true;
      nautilus.enable = false;
      omarchy-quickshell.enable = true;
    };

    services = {
      displayManager = {
        defaultSession = "hyprland-uwsm";
        gdm = {
          enable = true;
        };
        autoLogin = {
          enable = true;
          user = config.defaultUser;
        };
      };
      xserver.enable = true;
      upower = {
        enable = true;
        usePercentageForPolicy = true;
      };
    };

    users.users.${config.defaultUser}.packages = with pkgs; [
      acpi
      alsa-utils
      bluez
      brightnessctl
      carrier
      crypt
      colorz
      dmenu
      easyeffects
      flea
      grim
      hyprpicker
      hyprsunset
      imv
      inotify-tools
      inputs.hokum.packages.${system}.default # replaces mako
      keepass
      libnotify
      mp4v2
      newsboat
      nfs-utils
      pamixer
      pavucontrol
      playerctl
      procps
      wireplumber
      wlr-randr
      wlsunset
      wofi-emoji
    ];
  };
}
