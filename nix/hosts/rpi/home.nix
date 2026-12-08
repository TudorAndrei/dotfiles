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
    clean = {
      enable = true;
      dates = "weekly";
      extraArgs = "--keep 3";
    };
  };

  systemd.user.services.squeezelite = {
    Unit.Description = "Squeezelite player for Music Assistant";
    Service = {
      ExecStartPre = "-/usr/bin/amixer -q -c Headphones sset PCM 0dB unmute";
      ExecStart = "${pkgs.squeezelite}/bin/squeezelite -n rpi -m dc:a6:32:a4:f3:db -o hw:CARD=Headphones,DEV=0 -R vE -C 1";
      Restart = "always";
      RestartSec = 5;
    };
    Install.WantedBy = [ "default.target" ];
  };

  xdg.configFile = {
    "wireplumber/wireplumber.conf.d/51-speaker-jack.conf".text = ''
      monitor.alsa.rules = [
        {
          matches = [ { node.name = "${jack}" } ]
          actions = { update-props = { session.suspend-timeout-seconds = 1 } }
        }
      ]
      monitor.bluez.properties = {
        bluez5.enable-sbc-xq = true
        bluez5.codecs = [ aptx_hd aptx sbc_xq sbc ]
        bluez5.roles = [ a2dp_sink a2dp_source avrcp ]
      }
      monitor.bluez.rules = [
        {
          matches = [ { node.name = "~bluez_input.*" } ]
          actions = {
            update-props = {
              bluez5.media-source-role = "playback"
              target.object = "${jack}"
              node.dont-fallback = true
            }
          }
        }
      ]
    '';
    "pipewire/pipewire.conf.d/10-sample-rates.conf".text = ''
      context.properties = {
        default.clock.allowed-rates = [ 44100 48000 88200 96000 ]
      }
    '';
  };

  systemd.user.services.bluetooth-speaker = {
    Unit = {
      Description = "Accept Bluetooth audio from phones";
      After = [ "wireplumber.service" ];
    };
    Service = {
      ExecStartPre = [
        "/usr/bin/bluetoothctl power on"
        "/usr/bin/bluetoothctl discoverable-timeout 0"
        "/usr/bin/bluetoothctl discoverable on"
        "/usr/bin/bluetoothctl pairable on"
      ];
      ExecStart = "${pkgs.bluez-tools}/bin/bt-agent -c NoInputNoOutput";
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
