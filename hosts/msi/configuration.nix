# MSI host configuration - Full-featured desktop environment
{ config, pkgs, ... }:

{
  imports = [
    ../../modules/system/common
    ../../modules/system/input/ime.nix
    ../../modules/system/services/geoclue2.nix
    ../../modules/system/services/kind.nix
    ../../modules/system/services/openvpn.nix
    ../../modules/system/services/podman.nix
    ../../modules/system/services/rustdesk.nix
    ../../modules/system/services/scanservjs.nix
    ../../modules/system/services/waydroid.nix
    ./hardware-configuration.nix
  ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 20;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "msi";
  networking.networkmanager.enable = true;

  services.xserver.enable = false;

  # Enable the KDE Plasma Desktop Environment.
  services.displayManager.sddm.enable = true;
  services.desktopManager.plasma6.enable = true;

  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.kdePackages.xdg-desktop-portal-kde ];
  };

  services.pipewire = {
    enable = true;
    alsa.enable = true;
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

  # Bluetooth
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
  services.blueman.enable = true;

  # NVIDIA GPU
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    modesetting.enable = true;
    powerManagement.enable = false;
    open = false;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
  };
  hardware.graphics.enable = true;

  # Host-specific user groups for keyboard firmware config
  services.udev.packages = [ pkgs.qmk-udev-rules ];
  users.users.takahisa.extraGroups = [ "networkmanager" "uucp" "wheel" ];

  programs.kdeconnect.enable = true;

  networking.firewall = rec {
    interfaces.tailscale0.allowedTCPPorts = [ 6768 ];
    allowedTCPPortRanges = [{ from = 1714; to = 1764; }];
    allowedUDPPortRanges = allowedTCPPortRanges;
  };

  # Tailscale: reach this host from the phone (tailnet) without port forwarding.
  # `openFirewall` (default true) puts tailscale0 in the firewall's trusted
  # interfaces, so sshd (22) and mosh (60000-61000) are reachable over the tailnet.
  # Run `sudo tailscale up --ssh` once to join; --ssh enables Tailscale SSH
  # (tailnet identity auth, no authorized_keys needed on the phone).
  services.tailscale.enable = true;

  environment.systemPackages = with pkgs; [
    cudatoolkit
    kdePackages.partitionmanager
    kdePackages.plasma-browser-integration
  ];

  # Slack depends on electron-39 which is EOL; allow until nixpkgs updates it
  nixpkgs.config.permittedInsecurePackages = [
    "electron-39.8.10"
  ];

  # This settings enables Ozone/Wayland support for Electron apps like
  # Slack and Discord.
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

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
}
