{
  inputs,
  pkgs,
  config,
  lib,
  ...
}:
let
  caBase64 =
    lib.replaceStrings
      [ "-----BEGIN CERTIFICATE-----" "-----END CERTIFICATE-----" "\n" "\r" " " "\t" ]
      [ "" "" "" "" "" "" ]
      (builtins.readFile (inputs.self + "/dotfiles/ca/ca.crt"));

  media = import (inputs.self + "/modules/lib/falcon-media.nix") {
    inherit pkgs config lib;
    chromium = pkgs.chromium.override { enableWideVine = true; };
  };

  # Steam's bundled NSS 3.59 cannot read trust records written by NSS 3.125;
  # use NSS 3.101's certutil to write Steam-compatible NSS DBs.
  certutil =
    (pkgs.nss.overrideAttrs (old: {
      version = "3.101.2";
      src = pkgs.fetchFromGitHub {
        owner = "mozilla";
        repo = "nss";
        rev = "NSS_3_101_2_RTM";
        hash = "sha256-i5K47pzQYOiD4vFHBN6VeqXEdPBOM7U1oSK0qSi2M2Y=";
      };
    })).tools;
in
{
  imports = [ inputs.jovian.nixosModules.default ];

  networking.hostName = "falcon";

  boot = {
    initrd = {
      availableKernelModules = [
        "ahci"
        "nvme"
        "sd_mod"
        "usbhid"
        "usb_storage"
        "xhci_pci"
      ];
      kernelModules = [ ];
    };
    kernelModules = [ "kvm-intel" ];
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };
  };

  networking.useDHCP = lib.mkDefault true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware = {
    enableRedistributableFirmware = lib.mkDefault true;
    cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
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
              type = "filesystem";
              format = "ext4";
              mountpoint = "/";
            };
          };
          swap = {
            name = "swap";
            label = "swap";
            size = "100%";
            content = {
              type = "swap";
            };
          };
        };
      };
    };
  };

  environment = {
    etc."jovian/gamescope-session/pre-start".text = ''
      "${media.addMediaShortcuts}" "${media.mediaShortcutsJson}" || true
      for nssdb in "$HOME/.pki/nssdb" "$HOME/.local/share/pki/nssdb"; do
        ${pkgs.coreutils}/bin/mkdir -p "$nssdb"
        if [ ! -f "$nssdb/cert9.db" ]; then
          ${certutil}/bin/certutil -d "sql:$nssdb" -N --empty-password || true
        fi
        ${certutil}/bin/certutil -d "sql:$nssdb" -D -n "ODP CA" 2>/dev/null || true
        ${certutil}/bin/certutil -d "sql:$nssdb" -A -t "C,," -n "ODP CA" \
          -i "${inputs.self}/dotfiles/ca/ca.crt" || true
      done
      for steam_root in "$HOME/.steam/root" "$HOME/.steam/steam" "$HOME/.local/share/Steam"; do
        if [ -d "$steam_root" ]; then
          ${pkgs.coreutils}/bin/install -D -m 0644 "${media.immichKioskScreensaver}" \
            "$steam_root/config/uioverrides/screensavers/immich-kiosk/index.html" || true
        fi
      done
    '';
    systemPackages = [
      (pkgs.chromium.override { enableWideVine = true; })
      media.plexDesktop
      pkgs.plex-htpc
      pkgs.rustdesk
    ];
  };

  # Steam Mode configures Wi-Fi through NetworkManager's polkit actions.
  # Jovian's rule requires the `users` group and NixOS's rule uses
  # `networkmanager`; include both so the default user can connect from Gaming Mode.
  users.users.${config.defaultUser} = {
    extraGroups = [
      "networkmanager"
      "users"
    ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILf3yZiaC5RpPkJb9Ut/nCsezlINae4SolZGNJ9ZQ4FK detroyejr@XPS-Nixos"
    ];
  };

  services.openssh = {
    enable = true;
    openFirewall = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };

  programs = {
    bash.enable = true;
    chromium = {
      enable = true;
      extraOpts.CACertificates = [ caBase64 ];
    };
    firefox.enable = true;
    foot.enable = true;
    git.enable = true;
    kde.enable = true;
    neovim.enable = true;
    opencode.enable = true;
    localsend = {
      enable = true;
      openFirewall = true;
      package = pkgs.localsendDesktop;
    };
    steam = {
      enable = true;
      extest.enable = true;
    };
    zsh.enable = true;
  };

  jovian = {
    steam = {
      enable = true;
      autoStart = true;
      user = config.defaultUser;
      desktopSession = "plasma";
    };
    decky-loader.enable = true;
    steamos = {
      useSteamOSConfig = true;
      enableAutoMountUdevRules = true;
    };
  };

  # OptiPlex 3080 uses Intel integrated graphics; shared graphics settings
  # provide Intel's media driver.
  system.stateVersion = "26.05";
}
