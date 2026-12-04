{
  lib,
  pkgs,
  utils,
  ...
}:
let
  volumes = {
    srv-data = {
      size = "5G";
      path = "/srv";
      services = [ "cliproxyapi" ];
      marker = "/srv/cliproxy/config.yaml";
    };
    cwa-data = {
      size = "50G";
      path = "/var/lib/cwa";
      services = [
        "podman-calibre-web-automated"
        "podman-shelfmark"
      ];
      marker = "/var/lib/cwa/config/app.db";
    };
    readeck-data = {
      size = "20G";
      path = "/var/lib/private/readeck";
      services = [ "readeck" ];
      marker = "/var/lib/private/readeck/data/db.sqlite3";
    };
    radicale-data = {
      size = "2G";
      path = "/var/lib/radicale";
      services = [ "radicale" ];
      marker = "/var/lib/radicale/users";
    };
  };
  mountUnit = v: "${utils.escapeSystemdPath v.path}.mount";
in
{
  fileSystems = lib.mapAttrs' (
    name: v:
    lib.nameValuePair v.path {
      device = "/dev/default/${name}";
      fsType = "ext4";
      options = [
        "nofail"
        "x-systemd.device-timeout=10s"
      ];
    }
  ) volumes;

  systemd.services = lib.mkMerge (
    lib.mapAttrsToList (
      name: v:
      {
        "${name}-storage" = {
          description = "Create the ${name} thin volume";
          wantedBy = [ (mountUnit v) ];
          before = [ (mountUnit v) ];
          unitConfig.DefaultDependencies = false;
          path = [
            pkgs.lvm2
            pkgs.e2fsprogs
          ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
          script = ''
            if ! lvs default/${name} >/dev/null 2>&1; then
              lvcreate --virtualsize ${v.size} --thinpool default/IncusThinPool --name ${name}
              mkfs.ext4 -L ${name} /dev/default/${name}
            fi
          '';
        };
      }
      // lib.genAttrs v.services (_: {
        unitConfig = {
          RequiresMountsFor = v.path;
          AssertPathIsMountPoint = v.path;
          ConditionPathExists = [ v.marker ];
        };
      })
    ) volumes
  );
}
