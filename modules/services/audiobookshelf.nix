{ config, lib, ... }:
let
  cfg = config.services.audiobookshelf;
in
{
  config = lib.mkIf cfg.enable {
    fileSystems."/run/media/Media" = {
      device = "192.168.203.107:/mnt/nas0/Media";
      fsType = "nfs";
      options = [
        "rw"
        "relatime"
        "vers=4.2"
        "rsize=524288"
        "wsize=524288"
      ];
    };

    services.audiobookshelf = {
      host = "0.0.0.0";
      openFirewall = true;
    };
  };
}
