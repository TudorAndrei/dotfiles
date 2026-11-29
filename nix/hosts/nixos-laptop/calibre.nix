_:
{
  services.calibre-web = {
    enable = true;
    listen = {
      ip = "0.0.0.0";
      port = 8089;
    };
    openFirewall = false;
    options = {
      calibreLibrary = "/var/lib/calibre-web/library";
      enableBookUploading = true;
      enableBookConversion = true;
      enableKepubify = true;
    };
  };

  systemd.services.calibre-web = {
    wants = [ "tailscaled.service" ];
    after = [ "tailscaled.service" ];
  };
}
