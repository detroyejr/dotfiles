{
  inputs,
  pkgs,
  config,
  lib,
  ...
}:

let
  version = "2.22.1";
  dockWifiPolicy = pkgs.writeShellScript "longsword-dock-wifi-policy" ''
    # Match the dock's USB Ethernet MAC; its interface name varies on re-enumeration.
    dock_mac="ac:91:a1:a0:2e:c1"
    dock_connected=0

    for iface in /sys/class/net/*; do
      [ -r "$iface/address" ] || continue
      iface_mac="$(${pkgs.coreutils}/bin/cat "$iface/address")"
      [ "$iface_mac" = "$dock_mac" ] || continue

      carrier="$(${pkgs.coreutils}/bin/cat "$iface/carrier" 2>/dev/null || echo 0)"
      [ "$carrier" = "1" ] && dock_connected=1
      break
    done

    wifi_state="$(${pkgs.networkmanager}/bin/nmcli radio wifi)"
    if [ "$dock_connected" -eq 1 ] && [ "$wifi_state" = enabled ]; then
      ${pkgs.networkmanager}/bin/nmcli radio wifi off
    elif [ "$dock_connected" -eq 0 ] && [ "$wifi_state" = disabled ]; then
      ${pkgs.networkmanager}/bin/nmcli radio wifi on
    fi
  '';
  r8152 = config.boot.kernelPackages.callPackage (
    {
      fetchFromGitHub,
      kernel,
      kernelModuleMakeFlags,
      stdenv,
    }:
    stdenv.mkDerivation {
      pname = "realtek-r8152";
      inherit version;

      src = fetchFromGitHub {
        owner = "wget";
        repo = "realtek-r8152-linux";
        rev = "v${version}";
        hash = "sha256-96njv6qUzUxoJVFyIykoNJFRdrQRoF8FvWUffKvJ3Ro=";
      };

      nativeBuildInputs = kernel.moduleBuildDependencies;
      __structuredAttrs = true;
      hardeningDisable = [
        "pic"
        "format"
      ];

      postPatch = ''
        substituteInPlace Makefile \
          --replace-fail '#	ccflags-y += -DRTL8152_S5_WOL' \
          '	ccflags-y += -DRTL8152_S5_WOL'
      '';

      makeFlags = kernelModuleMakeFlags ++ [
        "KERNELRELEASE=${kernel.modDirVersion}"
      ];

      installFlags = [
        "DEPMOD=true"
        "INSTALL_MOD_PATH=${placeholder "out"}"
        "INSTALL_MOD_DIR=extra"
      ];

      buildPhase = ''
        runHook preBuild
        make -C ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build M=$(pwd) "''${makeFlags[@]}"
        runHook postBuild
      '';

      installPhase = ''
        runHook preInstall
        make -C ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build \
          M=$(pwd) modules_install "''${makeFlags[@]}" "''${installFlags[@]}"
        runHook postInstall
      '';

      meta = {
        description = "Realtek RTL8152/RTL8153 USB Ethernet driver";
        homepage = "https://github.com/wget/realtek-r8152-linux";
        license = lib.licenses.gpl2Only;
        platforms = lib.platforms.linux;
      };
    }
  ) { };
in
{

  imports = [ inputs.nixos-hardware.nixosModules.dell-xps-15-9520-nvidia ];

  hardware.nvidia.package = pkgs.nvidiaOpenDmaMappingFix config.boot.kernelPackages.nvidiaPackages.stable;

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
    kernelModules = [
      "kvm-intel"
      "r8152"
    ];
    extraModulePackages = [ (lib.hiPrio r8152) ];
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
    networkmanager.dispatcherScripts = [
      {
        source = dockWifiPolicy;
        type = "basic";
      }
    ];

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
  services.logind.settings.Login.HandleLidSwitchExternalPower = "ignore";
  networking.interfaces."enp0s13f0u1u4u4".wakeOnLan.enable = true;

  systemd.network.enable = true;
  systemd.network.wait-online.enable = false;
  systemd.services.longsword-dock-wifi-policy = {
    description = "Set Wi-Fi state based on the Dell dock Ethernet link";
    wantedBy = [ "multi-user.target" ];
    wants = [ "NetworkManager.service" ];
    after = [ "NetworkManager.service" ];
    serviceConfig.Type = "oneshot";
    script = "${dockWifiPolicy}";
  };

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
