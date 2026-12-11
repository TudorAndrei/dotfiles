{
  pkgs,
  unstable,
  options,
  ...
}:
let
  cliproxyUrl = "http://127.0.0.1:8318";
  cliproxyKey = pkgs.writeShellApplication {
    name = "cliproxy-key";
    runtimeInputs = [ pkgs.yq-go ];
    text = ''
      /run/wrappers/bin/sudo cat /srv/cliproxy/config.yaml | yq '.access["api-keys"][0]'
    '';
  };
  claudeSettings = (pkgs.formats.json { }).generate "claude-settings.json" {
    apiKeyHelper = "${cliproxyKey}/bin/cliproxy-key";
    autoMemoryEnabled = false;
    env = {
      ANTHROPIC_BASE_URL = cliproxyUrl;
      CLAUDE_CODE_ENABLE_GATEWAY_MODEL_DISCOVERY = "1";
    };
  };
  loginKeyring = pkgs.writeText "login.keyring" ''
    [keyring]
    display-name=Login
    ctime=0
    mtime=0
    lock-on-idle=false
    lock-after=false
  '';
  codexConfig = (pkgs.formats.toml { }).generate "codex-cliproxy-config.toml" {
    model = "gpt-6.2-sol";
    model_provider = "cliproxy";
    model_providers.cliproxy = {
      name = "Home CLIProxyAPI";
      base_url = "${cliproxyUrl}/v1";
      wire_api = "responses";
      supports_websockets = false;
      auth = {
        command = "${cliproxyKey}/bin/cliproxy-key";
        timeout_ms = 10000;
        refresh_interval_ms = 0;
      };
    };
  };
in
{
  programs.nix-ld.enable = true;
  programs.nix-ld.libraries =
    options.programs.nix-ld.libraries.default
    ++ (with pkgs; [
      glib
      nspr
      nss
      at-spi2-core
      dbus
      expat
      systemd
      alsa-lib
      libgbm
      libxkbcommon
      libx11
      libxcb
      libxcomposite
      libxdamage
      libxext
      libxfixes
      libxrandr
    ]);
  services.envfs.enable = true;
  services.gnome.gnome-keyring.enable = true;
  users.users.tudor.linger = true;
  environment.localBinInPath = true;

  environment.systemPackages = with pkgs; [
    nodejs_24
    gh
    ripgrep
    fd
    jq
    curl
    unzip
    lsof
    dnsutils
    imagemagick
    cliproxyKey
    libsecret
    (unstable.callPackage ../../pkgs/tokenburnmarket { })
  ];

  systemd = {
    oomd.enableUserSlices = true;

    user = {
      slices.app-t3code = {
        description = "T3 Code agents";
        sliceConfig = {
          MemoryMax = "12G";
          MemorySwapMax = "16G";
          ManagedOOMMemoryPressure = "kill";
          ManagedOOMMemoryPressureLimit = "80%";
        };
      };

      units."t3code-.scope" = {
        overrideStrategy = "asDropin";
        text = ''
          [Scope]
          MemoryMax=11G
        '';
      };

      services.t3code = {
        overrideStrategy = "asDropin";
        environment.AGENT_BROWSER_IDLE_TIMEOUT_MS = "600000";
        serviceConfig = {
          MemoryHigh = "2500M";
          MemoryMax = "3G";
          MemorySwapMax = "512M";
        };
      };

      services.keyring-unlock = {
        description = "Start the passwordless login keyring";
        wantedBy = [ "default.target" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = "${pkgs.bash}/bin/bash -c 'printf \"\" | ${pkgs.gnome-keyring}/bin/gnome-keyring-daemon --unlock --components=secrets'";
        };
      };
    };

    tmpfiles.rules = [
      "d /home/tudor/.local/share/keyrings 0700 tudor users -"
      "f /home/tudor/.local/share/keyrings/default 0600 tudor users - login"
      "C /home/tudor/.local/share/keyrings/login.keyring 0600 tudor users - ${loginKeyring}"
      "d /home/tudor/.claude 0700 tudor users -"
      "L+ /home/tudor/.claude/settings.json - - - - ${claudeSettings}"
      "d /home/tudor/.codex-cliproxy 0700 tudor users -"
      "C /home/tudor/.codex-cliproxy/config.toml 0600 tudor users - ${codexConfig}"
    ];
  };
}
