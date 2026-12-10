{ inputs, config, ... }:
{
  imports = [ inputs.nixos-hardware.nixosModules.dell-xps-15-9570-nvidia ];

  networking.networkmanager.enable = true;
  networking.hostName = "scorpion";
  networking.interfaces."enp0s20f0u2" = {
    ipv4.addresses = [
      {
        address = "192.168.203.108";
        prefixLength = 24;
      }
    ];
    useDHCP = false;
  };
  networking.defaultGateway = "192.168.203.1";
  networking.nameservers = [ "192.168.203.160" ];

  programs = {
    git.enable = true;
    neovim.enable = true;
    tmux.enable = true;
    yazi.enable = true;
    zsh.enable = true;
  };

  services = {
    audiobookshelf.enable = true;
    docker.enable = true;
    plex.enable = true;
    prometheus.enable = true;

    xserver = {
      xkb = {
        layout = "us";
        variant = "";
      };
    };

    openssh = {
      enable = true;
      settings.PasswordAuthentication = false;
    };
  };

  users.users.${config.defaultUser} = {
    isNormalUser = true;
    description = "Jonathan De Troye";
    extraGroups = [
      "networkmanager"
      "wheel"
    ];
  };

  systemd.sleep.settings.Sleep = {
    AllowSuspend = "no";
    AllowHibernation = "no";
    AllowHybridSleep = "no";
    AllowSuspendThenHibernate = "no";
  };

  boot.loader = {
    systemd-boot.enable = true;
    efi = {
      canTouchEfiVariables = true;
      efiSysMountPoint = "/boot/efi";
    };
  };

  system.stateVersion = "23.11";
}
