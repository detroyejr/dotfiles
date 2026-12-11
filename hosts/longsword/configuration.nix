{
  inputs,
  pkgs,
  config,
  lib,
  ...
}:
{

  imports = [ inputs.nixos-hardware.nixosModules.dell-xps-15-9520-nvidia ];

  boot = {
    initrd = {
      systemd.tpm2.enable = true;
      availableKernelModules = [
        "xhci_pci"
        "nvme"
        "usb_storage"
        "sd_mod"
      ];
      kernelModules = [ ];
    };
    kernelModules = [ "kvm-intel" ];
    extraModulePackages = [ ];
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };
  };

  boot.initrd.luks.devices.nixos.crypttabExtraOpts = [ "tpm2-device=auto" ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware = {
    cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
    enableRedistributableFirmware = lib.mkDefault true;
  };

  disko.devices = {
    disk.main = {
      type = "disk";
      device = "/dev/nvme0n1";
      content = {
        type = "gpt";
        partitions = {
          boot = {
            name = "boot";
            label = "boot";
            size = "1G";
            type = "EF00";
            content = {
              type = "filesystem";
              format = "vfat";
              mountpoint = "/boot";
              mountOptions = [ "umask=0077" ];
            };
          };
          nixos = {
            name = "nixos";
            label = "nixos";
            end = "-8G";
            content = {
              type = "luks";
              name = "nixos";
              settings.allowDiscards = true;
              content = {
                type = "filesystem";
                format = "ext4";
                mountpoint = "/";
              };
            };
          };
          swap = {
            name = "swap";
            label = "swap";
            size = "100%";
            content = {
              type = "swap";
              randomEncryption = true;
            };
          };
        };
      };
    };
  };

  networking = {
    hostName = "longsword";

    useNetworkd = true;

    # Wireguard needs these extra rules. See the nixos wiki
    # for more details.
    firewall = {
      logReversePathDrops = true;
      extraCommands = ''
        ip46tables -t mangle -I nixos-fw-rpfilter -p udp -m udp --sport 51820 -j RETURN
        ip46tables -t mangle -I nixos-fw-rpfilter -p udp -m udp --dport 51820 -j RETURN
      '';
      extraStopCommands = ''
        ip46tables -t mangle -D nixos-fw-rpfilter -p udp -m udp --sport 51820 -j RETURN || true
        ip46tables -t mangle -D nixos-fw-rpfilter -p udp -m udp --dport 51820 -j RETURN || true
      '';
      allowedTCPPorts = [
        80
        8000
        51820
        52415
        1337
      ];
      allowedUDPPorts = [
        53
        51820
        1337
        8000
        52415
        5678
      ];
    };
  };

  services.resolved.enable = true;

  systemd.network.enable = true;
  systemd.network.wait-online.enable = false;
  networking.interfaces."enp0s13f0u1u4u4".wakeOnLan.enable = true;

  services.networkd-dispatcher = {
    enable = true;
    rules."wired-wifi" = {
      onState = [
        "carrier"
        "degraded"
        "routable"
        "no-carrier"
        "off"
      ];
      script = ''
        if [ "$IFACE" != "enp0s13f0u1u4u4" ]; then
          exit 0
        fi

        if [ "$(cat /sys/class/net/enp0s13f0u1u4u4/carrier 2>/dev/null)" = "1" ]; then
          ${config.networking.networkmanager.package}/bin/nmcli radio wifi off
        else
          ${config.networking.networkmanager.package}/bin/nmcli radio wifi on
        fi
      '';
    };
  };
  systemd.services.networkd-dispatcher.after = [ "NetworkManager.service" ];

  programs = {
    cataclysmdda.enable = true;
    direnv = {
      enable = true;
      silent = true;
      nix-direnv.enable = true;
    };
    firefox.enable = true;
    foot.enable = true;
    git.enable = true;
    hex.enable = true;
    hyprland.enable = true;
    neovim.enable = true;
    obs-studio = {
      enable = true;
      plugins = with pkgs.obs-studio-plugins; [
        wlrobs
        obs-pipewire-audio-capture
        obs-hyperion
      ];
    };
    opencode.enable = true;
    python.enable = false;
    r.enable = false;
    steam.enable = true;
    thunderbird.enable = false;
    tmux.enable = true;
    wezterm.enable = false;
    wireshark.enable = true;
    yazi.enable = true;
    zsh.enable = true;
  };

  services = {
    docker.enable = true;
    hardware.openrgb.enable = true;
    rclone = {
      onedrive.enable = true;
    };
    syncthing.enable = true;
    fprintd.enable = true;
    libinput.touchpad.disableWhileTyping = true;
    # The omarchy-quickshell module defaults this on; TLP takes the job here.
    power-profiles-daemon.enable = false;
    tlp.enable = true;
    udev.packages = [ pkgs.rtl-sdr-librtlsdr ];
    openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        X11Forwarding = true;
      };
      authorizedKeysFiles = [
        "/home/detroyejr/.ssh/main_server_ed25519.pub"
      ];
    };
  };

  users.users.${config.defaultUser}.packages = with pkgs; [
    anki
    calibre
    chromium
    discord
    element-desktop
    hyperion-ng
    libreoffice
    nfs-utils
    obsidian
    plex-desktop
    plex-htpc
    plexamp
    slack
    vlc
    yt-dlp
  ];

  system.stateVersion = "25.05";
}
