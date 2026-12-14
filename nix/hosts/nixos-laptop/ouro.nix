{
  config,
  inputs,
  pkgs,
  ...
}:
let
  # Reach it over the tailnet at http://100.121.29.45:4100.
  # Ouro listens on loopback only: it refuses to bind a 100.64.0.0/10 address.
  # A socket proxy on the tailnet IP forwards to it. The firewall trusts
  # tailscale0, and the tailnet policy admits TCP 4100.
  tailnetIp = "100.121.29.45";
  webPort = 4000;
  tailnetPort = 4100;
  # OURO_OWNER_USERNAME, OURO_OWNER_PASSWORD and OURO_NODE_REGISTRATION_TOKEN.
  # It is a runtime file outside the repo and the Nix store (root, mode 0600).
  envFile = "/var/lib/ouro-secrets/ouro.env";
in
{
  imports = [ inputs.ouro.nixosModules.default ];

  services.ouro = {
    enable = true;
    # Build with the OTP/Elixir and nixpkgs pins that upstream tests.
    package = inputs.ouro.packages.${pkgs.stdenv.hostPlatform.system}.ouro;
    environmentFile = envFile;
    environment.OURO_ELIXIR_CODE = "true";
    environment.OURO_CAPABLE_MODEL = "openai_codex:gpt-6.3-astra";
    port = webPort;
    # No publicBaseUrl: Ouro then checks the origin against the request host.
    host = tailnetIp;
  };

  systemd.services.ouro.unitConfig.ConditionPathExists = [ envFile ];

  # FreeBind lets the socket bind before tailscaled assigns the address.
  systemd.sockets.ouro-tailnet-proxy = {
    description = "Ouro on the tailnet address";
    wantedBy = [ "sockets.target" ];
    listenStreams = [ "${tailnetIp}:${toString tailnetPort}" ];
    socketConfig.FreeBind = true;
  };

  systemd.services.ouro-tailnet-proxy = {
    description = "Forward the tailnet address to Ouro";
    requires = [ "ouro.service" ];
    after = [ "ouro.service" ];
    serviceConfig = {
      ExecStart = "${config.systemd.package}/lib/systemd/systemd-socket-proxyd 127.0.0.1:${toString webPort}";
      DynamicUser = true;
    };
  };
}
