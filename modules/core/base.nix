{ inputs, config, ... }:
let
  user = "niels";
  stateVersion = "25.11";
in
{
  flake.modules.nixos.base = { pkgs, lib, ... }: {
    imports = [
      config.flake.modules.nixos.maintenance
      config.flake.modules.nixos.devNix
      inputs.disko.nixosModules.disko
      inputs.home-manager.nixosModules.home-manager
    ];
    home-manager = {
      sharedModules = with config.flake.modules.homeManager; [
        cli
        bash
        git
        nvim
      ];
      useGlobalPkgs = true;
      useUserPackages = true;
      users.${user}.home = {
        username = user;
        inherit stateVersion;
      };
    };
    system.stateVersion = stateVersion;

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
    # firmware
    hardware.enableAllFirmware = true;
    hardware.enableRedistributableFirmware = true;
    nixpkgs.config.allowUnfree = true;

    # user
    users.groups.${user}.gid = 1000;
    users.users.${user} = {
      isNormalUser = true;
      hashedPasswordFile = "/etc/nixos/initial-password-hash";
      group = "${user}";
      uid = 1000;
      extraGroups = [
        "wheel"
        "video"
        "input"
        "seat"
        "netdev"
        "networkmanager"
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
      kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;
      kernelModules = [
        "uinput"
      ];
    };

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
  };
}
