{ pkgs, ... }:
let
  jack = "alsa_output.platform-fe00b840.mailbox.stereo-fallback";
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
      After = [
        "pipewire.service"
        "wireplumber.service"
      ];
    };
    Service = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.writeShellScript "living-room-select-hdmi-audio" ''
        for _ in $(seq 40); do
          id=$(/usr/bin/wpctl status -n | sed -n '/Sinks:/,/Sources:/p' | grep -m1 '${jack}' | grep -oE '[0-9]+\.' | tr -d .)
          if [ -n "$id" ]; then
            exec /usr/bin/wpctl set-default "$id"
          fi
          sleep 0.5
        done
        echo "The HDMI audio output is not available." >&2
        exit 1
      ''}";
    };
    Install.WantedBy = [ "default.target" ];
  };
}
