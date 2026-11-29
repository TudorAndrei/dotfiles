_:
let
  host = "radicale-qtcf5tycnltehcucwprnce4c.tudorandrei.xyz";
in
{
  virtualisation.oci-containers.containers.radicale = {
    image = "ghcr.io/kozea/radicale:stable";
    pull = "newer";
    user = "1000:1000";
    entrypoint = "/app/bin/python";
    cmd = [
      "/app/bin/radicale"
      "--hosts"
      "0.0.0.0:5232,[::]:5232"
      "--auth-type"
      "htpasswd"
      "--auth-htpasswd-filename"
      "/var/lib/radicale/users"
      "--auth-htpasswd-encryption"
      "autodetect"
      "--auth-realm"
      "Radicale - Password Required"
      "--storage-filesystem-folder"
      "/var/lib/radicale/collections"
      "--server-max-connections"
      "32"
    ];
    volumes = [ "/var/lib/radicale-data:/var/lib/radicale" ];
    ports = [ "127.0.0.1:5232:5232" ];
    extraOptions = [
      "--read-only"
      "--tmpfs=/tmp:rw,noexec,nosuid,size=16m"
      "--cap-drop=ALL"
      "--security-opt=no-new-privileges"
      "--init"
    ];
  };

  systemd.services.podman-radicale.unitConfig.ConditionPathExists = "/var/lib/radicale-data/users";

  services.cloudflared.tunnels."9721dbe1-13f0-4ed5-8015-8f53506d2b43".ingress.${host} = "http://127.0.0.1:5232";
}
