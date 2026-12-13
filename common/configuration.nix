# common/configuration.nix
#
# Shared NixOS configuration for all devices.
{
  config,
  pkgs,
  user,
  hostName,
  stateVersion,
  lib,
  inputs,
  ...
}:
{
  system.stateVersion = stateVersion;
  networking.hostName = hostName;

  # flakes
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # timezone
  time.timeZone = "Europe/Amsterdam";

  # networking
  networking.networkmanager.enable = true;
  networking.networkmanager.dns = "systemd-resolved";
  networking.useDHCP = lib.mkDefault true;
  services.dbus.enable = true;
  services.resolved.enable = true;
  services.mullvad-vpn.enable = true;
  services.mullvad-vpn.package = pkgs.mullvad-vpn;

  # bluetooth
  hardware.bluetooth.enable = true;
  services.blueman.enable = true;

  # removable storage (user-session automount is configured in Home Manager)
  services.udisks2.enable = true;

  # firmware
  hardware.enableAllFirmware = true;
  hardware.enableRedistributableFirmware = true;
  nixpkgs.config.allowUnfree = true;

  # user
  users.groups.${user}.gid = 1000;
  users.users.${user} = {
    isNormalUser = true;
    initialPassword = " ";
    group = "${user}";
    uid = 1000;
    extraGroups = [
      "wheel"
      "video"
      "input"
      "seat"
      "netdev"
      "docker"
      "dialout"
      "tty"
      "audio"
    ];
  };

  # rt perms
  security.rtkit.enable = true;

  # man pages
  environment.systemPackages = [ pkgs.man-pages ];
  environment.pathsToLink = [ "/share/bash-completion" ];
  documentation = {
    dev.enable = true;
    man.cache.enable = false;
    nixos.includeAllModules = true;
  };

  # bootloader
  boot = {
    loader = {
      systemd-boot = {
        enable = true;
        configurationLimit = 3;
      };
      efi.canTouchEfiVariables = true;
    };
    initrd.availableKernelModules = [
      "xhci_pci"
      "ahci"
      "nvme"
      "usbhid"
      "usb_storage"
      "sd_mod"
      "rtsx_pci_sdmmc"
    ];
    kernelPackages = lib.mkDefault pkgs.linuxPackages;
    kernel.sysctl."kernel.unprivileged_bpf_disabled" = 0;
    kernelModules = [
      "uinput"
      "kvm-intel"
      "cp210x"
      "ftdi_sio"
      "ch341"
    ];
  };

  # docker
  virtualisation.docker.enable = true;
  virtualisation.docker.rootless.enable = true;

  # audio
  services.pipewire = {
    enable = true;
    pulse.enable = true;
  };

  # touchpad
  services.libinput.enable = true;

  # display manager + hyprland
  services.displayManager.gdm.enable = true;
  services.displayManager.defaultSession = "hyprland";
  programs.hyprland.enable = true;
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  # nix-ld
  programs.nix-ld.enable = true;

  # direnv + envfs
  programs.direnv.enable = true;
  services.envfs.enable = true;

  # OOM killer
  services.earlyoom.enable = true;

  # PAM limits (audio + fd limits)
  security.pam.loginLimits = [
    {
      domain = "@audio";
      type = "-";
      item = "rtprio";
      value = "99";
    }
    {
      domain = "@audio";
      type = "-";
      item = "memlock";
      value = "unlimited";
    }
    {
      domain = "*";
      type = "hard";
      item = "nofile";
      value = "1048576";
    }
    {
      domain = "*";
      type = "soft";
      item = "nofile";
      value = "1048576";
    }
  ];

  systemd.settings.Manager.DefaultLimitNOFILE = "1048576";
}
