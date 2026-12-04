{
  imports = [
    ../../modules/system/common
    ../../modules/system/input/ime.nix
    ../../modules/system/ui/plasma.nix
    ../../modules/system/services/geoclue2.nix
    ./hardware-configuration.nix
  ];

  boot.loader.systemd-boot = {
    enable = true;
    edk2-uefi-shell.enable = true;
    windows."windows" = {
      title = "Windows 11";
      efiDeviceHandle = "HD0b";
      sortKey = "y_windows";
    };
  };
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.timeout = 5;

  networking.hostName = "tw";
  networking.networkmanager.enable = true;
  networking.interfaces.enp5s0.wakeOnLan.enable = true;
  services.tailscale = {
    enable = true;
    extraSetFlags = [ "--ssh" ];
  };
  # Allow SSH and KRDP connections over Tailscale only.
  services.openssh.openFirewall = false;
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 22 3389 ];

  services.xserver = {
    enable = true;
    videoDrivers = [ "nvidia" ];
    xkb.layout = "us";
  };
  hardware.graphics.enable = true;
  hardware.nvidia = {
    modesetting.enable = true;
    open = true;
  };
  services.displayManager.autoLogin = {
    enable = true;
    user = "takahisa";
  };
  services.displayManager.defaultSession = "plasma";

  environment.etc."xdg/autostart/lock-plasma-session.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Lock Plasma Session
    OnlyShowIn=KDE;
    Exec=/run/current-system/sw/bin/loginctl lock-session auto
  '';

  services.printing.enable = true;

  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  users.users.takahisa.extraGroups = [ "networkmanager" ];

  programs.kdeconnect.enable = true;

  environment.variables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
  };

  programs.firefox.enable = true;

  # Keep the version used for the initial installation.
  system.stateVersion = "26.05";
}
