{ config, lib, ... }:
let
  cfg = config.services.odpProxy;

  proxy = upstream: ssl: {
    forceSSL = true;
    sslCertificate = "/var/lib/odp-ca/edge.crt";
    sslCertificateKey = "/var/lib/odp-ca/edge.key";
    locations."/" = {
      proxyPass = "$odp_upstream";
      proxyWebsockets = true;
      extraConfig = ''
        set $odp_upstream "${upstream}";
        client_max_body_size 200m;
        ${lib.optionalString ssl "proxy_ssl_verify off;"}
      '';
    };
  };
in
{
  options.services.odpProxy.enable = lib.mkEnableOption "ODP reverse proxy";

  config = lib.mkIf cfg.enable {
    services.nginx = {
      enable = true;
      recommendedProxySettings = true;
      resolver = { addresses = [ "192.168.203.160" ]; };
      virtualHosts = {
        "actual.odp-1" = proxy "https://127.0.0.1:3000" true;
        "archivebox.odp-1" = proxy "https://192.168.203.14" true;
        "audiobooks.odp-1" = proxy "http://192.168.203.108:8000" true;
        "bookorbit.odp-1" = proxy "http://odp-5:3002" true;
        "calibre.odp-1" = proxy "http://127.0.0.1:8083" true;
        "changedetection.odp-1" = proxy "http://127.0.0.1:5001" false;
        "freshrss.odp-1" = proxy "https://127.0.0.1:8443" true;
        "glance.odp-1" = proxy "http://odp-3:5678" false;
        "grafana.odp-1" = proxy "http://odp-2:3001" false;
        "immich.odp-1" = proxy "http://odp-5:2283" false;
        "kiosk.odp-1" = proxy "http://odp-5:3000" false;
        "logs.odp-1" = proxy "http://odp-2:3100" false;
        "ntopng.odp-1" = proxy "http://odp-2:3000" false;
        "opencode.odp-1" = proxy "http://odp-1:46279" false;
        "paperless.odp-1" = proxy "http://127.0.0.1:28981" false;
        "prometheus.odp-1" = proxy "http://odp-2:9090" false;
      };
    };

    networking.firewall.allowedTCPPorts = [
      80
      443
    ];
  };
}
