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
      # Jovian runs the loader with an empty PATH, but QAM plugins such as
      # TunnelDeck shell out to nmcli.
      extraPackages = [ pkgs.networkmanager ];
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

  # TunnelDeck (Decky QAM plugin) toggles the NetworkManager WireGuard profile
  # as the unprivileged `decky` user. NixOS grants the `networkmanager` group
  # control over NetworkManager's polkit actions.
  users.users.decky.extraGroups = [ "networkmanager" ];

  # Steam Mode configures Wi-Fi through NetworkManager's polkit actions.
  # Jovian's rule requires the `users` group and NixOS's rule uses
  # `networkmanager`; include both so the default user can connect from Gaming Mode.
  users.users.${config.defaultUser}.extraGroups = [
    "networkmanager"
    "users"
  ];

  # TunnelDeck hardcodes $HOME/homebrew for its settings, but Jovian gives the
  # decky user HOME=/var/lib/decky-loader, so create the path it expects.
  systemd.tmpfiles.rules = [
    "d /home/decky 0755 decky decky -"
    "d /home/decky/homebrew/settings 0755 decky decky -"
  ];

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
