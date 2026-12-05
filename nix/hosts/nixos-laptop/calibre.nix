{ unstable, ... }:
let
  root = "/var/lib/cwa";
  tailnetIp = "100.121.29.45";
  ids = {
    PUID = "1000";
    PGID = "100";
    TZ = "UTC";
  };
in
{
  virtualisation.podman = {
    enable = true;
    package = unstable.podman;
  };

  virtualisation.quadlet.containers = {
    calibre-web-automated = {
      containerConfig = {
        image = "docker.io/crocodilestick/calibre-web-automated:latest";
        name = "calibre-web-automated";
        pull = "newer";
        environments = ids;
        environmentFiles = [ "/etc/cwa/hardcover.env" ];
        volumes = [
          "${root}/config:/config"
          "${root}/ingest:/cwa-book-ingest"
          "${root}/library:/calibre-library"
          "/etc/cwa/custom-cont-init.d:/custom-cont-init.d:ro"
        ];
        publishPorts = [ "${tailnetIp}:8089:8083" ];
      };
      unitConfig = {
        Wants = [ "tailscaled.service" ];
        After = [ "tailscaled.service" ];
        ConditionPathExists = [ "/etc/cwa/hardcover.env" ];
      };
    };
    shelfmark = {
      containerConfig = {
        image = "ghcr.io/calibrain/shelfmark:latest";
        name = "shelfmark";
        pull = "newer";
        environments = ids // {
          FLASK_PORT = "8084";
          FLASK_DEBUG = "false";
          BOOK_LANGUAGE = "en";
          SUPPORTED_FORMATS = "epub,mobi,azw3,fb2,djvu,cbz,cbr,pdf";
          INGEST_DIR = "/cwa-book-ingest";
          AUTH_METHOD = "cwa";
          CWA_DB_PATH = "/auth/app.db";
          CALIBRE_WEB_URL = "https://calibre.tudorandrei.xyz";
          USE_CF_BYPASS = "true";
          SESSION_COOKIE_SECURE = "false";
          HARDCOVER_ENABLED = "true";
        };
        environmentFiles = [ "/etc/cwa/hardcover.env" ];
        volumes = [
          "${root}/shelfmark:/config"
          "${root}/config:/auth:ro"
          "${root}/ingest:/cwa-book-ingest"
        ];
        publishPorts = [ "${tailnetIp}:8090:8084" ];
      };
      unitConfig = {
        Wants = [ "tailscaled.service" ];
        Requires = [ "calibre-web-automated.service" ];
        After = [
          "tailscaled.service"
          "calibre-web-automated.service"
        ];
        ConditionPathExists = [ "/etc/cwa/hardcover.env" ];
      };
    };
  };

  services.cloudflared = {
    enable = true;
    package = unstable.cloudflared;
    tunnels."9721dbe1-13f0-4ed5-8015-8f53506d2b43" = {
      credentialsFile = "/etc/cloudflared/nixos-laptop.json";
      ingress."calibre.tudorandrei.xyz" = "http://${tailnetIp}:8089";
      default = "http_status:404";
    };
  };

  environment.etc."cwa/custom-cont-init.d/10-ingest-formats" = {
    mode = "0755";
    text = ''
      #!/bin/bash
      for run in /etc/s6-overlay/s6-rc.d/cwa-ingest-service/run /run/s6-rc*/servicedirs/cwa-ingest-service/run; do
        [ -f "$run" ] || continue
        if ! grep -q "^SUPPORTED_EXT_REGEX=.*djvu" "$run"; then
          sed -i "s/^SUPPORTED_EXT_REGEX='(epub|/SUPPORTED_EXT_REGEX='(djvu|chm|azw4|epub|/" "$run"
        fi
      done
    '';
  };

  systemd.tmpfiles.settings.cwaDirs = {
    "${root}".d = {
      mode = "0755";
      user = "tudor";
      group = "users";
    };
    "${root}/config".d = {
      mode = "0755";
      user = "tudor";
      group = "users";
    };
    "${root}/ingest".d = {
      mode = "0775";
      user = "tudor";
      group = "users";
    };
    "${root}/library".d = {
      mode = "0755";
      user = "tudor";
      group = "users";
    };
    "${root}/shelfmark".d = {
      mode = "0755";
      user = "tudor";
      group = "users";
    };
  };
}
