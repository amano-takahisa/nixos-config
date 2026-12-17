{ pkgs, ... }:

{
  programs.kitty = {
    enable = true;
    font.name = "HackGen Console NF";
    shellIntegration = {
      enableFishIntegration = true;
    };
  };
}
