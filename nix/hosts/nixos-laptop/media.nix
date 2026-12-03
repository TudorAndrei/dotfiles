{ pkgs, lib, ... }:
let
  root = "/srv/media";
  state = "${root}/config";
  downloads = "${root}/downloads";
  qbittorrentHome = "${state}/qbittorrent";
in
{
  networking.hosts."127.0.0.1" = [ "qbittorrent" "prowlarr" ];

  systemd = {
    tmpfiles.rules = [
      "z ${state} 0711 root root -"
      "Z ${state}/prowlarr - media media -"
    ];
    services = {
      qbittorrent = {
        environment = {
          HOME = qbittorrentHome;
          XDG_CONFIG_HOME = qbittorrentHome;
          XDG_DATA_HOME = qbittorrentHome;
          XDG_CACHE_HOME = "${qbittorrentHome}/.cache";
        };
        serviceConfig = {
          ExecStart = lib.mkForce "${lib.getExe pkgs.qbittorrent-nox} --webui-port=8080 --torrenting-port=6881";
          BindPaths = [ "${downloads}:/downloads" ];
        };
        unitConfig.RequiresMountsFor = [ root ];
      };
      prowlarr = {
        unitConfig.RequiresMountsFor = [ root ];
        serviceConfig = {
          DynamicUser = lib.mkForce false;
          User = "media";
          Group = "media";
          StateDirectory = lib.mkForce "";
          ExecStart = lib.mkForce "${lib.getExe pkgs.prowlarr} -nobrowser -data=${state}/prowlarr";
        };
      };
    };
  };

  users.groups.media.gid = 2000;
  users.users.media = {
    uid = 2000;
    group = "media";
    isSystemUser = true;
  };

  services = {
    qbittorrent = {
      enable = true;
      user = "media";
      group = "media";
      webuiPort = 8080;
      torrentingPort = 6881;
    };
    prowlarr.enable = true;
  };
}
