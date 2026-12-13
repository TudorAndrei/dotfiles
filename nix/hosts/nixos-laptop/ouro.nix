{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  tailnetHost = "nixos-laptop.tail582219.ts.net";
  # Ouro listens on loopback only. Tailscale Serve gives it an HTTPS name that
  # only tailnet devices reach: https://nixos-laptop.tail582219.ts.net:4100.
  webPort = 4000;
  httpsPort = 4100;
  # OURO_OWNER_USERNAME, OURO_OWNER_PASSWORD and OURO_NODE_REGISTRATION_TOKEN.
  # It is a runtime file outside the repo and the Nix store (root, mode 0600).
  envFile = "/var/lib/ouro-secrets/ouro.env";
  tailscale = lib.getExe config.services.tailscale.package;
in
{
  imports = [ inputs.ouro.nixosModules.default ];

  services.ouro = {
    enable = true;
    # Build with the OTP/Elixir and nixpkgs pins that upstream tests.
    package = inputs.ouro.packages.${pkgs.stdenv.hostPlatform.system}.ouro;
    environmentFile = envFile;
    port = webPort;
    host = tailnetHost;
    publicBaseUrl = "https://${tailnetHost}:${toString httpsPort}";
  };

  systemd.services.ouro.unitConfig.ConditionPathExists = [ envFile ];

  systemd.services.ouro-tailscale-serve = {
    description = "Serve Ouro over HTTPS on the tailnet";
    wants = [ "tailscaled.service" ];
    after = [
      "tailscaled.service"
      "ouro.service"
    ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      # tailscaled can still be logging in right after boot.
      Restart = "on-failure";
      RestartSec = 10;
      ExecStart = "${tailscale} serve --bg --yes --https=${toString httpsPort} http://127.0.0.1:${toString webPort}";
      ExecStop = "${tailscale} serve --https=${toString httpsPort} off";
    };
  };
}
