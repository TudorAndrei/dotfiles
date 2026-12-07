{ lib, pkgs, ... }:
let
  rcloneConfig = "/etc/rclone/rclone.conf";
  resticPassword = "/etc/restic/password";
  sqliteDumps = "/var/backup/sqlite";
  sqliteDatabases = {
    readeck = "/var/lib/private/readeck/data/db.sqlite3";
    cwa-app = "/var/lib/cwa/config/app.db";
    cwa-metadata = "/var/lib/cwa/library/metadata.db";
  };
  mounts = [
    "/srv"
    "/var/lib/immich"
    "/var/lib/cwa"
    "/var/lib/private/readeck"
    "/var/lib/radicale"
  ];
  lowPriority = {
    Nice = 19;
    IOSchedulingClass = "idle";
  };
in
{
  environment.systemPackages = [ pkgs.rclone ];

  systemd.tmpfiles.settings.backupDirs.${sqliteDumps}.d = {
    mode = "0700";
    user = "root";
    group = "root";
  };

  services.restic.backups.appdata = {
    repository = "rclone:gdrive:backup/restic";
    passwordFile = resticPassword;
    rcloneConfigFile = rcloneConfig;
    extraOptions = [ "rclone.program=${lib.getExe pkgs.rclone}" ];
    initialize = true;
    inhibitsSleep = true;
    paths = [
      "/srv/cliproxy"
      "/var/lib/immich"
      "/var/lib/cwa"
      "/var/lib/private/readeck"
      "/var/lib/radicale"
      sqliteDumps
    ];
    exclude = [
      "/var/lib/immich/thumbs"
      "/var/lib/immich/encoded-video"
    ];
    backupPrepareCommand = lib.concatLines (
      lib.mapAttrsToList (name: db: ''
        if [ -f ${db} ]; then
          ${lib.getExe pkgs.sqlite} ${db} ".backup '${sqliteDumps}/${name}.db'"
        fi
      '') sqliteDatabases
    );
    pruneOpts = [
      "--keep-daily 7"
      "--keep-weekly 4"
      "--keep-monthly 12"
    ];
    timerConfig = {
      OnCalendar = "04:00";
      Persistent = true;
      RandomizedDelaySec = "15m";
    };
  };

  systemd.services.restic-backups-appdata = {
    unitConfig = {
      ConditionPathExists = [
        rcloneConfig
        resticPassword
      ];
      RequiresMountsFor = mounts;
      AssertPathIsMountPoint = mounts;
    };
    serviceConfig = lowPriority;
  };

  systemd.services.music-backup = {
    description = "Sync /srv/music to the encrypted Google Drive remote";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    unitConfig = {
      ConditionPathExists = [ rcloneConfig ];
      RequiresMountsFor = [ "/srv/music" ];
      AssertPathIsMountPoint = [ "/srv/music" ];
    };
    environment.RCLONE_CONFIG = rcloneConfig;
    serviceConfig = lowPriority // {
      Type = "oneshot";
    };
    script = ''
      exec ${lib.getExe pkgs.rclone} sync /srv/music gcrypt:music \
        --backup-dir "gcrypt:music-deleted/$(date +%F)" \
        --drive-stop-on-upload-limit \
        --transfers 4 \
        --fast-list \
        --log-level INFO
    '';
  };

  systemd.timers.music-backup = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "03:00";
      Persistent = true;
      RandomizedDelaySec = "15m";
    };
  };
}
