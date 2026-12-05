{ pkgs, ... }:
let
  jack = "alsa_output.platform-fe00b840.mailbox.stereo-fallback";
  hdmi = "alsa_output.platform-fef00700.hdmi.hdmi-stereo";
in
{
  imports = [ ./speedtest.nix ];

  home = {
    username = "user";
    homeDirectory = "/home/user";
    stateVersion = "26.05";
  };

  targets.genericLinux = {
    enable = true;
    gpu.enable = false;
  };
  programs.home-manager.enable = true;
  programs.gh = {
    enable = true;
    settings.git_protocol = "ssh";
  };
  programs.nh = {
    enable = true;
    flake = "/home/user/dotfiles/nix";
  };

  systemd.user.services.squeezelite = {
    Unit = {
      Description = "Squeezelite player for Music Assistant";
      After = [ "pipewire-pulse.service" ];
      Wants = [ "pipewire-pulse.service" ];
    };
    Service = {
      ExecStart = "${pkgs.squeezelite-pulse}/bin/squeezelite-pulse -n rpi -o ${jack}";
      Restart = "always";
      RestartSec = 5;
    };
    Install.WantedBy = [ "default.target" ];
  };

  systemd.user.services.living-room-hdmi-audio = {
    Unit = {
      Description = "Select the TV HDMI audio output";
      After = [ "wireplumber.service" ];
      Requires = [ "wireplumber.service" ];
    };
    Service = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "/usr/bin/pw-metadata -n default 0 default.configured.audio.sink '{ \"name\": \"${hdmi}\" }' Spa:String:JSON";
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
