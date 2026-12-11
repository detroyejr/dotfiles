{
  inputs,
  pkgs,
  lib,
  config,
  ...
}:
{

  imports = [
    inputs.nixos-hardware.nixosModules.dell-optiplex-3050
  ];

  hardware.keyboard.qmk.enable = true;
  users.users.${config.defaultUser} = {
    packages = with pkgs; [
      anki
      calibre
      discord
      element-desktop
      hyperion-ng
      libreoffice
      localsend-cli
      nfs-utils
      obsidian
      plex-desktop
      plex-htpc
      plexamp
      rustdesk
      slack
      vlc
      yt-dlp
    ];
  };

  hardware.uinput.enable = true;

  programs = {
    bash.enable = true;
    cataclysmdda.enable = true;
    direnv.enable = true;
    firefox.enable = true;
    foot.enable = true;
    git.enable = true;
    hex.enable = true;
    hyprland.enable = true;
    neovim.enable = true;
    opencode.enable = true;
    localsend = {
      enable = true;
      openFirewall = true;
      package = pkgs.localsendDesktop;
    };
    python.enable = false;
    r.enable = false;
    mosh.enable = true;
    steam.enable = true;
    thunar.enable = true;
    tmux.enable = true;
    wezterm.enable = false;
    yazi.enable = true;
    zsh.enable = true;
  };

  services = {
    actual.enable = true;
    alloy.enable = true;
    binaryCache.enable = true;
    immichFavoritesSync = {
      enable = true;
      immichApiUrl = "http://odp-5:2283/api";
    };
    bookorbitAnnotations = {
      enable = true;
      vaultDirectory = "/home/${config.defaultUser}/Documents/Personal";
    };
    changedetection-io = {
      enable = true;
      listenAddress = "0.0.0.0";
      port = 5001;
      playwrightSupport = true;
    };
    docker.enable = true;
    odpCA.enable = true;
    odpProxy.enable = true;
    freshrss.enable = true;
    goosepaper.enable = true;
    gliff.enable = true;
    openrgb = {
      enable = true;
      qmkDevices = [
        {
          name = "Massdrop CTRL";
          usbVid = "04D8";
          usbPid = "EED2";
        }
      ];
    };
    paperless.enable = true;
    rclone = {
      onedrive.enable = true;
    };
    rustdesk-server.enable = true;
    syncthing.enable = true;
    virtualization.enable = false;
    openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        X11Forwarding = true;
      };
      authorizedKeysFiles = [
        "/home/detroyejr/.ssh/main_server_ed25519.pub"
        "/home/detroyejr/.ssh/mini_rsa.pub"
      ];
    };
    opencode = {
      enable = true;
      passwordFile = config.sops.secrets."opencode/password".path;
    };
  };

  sops.secrets = {
    "opencode/password" = {
      owner = "detroyejr";
      group = "detroyejr";
    };
  };

  networking = {
    hostName = "odp-1";
    wireless.enable = lib.mkForce false;

    interfaces.enp1s0 = {
      wakeOnLan.enable = true;
      ipv4.addresses = [
        {
          address = "192.168.203.222";
          prefixLength = 24;
        }
      ];
      useDHCP = false;
    };
    defaultGateway = "192.168.203.1";
    nameservers = [ "192.168.203.160" ];

    firewall = {
      allowedTCPPorts = [
        22
        80
        5001
        7878
        8000
        8080
        11434
      ];
      allowedUDPPorts = [ 53 ];
    };
  };

  systemd = {
    mounts = [
      {
        what = "192.168.203.107:/mnt/nas0/Media";
        where = "/run/mount/Media";
        type = "nfs";
        options = "rw,relatime,user";
        mountConfig.LazyUnmount = true;
      }
    ];
    automounts = [
      {
        where = "/run/mount/Media";
        wantedBy = [ "multi-user.target" ];
      }
    ];
    targets = {
      sleep.enable = false;
      suspend.enable = false;
      hibernate.enable = false;
      hybrid-sleep.enable = false;
    };

    services = {
      build-hook = {
        path = with pkgs; [
          bash
          gh
          git
          just
          nixos-rebuild
          nmap
          openssh
        ];
        script = ''
          # OpenCode updates use opencode.yml and stay out of this build-hook run.
          GH_CONFIG_DIR=/etc/xdg/gh gh workflow run --repo detroyejr/dotfiles flake.yml

          export ISDENIED=$(
            ncat -l 0.0.0.0 \
              --allow 192.30.252.0/22,185.199.108.0/22,140.82.112.0/20,143.55.64.0/20 \
              -p 7878 \
              -c "echo -e \"HTTP/1.1 204 No Content\\r\\nConnection: close\\r\\n\\r\"" \
              -v 2>&1 | grep 'denied: not allowed'
          )

          if [ -z "$DENIED" ]; then
            cd /home/detroyejr/.config/dotfiles && \
              eval $(ssh-agent) && \
              ssh-add /home/detroyejr/.ssh/github_rsa && \
              just ci
          fi

          echo "Done!"
        '';
        serviceConfig = {
          User = "root";
          Type = "oneshot";
        };
      };

      archivebox-obsidian-sync = {
        path = with pkgs; [
          bash
          docker
          jq
          curl
          openssh
        ];
        script = ''
          #!/usr/bin/env bash
          eval $(ssh-agent) && ssh-add -q /home/detroyejr/.ssh/mini_rsa

          export DOCKER_HOST=ssh://detroyejr@odp-4
          export VAULT=/home/detroyejr/Personal

          PATHS=$(docker exec -it archivebox archivebox search --search meta "ReadLater" --json | \
            grep -Ev "Listed .* snapshots" | \
            jq '.[].archive_path' -r | \
            sed 's,archive/users/admin,https://archivebox.odp-1,')


          for p in $PATHS; do
            TITLE=$(curl -fsSL "$p/title/title.txt" | sed 's,/,,' || echo "$p" | cut -d'/' -f7).md
            curl -sSL "$p/trafilatura/content.md" > "$TITLE"
            if [[ -z $(find /home/detroyejr/Personal/ -name "$TITLE") ]]; then
              echo "Saving $TITLE to Vault"
              cp "$TITLE" "$VAULT/Sources/$TITLE"
            fi

            # Cleanup
            rm "$TITLE"
          done
        '';
        serviceConfig = {
          User = "root";
          Type = "oneshot";
        };
      };
    };

    timers = {
      build-hook = {
        timerConfig = {
          OnCalendar = "Mon,Wed,Fri *-*-* 22:00:00";
          Persistent = false;
        };
        wantedBy = [ "timers.target" ];
      };
      archivebox-obsidian-sync = {
        timerConfig = {
          OnCalendar = "daily";
          Persistent = false;
        };
        wantedBy = [ "timers.target" ];
      };
    };

  };

  boot.loader = {
    systemd-boot.enable = true;
    efi.canTouchEfiVariables = true;
  };

  system.stateVersion = "23.11";
}
