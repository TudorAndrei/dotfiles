_:
{
  virtualisation.oci-containers.containers.readeck = {
    image = "codeberg.org/readeck/readeck:latest";
    pull = "newer";
    environment = {
      READECK_LOG_LEVEL = "info";
      READECK_SERVER_HOST = "0.0.0.0";
      READECK_SERVER_PORT = "8000";
      READECK_SERVER_PREFIX = "/";
      READECK_ALLOWED_HOSTS = "readeck.tudorandrei.xyz";
      READECK_USE_X_FORWARDED = "true";
    };
    volumes = [ "/var/lib/readeck:/readeck" ];
    ports = [ "127.0.0.1:8100:8000" ];
  };

  systemd.services.podman-readeck.unitConfig.ConditionPathExists = "/var/lib/readeck/config.toml";

  services.cloudflared.tunnels."9721dbe1-13f0-4ed5-8015-8f53506d2b43".ingress."readeck.tudorandrei.xyz" =
    "http://127.0.0.1:8100";
}
