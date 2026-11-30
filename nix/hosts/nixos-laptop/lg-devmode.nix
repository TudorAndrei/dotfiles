{ pkgs, ... }:
{
  systemd.services.lg-devmode-renew = {
    description = "Renew the LG TV Developer Mode session";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    path = [ pkgs.curl ];
    serviceConfig = {
      Type = "oneshot";
      DynamicUser = true;
      LoadCredential = [ "token:/etc/lg-devmode/token" ];
    };
    script = ''
      token=$(cat "$CREDENTIALS_DIRECTORY/token")
      curl -fsS --retry 5 --retry-delay 60 \
        "https://developer.lge.com/secure/ResetDevModeSession.dev?sessionToken=$token"
      echo
      curl -fsS "https://developer.lge.com/secure/CheckDevModeSession.dev?sessionToken=$token"
      echo
    '';
  };

  systemd.timers.lg-devmode-renew = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      Persistent = true;
      RandomizedDelaySec = "1h";
    };
  };
}
