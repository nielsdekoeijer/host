{ ... }: {
  flake.modules.nixos.nvidia =
    { config, ... }:
    {
      hardware.graphics = {
        enable = true;
        enable32Bit = true;
      };

      services.xserver.videoDrivers = [ "nvidia" ];
      hardware.nvidia.modesetting.enable = true;
      hardware.nvidia.package = config.boot.kernelPackages.nvidiaPackages.latest;
      hardware.nvidia.open = false;
    };
}
