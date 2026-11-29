{ unstable, ... }:
{
  services.readeck = {
    enable = true;
    package = unstable.readeck;
    environmentFile = "/etc/readeck/secret.env";
    settings = {
      main = {
        log_level = "info";
        data_directory = "data";
      };
      server = {
        host = "127.0.0.1";
        port = 8100;
      };
      database.source = "sqlite3:data/db.sqlite3";
    };
  };

  systemd.services.readeck = {
    environment = {
      READECK_ALLOWED_HOSTS = "readeck.tudorandrei.xyz";
      READECK_USE_X_FORWARDED = "true";
    };
    unitConfig.ConditionPathExists = [ "/etc/readeck/secret.env" ];
  };

  services.cloudflared.tunnels."9721dbe1-13f0-4ed5-8015-8f53506d2b43".ingress."readeck.tudorandrei.xyz" =
    "http://127.0.0.1:8100";
}
