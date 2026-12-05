{ unstable, ... }:
{
  # Digi DDNS tracks the home connection. The router must forward TCP 80/443
  # to this reserved laptop LAN address. Only the keyed LLM API is
  # exposed; administration remains on private Tailscale listeners.
  networking.firewall.allowedTCPPorts = [
    80
    443
  ];
  services.caddy = {
    enable = true;
    package = unstable.caddy;
    virtualHosts."casapuiu.home.ro" = {
      listenAddresses = [ "192.168.0.244" ];
      # The URL carries the access key; do not log request URLs.
      logFormat = null;
      extraConfig = ''
        handle /llm/v1/* {
          uri strip_prefix /llm
          reverse_proxy 127.0.0.1:8318
        }
        handle /llm/backend-api/* {
          uri strip_prefix /llm
          reverse_proxy 127.0.0.1:8318
        }
        handle /llm/* {
          respond 404
        }
        handle {
          respond 404
        }
      '';
    };
  };
}
