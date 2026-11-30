{ pkgs, ... }:

{
  # IME configuration - fcitx5 with mozc
  i18n.inputMethod = {
    type = "fcitx5";
    enable = true;
    fcitx5 = {
      waylandFrontend = true;
      addons = with pkgs; [
        fcitx5-mozc
        kdePackages.fcitx5-qt
      ];
    };
  };

  # KWin launches Fcitx with the Wayland input method socket.
  environment.etc."xdg/autostart/org.fcitx.Fcitx5.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Fcitx 5
    Hidden=true
  '';

  environment.variables.GLFW_IM_MODULE = "ibus";
}
