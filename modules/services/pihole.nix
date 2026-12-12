{ lib, config, ... }:
let
  cfg = config.services.pihole;
in
{

  options.services.pihole = {
    enable = lib.mkEnableOption "Enable pihole-ftl and pihole-web";
  };

  config = lib.mkIf cfg.enable {
    users.users.pihole = {
      group = "pihole";
      # TODO: is gamemode needed?
      extraGroups = [
        "wheel"
      ];
    };
    users.groups.pihole = { };

    systemd.tmpfiles.rules = [
      "d /run/pihole 0755 pihole pihole - -"
      "f /run/pihole-FTL.pid 0644 pihole pihole - -"
      "f /run/pihole-FTL.port 0644 pihole pihole - -"
    ];

    services.pihole-ftl = {
      enable = true;
      openFirewallDNS = true;
      openFirewallWebserver = true;
      openFirewallDHCP = true;
      lists = [
        {
          url = "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts";
          type = "block";
          enabled = true;
          description = "Steven Black - Unified hosts";
        }
        {
          url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/fake.txt";
          type = "block";
          enabled = true;
          description = "HaGeZi - Fake";
        }
        {
          url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/popupads.txt";
          type = "block";
          enabled = true;
          description = "HaGeZi - Popup";
        }
        {
          url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/tif.medium.txt";
          type = "block";
          enabled = true;
          description = "HaGeZi - TIF Medium";
        }
        {
          url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/pro.plus.txt";
          type = "block";
          enabled = true;
          description = "HaGeZi - Pro Plus";
        }
      ];
      settings = {
        dns = {
          interface = "end0";
          ignoreLocalhost = true;
          domainNeeded = true;
          expandHosts = true;
          upstreams = [
            "1.1.1.1"
            "1.0.0.1"
            "2606:4700:4700::1111"
            "2606:4700:4700::1001"
          ];
          hosts = [
            "192.168.203.1 router.asus.com"
            "192.168.203.158 pi3"
            "192.168.203.58 MainServer"
            "192.168.203.107 Proxmox"
            "192.168.203.55 pi4"
            "192.168.203.222 odp-1"
            "192.168.203.32 odp-2"
            "192.168.203.229 odp-3"
            "192.168.203.14 odp-4"
            "192.168.203.251 odp-5"
            "192.168.203.222 cache.odp-1"
            "192.168.203.32 cache.odp-2"
            "192.168.203.229 cache.odp-3"
            "192.168.203.14 cache.odp-4"
            "192.168.203.222 grafana.odp-1"
            "192.168.203.222 prometheus.odp-1"
            "192.168.203.222 logs.odp-1"
            "192.168.203.222 ntopng.odp-1"
            "192.168.203.222 archivebox.odp-1"
            "192.168.203.222 bookorbit.odp-1"
            "192.168.203.222 calibre.odp-1"
            "192.168.203.222 actual.odp-1"
            "192.168.203.222 freshrss.odp-1"
            "192.168.203.222 glance.odp-1"
            "192.168.203.222 audiobooks.odp-1"
            "192.168.203.222 immich.odp-1"
            "192.168.203.222 kiosk.odp-1"
            "192.168.203.222 paperless.odp-1"
            "192.168.203.222 changedetection.odp-1"
            "192.168.203.222 opencode.odp-1"
            "192.168.203.222 goosepaper.odp-1"
            "192.168.203.108 scorpion"
            "107.152.96.161 resources.zune.net"
          ];
          reply.host = {
            force4 = true;
            IPv4 = "192.168.203.160";
          };
          rateLimit.count = 5000;
          specialDomains.iCloudPrivateRelay = false;
        };
        dhcp = {
          interface = "end0";
          active = true;
          start = "192.168.203.2";
          end = "192.168.203.254";
          router = "192.168.203.1";
          leaseTime = "24h";
          ipv6 = true;
          rapidCommit = true;
          multiDNS = true;
          hosts = [
            "00:1C:C0:8F:63:30,192.168.203.107,MainServer"
            "D0:37:45:A7:93:7B,192.168.203.108,Brick"
          ];
        };
        webserver = {
          api = {
            pwhash = "$BALLOON-SHA256$v=1$s=1024,t=32$IpDO9LGhk3a1pZfgAU+U2Q==$h/b1Y8lEXTyRe3DSSg5SDtLfhj7fAPo2ZDbp0Tjs5Hg=";
            max_sessions = 32;
          };
          domain = "pi.hole";
          tls = {
            cert = lib.mkForce "/var/lib/pihole/pihole.pem";
          };
        };
        resolver = {
          refreshNames = "ALL";
        };
        database = {
          DBimport = true;
          DBinterval = 60;
          forceDisk = true;
          maxDBdays = 365;
        };
        misc.readOnly = true;
      };
      useDnsmasqConfig = true;
    };

    services.pihole-web.enable = true;
    services.pihole-web.hostName = "pi.hole";
    services.pihole-web.ports = [
      "80r"
      "443s"
    ];

    networking.firewall = {
      allowedTCPPorts = [
        80
        443
      ];
    };
  };
}
