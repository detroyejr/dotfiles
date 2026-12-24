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

  # The dock NIC's predictable name shifts with the USB-C port it is
  # plugged into (enp0s13f0u1u4u4 vs enp0s13f0u2u4u4), so arm wake-on-lan
  # by the dock's pass-through MAC instead of by interface name.
  systemd.network.links."50-dock-nic-wol" = {
    matchConfig.MACAddress = "ac:91:a1:a0:2e:c1";
    linkConfig.WakeOnLan = "magic";
  };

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
    steam = {
      enable = true;
      remotePlay.openFirewall = true;
    };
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
    rustdesk-server.enable = true;
    # The omarchy-quickshell module defaults this on; TLP takes the job here.
    power-profiles-daemon.enable = false;
    tlp = {
      enable = true;
      # The WD22TB4 dock resets itself (dropping the whole USB tree and the
      # ethernet NIC) when its hub controllers runtime-suspend after 0ms of
      # idle, so keep every device behind the dock out of USB autosuspend.
      # Verify with tlp-stat -u: all dock hubs must read control = on.
      settings.USB_DENYLIST = [
        "8087:0b40" # Intel USB3.0 Hub (dock upstream, SuperSpeed)
        "1d5c:5801" # Fresco Logic USB2.0 Hub (dock upstream, HighSpeed)
        "0bda:0487" # RTS5487 USB 3.1 Gen 2 hub (SuperSpeed)
        "0bda:5487" # RTS5487 USB 3.1 Gen 2 hub (HighSpeed)
        "0bda:0413" # RTS5413 USB 3.1 Gen 1 hub (SuperSpeed)
        "0bda:5413" # RTS5413 USB 3.1 Gen 1 hub (HighSpeed)
        "0bda:8153" # RTL8153 ethernet; the r8152 driver already pins it on
        "413c:b06e" # WD22TB4 HID
        "413c:b06f" # dock HID
      ];
    };
    udev.packages = [ pkgs.rtl-sdr-librtlsdr ];
    # Keep the same devices awake at udev add time as well, so the dock is
    # covered before TLP applies its settings (and if TLP is ever disabled).
    # The kernel defaults power/wakeup to disabled on every USB device on
    # this platform, which also blocks wake-on-lan from the dock NIC, so
    # each rule arms remote wake as well.
    udev.extraRules = ''
      # Dell WD22TB4: hub controllers must stay awake or the dock resets.
      ACTION=="add", SUBSYSTEM=="usb", TEST=="power/control", TEST=="power/wakeup", ATTR{idVendor}=="8087", ATTR{idProduct}=="0b40", ATTR{power/control}="on", ATTR{power/wakeup}="enabled"
      ACTION=="add", SUBSYSTEM=="usb", TEST=="power/control", TEST=="power/wakeup", ATTR{idVendor}=="1d5c", ATTR{idProduct}=="5801", ATTR{power/control}="on", ATTR{power/wakeup}="enabled"
      ACTION=="add", SUBSYSTEM=="usb", TEST=="power/control", TEST=="power/wakeup", ATTR{idVendor}=="0bda", ATTR{idProduct}=="0487", ATTR{power/control}="on", ATTR{power/wakeup}="enabled"
      ACTION=="add", SUBSYSTEM=="usb", TEST=="power/control", TEST=="power/wakeup", ATTR{idVendor}=="0bda", ATTR{idProduct}=="5487", ATTR{power/control}="on", ATTR{power/wakeup}="enabled"
      ACTION=="add", SUBSYSTEM=="usb", TEST=="power/control", TEST=="power/wakeup", ATTR{idVendor}=="0bda", ATTR{idProduct}=="0413", ATTR{power/control}="on", ATTR{power/wakeup}="enabled"
      ACTION=="add", SUBSYSTEM=="usb", TEST=="power/control", TEST=="power/wakeup", ATTR{idVendor}=="0bda", ATTR{idProduct}=="5413", ATTR{power/control}="on", ATTR{power/wakeup}="enabled"
      ACTION=="add", SUBSYSTEM=="usb", TEST=="power/control", TEST=="power/wakeup", ATTR{idVendor}=="0bda", ATTR{idProduct}=="8153", ATTR{power/control}="on", ATTR{power/wakeup}="enabled"
      # Root hubs gate resume delivery for every device behind them.
      ACTION=="add", SUBSYSTEM=="usb", KERNEL=="usb[0-9]*", ENV{DEVTYPE}=="usb_device", TEST=="power/wakeup", ATTR{power/wakeup}="enabled"
      # Keep the Thunderbolt/USB4 link out of runtime suspend and allow it
      # to forward wake when the dock is on a Thunderbolt port.
      ACTION=="add", SUBSYSTEM=="thunderbolt", TEST=="power/control", TEST=="power/wakeup", ATTR{power/control}="on", ATTR{power/wakeup}="enabled"
    '';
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
