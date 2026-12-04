{ config, lib, ... }:
{
  # NVIDIA's userspace libraries remain proprietary with open kernel modules.
  nixpkgs.config.allowUnfreePredicate =
    pkg:
    builtins.elem (lib.getName pkg) [
      "nvidia-x11"
      "nvidia-settings"
      "nvidia-persistenced"
    ];
  hardware.graphics.enable = true;
  hardware.nvidia = {
    open = true;
    package = config.boot.kernelPackages.nvidiaPackages.production;
    nvidiaSettings = false;
    nvidiaPersistenced = false;
    dynamicBoost.enable = false;
    # This flag configures system suspend, which this server never uses.
    powerManagement.enable = false;
    modesetting.enable = true;
    moduleParams = {
      # NVIDIA's supported Ampere notebook default enables runtime D3.
      nvidia.NVreg_DynamicPowerManagement = "0x03";
      nvidia-drm.fbdev = lib.mkForce 0;
    };
  };
  boot.kernelModules = [ "nvidia_drm" ];

  # Both the GPU and its HDMI-audio PCI function must permit runtime suspend.
  services.udev.extraRules = ''
    ACTION=="add|bind", SUBSYSTEM=="pci", KERNEL=="0000:01:00.[01]", TEST=="power/control", ATTR{power/control}="auto"
  '';
}
