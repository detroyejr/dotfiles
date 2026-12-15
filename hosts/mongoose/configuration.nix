{
  inputs,
  pkgs,
  config,
  lib,
  ...
}:
let
  chromiumWidevine = pkgs.chromium.override { enableWideVine = true; };
  media = import (inputs.self + "/modules/lib/falcon-media.nix") {
    inherit pkgs config lib;
    chromium = chromiumWidevine;
    apps = [
      "luna"
      "xbox-cloud-gaming"
    ];
    profileNamespace = "mongoose-media";
  };
in
{

  imports = [ inputs.jovian.nixosModules.default ];
  networking.hostName = "mongoose";
  networking.networkmanager.plugins = [
    pkgs.networkmanager-ssh
  ];
  programs = {
    cataclysmdda.enable = true;
    firefox.enable = true;
    git.enable = true;
    kde.enable = true;
    neovim.enable = true;
    obs-studio = {
      enable = true;
      plugins = with pkgs.obs-studio-plugins; [
        obs-hyperion
        obs-pipewire-audio-capture
        wlrobs
      ];
    };
    opencode.enable = true;
    steam = {
      enable = true;
      extest.enable = true;
    };
    tmux.enable = true;
    wezterm.enable = true;
    yazi.enable = true;
    zsh.enable = true;
  };

  services = {
    flatpak.enable = true;
    openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        X11Forwarding = true;
      };
      authorizedKeysFiles = [ "/home/detroyejr/.ssh/main_server_ed25519.pub" ];
    };
    syncthing.enable = false;
  };

  fileSystems."/home/detroyejr/SD" = {
    device = "/dev/mmcblk0p1";
    fsType = "ext4";
    options = [
      "nofail"
      "x-systemd.automount"
    ];
  };

  jovian = {
    steam = {
      enable = true;
      autoStart = true;
      user = config.defaultUser;
      desktopSession = "plasma";
    };
    decky-loader = {
      enable = true;
    };
    devices = {
      steamdeck = {
        enable = true;
        autoUpdate = true;
      };
    };
    steamos = {
      useSteamOSConfig = true;
      enableAutoMountUdevRules = true;
    };
    hardware.has.amd.gpu = true;
  };

  environment = {
    etc."jovian/gamescope-session/pre-start".text = ''
      "${media.addMediaShortcuts}" "${media.mediaShortcutsJson}" || true
    '';

    systemPackages = with pkgs; [
      chromiumWidevine
      gnutls
      heroic
      keepassxc
      plasmadeck-vapor-theme
      plex-htpc
      protonup-ng
      (pkgs.makeDesktopItem {
        name = "Return to Gaming Mode";
        desktopName = "Return to Gaming Mode";
        exec = "qdbus org.kde.Shutdown /Shutdown org.kde.Shutdown.logout";
        icon = "steamdeck-gaming-return";
        terminal = false;
        type = "Application";
      })
      (pkgs.makeAutostartItem rec {
        name = "steam";
        package = pkgs.makeDesktopItem {
          inherit name;
          desktopName = "Steam";
          exec = "steam -silent %U";
          icon = "steam";
          extraConfig = {
            OnlyShowIn = "KDE";
          };
        };
      })
    ];

    sessionVariables = {
      STEAM_EXTRA_COMPAT_TOOLS_PATHS = "/home/detroyejr/.steam/root/compatibilitytools.d";
    };
  };

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  system.stateVersion = "24.11";
}
