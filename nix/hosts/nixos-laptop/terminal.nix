{
  lib,
  pkgs,
  unstable,
  inputs,
  ...
}:
{
  programs.zsh.enable = true;
  programs.zsh.enableGlobalCompInit = false;
  users.users.tudor.shell = pkgs.zsh;
  environment.sessionVariables = {
    AGENT_BROWSER_EXECUTABLE_PATH = "${unstable.chromium}/bin/chromium";
    PKG_CONFIG_PATH = "${unstable.openssl.dev}/lib/pkgconfig";
  };

  systemd.tmpfiles.rules = [
    "d /home/tudor/.local/state/zsh 0700 tudor users -"
    "d /home/tudor/.local/share/zsh 0700 tudor users -"
  ];

  home-manager = {
    useUserPackages = true;
    useGlobalPkgs = true;
    extraSpecialArgs = {
      inherit unstable;
      claude-code = inputs.claude-code.packages.${pkgs.stdenv.hostPlatform.system}.default;
      codex = inputs.codex-cli.packages.${pkgs.stdenv.hostPlatform.system}.default;
    };
    backupFileExtension = "hm-backup";
    users.tudor = {
      imports = [
        ../../home.nix
        inputs.rex.homeManagerModules.default
      ];
      programs.nh.enable = lib.mkForce false;
      programs.rex.sshGuard = false;
      services.rex = {
        enable = true;
        extraListen = [ "tailnet://:7297" ];
        extraArgs = [ "--tailnet-allow-identified" ];
      };
      manual.manpages.enable = false;
      xdg.configFile."mise/config.toml".text = lib.mkAfter "activate_shims = false";
    };
  };

}
