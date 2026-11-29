{ config, lib, ... }:
let
  cfg = config.services.bookorbit;
in
{
  config = lib.mkIf cfg.enable {
    sops.secrets = {
      "bookorbit/jwtSecret" = { };
      "bookorbit/podcastEncryptionKey" = { };
      "bookorbit/setupBootstrapToken" = { };
      "bookorbit/aiEncryptionKey" = { };
    };

    sops.templates."bookorbit.env".content = ''
      AI_ENCRYPTION_KEY=${config.sops.placeholder."bookorbit/aiEncryptionKey"}
      JWT_SECRET=${config.sops.placeholder."bookorbit/jwtSecret"}
      PODCAST_ENCRYPTION_KEY=${config.sops.placeholder."bookorbit/podcastEncryptionKey"}
      SETUP_BOOTSTRAP_TOKEN=${config.sops.placeholder."bookorbit/setupBootstrapToken"}
    '';

    services.bookorbit = {
      environmentFile = config.sops.templates."bookorbit.env".path;
      openFirewall = true;
      environment = {
        APP_URL = "https://bookorbit.odp-1";
        CLIENT_URL = "https://bookorbit.odp-1";
        LIBRARY_BROWSE_ROOT = "/var/lib/bookorbit";
        NODE_MAX_OLD_SPACE_SIZE = "2048";
        PORT = 3002;
        TZ = config.time.timeZone;
      };
    };

    systemd.tmpfiles.rules = [
      "d /var/lib/bookorbit/books 0755 ${cfg.user} ${cfg.group} -"
      # Daily Papers library folder: goosepaper rsyncs daily EPUBs here over
      # ssh. Group-writable so detroyejr (in the bookorbit group) can write.
      "d /var/lib/bookorbit/daily-papers 0775 ${cfg.user} ${cfg.group} -"
    ];
  };
}
