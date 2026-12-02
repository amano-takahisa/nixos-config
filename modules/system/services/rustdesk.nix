{ pkgs, ... }:

let
  rustdesk = import ../../../lib/rustdesk.nix { inherit pkgs; };
in
{
  environment.systemPackages = [ rustdesk ];

  systemd.services.rustdesk = {
    description = "RustDesk Remote Desktop Service";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];

    path = [ pkgs.sudo ];

    serviceConfig = {
      ExecStart = "${rustdesk}/bin/rustdesk --service";
      Restart = "on-failure";
    };
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 21118 ];
}
