# SX2 host configuration - Lightweight desktop environment
{ ... }:

{
  imports = [
    ../../modules/system/common
    ../../modules/system/input/ime.nix
    ../../modules/system/ui/plasma.nix
    ./hardware-configuration.nix
  ];

  # Boot loader (GRUB).
  boot.loader.grub = {
    device = "/dev/sda";
    enable = true;
    useOSProber = true;
  };

  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  networking.hostName = "sx2";
  networking.networkmanager.enable = true;

  # Sound (PipeWire).
  security.rtkit.enable = true;
  services.pipewire = {
    alsa.enable = true;
    alsa.support32Bit = true;
    enable = true;
    pulse.enable = true;
  };

  # Printing (CUPS).
  services.printing.enable = true;

  services.xserver.enable = false;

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
}
