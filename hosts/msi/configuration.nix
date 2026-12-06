# MSI host configuration - Full-featured desktop environment
{ config, pkgs, ... }:

let
  nas = "192.168.1.225";
  nfsOptions = [
    "_netdev"
    "nofail"
    "noauto"
    "x-systemd.automount"
    "x-systemd.idle-timeout=600"
    "x-systemd.mount-timeout=10s"
  ];
in
{
  imports = [
    ../../modules/system/common
    ../../modules/system/input/ime.nix
    ../../modules/system/services/geoclue2.nix
    ../../modules/system/services/kind.nix
    ../../modules/system/services/openvpn.nix
    ../../modules/system/services/podman.nix
    ../../modules/system/services/scanservjs.nix
    ../../modules/system/services/waydroid.nix
    ../../modules/system/ui/plasma.nix
    ./hardware-configuration.nix
  ];

  # Boot loader (systemd-boot).
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot = {
    configurationLimit = 20;
    enable = true;
  };

  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  environment.systemPackages = with pkgs; [
    cudatoolkit
    kdePackages.partitionmanager
    kdePackages.plasma-browser-integration
    remmina
    wakeonlan
  ];

  fileSystems."/mnt/nas/public" = {
    device = "${nas}:/volume1/Public";
    fsType = "nfs";
    options = nfsOptions;
  };

  fileSystems."/mnt/nas/share" = {
    device = "${nas}:/volume1/share";
    fsType = "nfs";
    options = nfsOptions;
  };

  # Bluetooth.
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General = {
        Experimental = true;
        FastConnectable = true;
      };
      Policy = {
        AutoEnable = true;
      };
    };
  };

  # NVIDIA GPU.
  hardware.graphics.enable = true;
  hardware.nvidia = {
    modesetting.enable = true;
    nvidiaSettings = true;
    open = false;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
    powerManagement.enable = false;
  };

  networking.firewall = rec {
    interfaces.tailscale0.allowedTCPPorts = [ 6768 ];
    allowedTCPPortRanges = [
      {
        from = 1714;
        to = 1764;
      }
    ];
    allowedUDPPortRanges = allowedTCPPortRanges;
  };
  networking.hostName = "msi";
  networking.networkmanager.enable = true;

  programs.kdeconnect.enable = true;

  services.blueman.enable = true;

  services.pipewire = {
    alsa.enable = true;
    enable = true;
    pulse.enable = true;
    # Keep the internal speaker open to avoid clipping short sounds after idle.
    wireplumber.extraConfig."51-msi-speaker-no-suspend" = {
      "monitor.alsa.rules" = [
        {
          matches = [
            {
              "node.name" = "alsa_output.pci-0000_00_1f.3-platform-skl_hda_dsp_generic.HiFi__Speaker__sink";
            }
          ];
          actions.update-props = {
            "session.suspend-timeout-seconds" = 0;
          };
        }
      ];
    };
  };

  # Tailscale: reach this host from the phone (tailnet) without port forwarding.
  # Run `sudo tailscale up --ssh` once to join; --ssh enables Tailscale SSH
  # (tailnet identity auth, no authorized_keys needed on the phone).
  services.tailscale.enable = true;

  # QMK keyboard firmware udev rules.
  services.udev.packages = [ pkgs.qmk-udev-rules ];

  services.xserver = {
    enable = false;
    videoDrivers = [ "nvidia" ];
  };

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "25.05"; # Did you read the comment?

  users.users.takahisa.extraGroups = [
    "networkmanager"
    "uucp"
  ];

  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.kdePackages.xdg-desktop-portal-kde ];
  };
}
