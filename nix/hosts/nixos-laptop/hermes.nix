{
  inputs,
  lib,
  pkgs,
  unstable,
  ...
}:
let
  # Reach it over the tailnet at http://100.121.29.45:9120.
  webappPort = 9120;
  # Sign-in for the remote Webapp: HERMES_DASHBOARD_BASIC_AUTH_{USERNAME,PASSWORD_HASH,SECRET}.
  # It is a runtime file outside the repo and the Nix store (mode 0600).
  webappAuthEnv = "/home/tudor/.config/hermes/webapp-auth.env";
  # The gateway unit sets NoNewPrivileges, so it cannot run cliproxy-key (sudo).
  # A root oneshot copies the proxy key here, readable only by tudor.
  cliproxyKeyFile = "/run/hermes/cliproxy-key";
in
{
  # Hermes Agent (Nous Research), from its flake's Home Manager module.
  # Upstream recommends the user-level module: credentials, memory, sessions
  # and cron jobs belong to one person. State lives in ~/.hermes.
  home-manager.users.tudor = {
    imports = [ inputs.hermes-agent.homeManagerModules.default ];

    programs.hermes-agent.enable = true;

    services.hermes-agent = {
      enable = true;

      # The gateway is the long-running process. It serves the Webapp that
      # Hermes Desktop ("Remote machine") and browsers on the tailnet use.
      gateway.enable = true;
      environmentFiles = [ webappAuthEnv ];

      settings = {
        # GPT models only, through the local CLIProxyAPI (see cliproxy.nix),
        # with the same Responses wire as Codex in agents.nix.
        # Auxiliary tasks (titles, compression, vision) follow the main model.
        model = {
          default = "gpt-6-sol";
          provider = "cliproxy";
        };
        providers.cliproxy = {
          base_url = "http://127.0.0.1:8318/v1";
          api_mode = "codex_responses";
          key_cmd = "${pkgs.coreutils}/bin/cat ${cliproxyKeyFile}";
        };

        # Hermes downloads a generic Linux Chromium that cannot find its shared
        # libraries on NixOS. Use the Nixpkgs build instead.
        browser.executable_path = lib.getExe unstable.chromium;

        # The firewall opens this port only on tailscale0 (a trusted
        # interface), like Homepage. A non-loopback bind turns on the
        # password sign-in gate.
        webapp = {
          enabled = true;
          host = "0.0.0.0";
          port = webappPort;
        };
      };
    };
  };

  systemd.services.hermes-cliproxy-key = {
    description = "Copy the CLIProxyAPI key for Hermes";
    after = [ "cliproxyapi.service" ];
    wantedBy = [ "multi-user.target" ];
    unitConfig.RequiresMountsFor = [ "/srv/cliproxy" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      RuntimeDirectory = "hermes";
      RuntimeDirectoryMode = "0700";
      RuntimeDirectoryPreserve = true;
      UMask = "0077";
    };
    script = ''
      ${lib.getExe pkgs.yq-go} '.access["api-keys"][0]' /srv/cliproxy/config.yaml > ${cliproxyKeyFile}.tmp
      chown tudor:users /run/hermes ${cliproxyKeyFile}.tmp
      chmod 0400 ${cliproxyKeyFile}.tmp
      mv -f ${cliproxyKeyFile}.tmp ${cliproxyKeyFile}
    '';
  };
  # Refresh the copy when the proxy config changes.
  systemd.paths.hermes-cliproxy-key = {
    wantedBy = [ "multi-user.target" ];
    pathConfig.PathChanged = "/srv/cliproxy/config.yaml";
  };
}
