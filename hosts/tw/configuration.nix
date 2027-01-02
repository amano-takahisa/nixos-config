# TW host configuration - Desktop with NVIDIA GPU and Windows dual boot
{ pkgs, ... }:

let
  nas = "192.168.1.225";
  nfsOptions = [
    "_netdev"
    "nofail"
    "noauto"
    "x-systemd.automount"
    "x-systemd.mount-timeout=10s"
  ];
in
{
  imports = [
    ../../modules/system/common
    ../../modules/system/input/ime.nix
    ../../modules/system/services/geoclue2.nix
    ../../modules/system/services/immich.nix
    ../../modules/system/services/openvpn.nix
    ../../modules/system/services/podman.nix
    ../../modules/system/ui/plasma.nix
    ./hardware-configuration.nix
  ];

  # Boot loader (systemd-boot) with a Windows entry.
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot = {
    edk2-uefi-shell.enable = true;
    enable = true;
    windows."windows" = {
      efiDeviceHandle = "HD0b";
      sortKey = "y_windows";
      title = "Windows 11";
    };
  };
  boot.loader.timeout = 5;

  zramSwap.enable = true;

  environment.etc."xdg/autostart/lock-plasma-session.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Lock Plasma Session
    OnlyShowIn=KDE;
    Exec=/run/current-system/sw/bin/loginctl lock-session auto
  '';

  # Ollama server for Open WebUI. Runs as a systemd service from boot.
  services.ollama = {
    enable = true;
    group = "ollama";
    host = "127.0.0.1";
    package = pkgs.ollama-cuda;
    port = 11435;
    user = "ollama";
  };

  systemd.services.ollama.serviceConfig.Restart = "always";

  environment.variables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
  };

  fileSystems."/mnt/nas/public" = {
    device = "${nas}:/volume1/Public";
    fsType = "nfs";
    options = nfsOptions ++ [ "x-systemd.idle-timeout=600" ];
  };

  fileSystems."/mnt/nas/share" = {
    device = "${nas}:/volume1/share";
    fsType = "nfs";
    # Keep the mount active while immich-server depends on it.
    options = nfsOptions;
  };

  # NVIDIA GPU.
  hardware.graphics.enable = true;
  hardware.nvidia = {
    modesetting.enable = true;
    open = true;
  };

  # Allow SSH, Immich HTTPS, and KRDP connections over Tailscale only.
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [
    22
    443
    3389
    6768
  ];
  networking.hostName = "tw";
  networking.interfaces.enp5s0.wakeOnLan.enable = true;
  networking.networkmanager.enable = true;

  programs.firefox.enable = true;
  programs.kdeconnect.enable = true;

  security.rtkit.enable = true;

  services.displayManager = {
    autoLogin = {
      enable = true;
      user = "takahisa";
    };
    defaultSession = "plasma";
  };

  services.openssh.openFirewall = false;

  services.pipewire = {
    alsa.enable = true;
    alsa.support32Bit = true;
    enable = true;
    pulse.enable = true;
  };

  services.printing.enable = true;
  services.pulseaudio.enable = false;

  services.tailscale = {
    enable = true;
    extraSetFlags = [ "--ssh" ];
  };

  services.xserver = {
    enable = true;
    videoDrivers = [ "nvidia" ];
    xkb.layout = "us";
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
  system.stateVersion = "26.05"; # Did you read the comment?

  users.users.takahisa.extraGroups = [ "networkmanager" ];
  # Start user services (rootless Docker, open-webui) at boot, before login.
  users.users.takahisa.linger = true;
}
