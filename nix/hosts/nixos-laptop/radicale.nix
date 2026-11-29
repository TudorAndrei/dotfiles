{ unstable, ... }:
let
  host = "radicale-qtcf5tycnltehcucwprnce4c.tudorandrei.xyz";
in
{
  services.radicale = {
    enable = true;
    package = unstable.radicale;
    settings = {
      server = {
        hosts = [ "127.0.0.1:5232" ];
        max_connections = 32;
      };
      auth = {
        type = "htpasswd";
        htpasswd_filename = "/var/lib/radicale/users";
        htpasswd_encryption = "autodetect";
        realm = "Radicale - Password Required";
      };
      storage.filesystem_folder = "/var/lib/radicale/collections";
    };
  };

  systemd.services.radicale.unitConfig.ConditionPathExists = "/var/lib/radicale/users";

  services.cloudflared.tunnels."9721dbe1-13f0-4ed5-8015-8f53506d2b43".ingress.${host} = "http://127.0.0.1:5232";
}
