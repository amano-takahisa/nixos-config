# Immich on tw: photo/video management, media on the NAS, database on local NVMe.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  mediaPath = "/mnt/nas/share/immich";
  publicHost = "tw.tailef5943.ts.net";

  immich = config.services.immich;
  cdiGenerator = "nvidia-container-toolkit-cdi-generator.service";
in
{
  hardware.nvidia-container-toolkit.enable = true;

  virtualisation.oci-containers = {
    backend = "podman";
    containers.immich-machine-learning = {
      image = "ghcr.io/immich-app/immich-machine-learning:v${immich.package.version}-cuda";
      devices = [ "nvidia.com/gpu=all" ];
      ports = [ "127.0.0.1:${toString immich.machine-learning.port}:3003" ];
      volumes = [ "immich-model-cache:/cache" ];
    };
  };

  systemd.services.podman-immich-machine-learning = {
    wants = [ cdiGenerator ];
    after = [ cdiGenerator ];
  };

  services.immich = {
    enable = true;
    # The NixOS module also uses these settings for the server's ML endpoint.
    machine-learning = {
      enable = false;
      host = "127.0.0.1";
    };
    host = "127.0.0.1";
    port = 2283;
    mediaLocation = mediaPath;
    # NVIDIA RTX 5060 Ti and the AMD iGPU render nodes.
    accelerationDevices = [
      "/dev/nvidia0"
      "/dev/nvidiactl"
      "/dev/nvidia-uvm"
      "/dev/nvidia-uvm-tools"
      "/dev/nvidia-modeset"
      "/dev/dri/renderD128"
      "/dev/dri/renderD129"
    ];
  };

  # The NAS media directory is provisioned as takahisa:users with mode 2770
  # (see README). Grant the immich service user access through the users group.
  users.users.immich.extraGroups = [ "users" ];

  # The module's tmpfiles rule chowns/chmods the media directory as root; on the
  # NFS mount that is squashed to nobody, so the directory is managed out of band.
  systemd.tmpfiles.settings.immich = lib.mkForce { };

  # Never let Immich start before the NAS is mounted, so uploads cannot be
  # written into the empty local mountpoint.
  systemd.services.immich-server = {
    bindsTo = [ "mnt-nas-share.mount" ];
    after = [ "mnt-nas-share.mount" ];
    serviceConfig.ReadOnlyPaths = [ "-/mnt/nas/share/photo" ];
  };

  # A failed mount cancels the start job before Restart= can take effect.
  # Retry the whole transaction until the first successful start this boot.
  systemd.timers.immich-start-retry = {
    wantedBy = [ "timers.target" ];
    timerConfig.OnBootSec = "1min";
  };

  systemd.services.immich-start-retry = {
    description = "Retry Immich startup after a NAS mount failure";
    after = [ "immich-server.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.systemd}/bin/systemctl start immich-server.service";
      Restart = "on-failure";
      RestartSec = "1min";
      RemainAfterExit = true;
    };
  };

  # Tailscale Serve terminates HTTPS with a Tailscale-provisioned certificate
  # and proxies to the loopback-only Immich listener.
  systemd.services.tailscale-serve-immich = {
    description = "Serve Immich over Tailscale HTTPS on ${publicHost}";
    wantedBy = [ "multi-user.target" ];
    wants = [ "tailscaled.service" ];
    after = [
      "tailscaled.service"
      "immich-server.service"
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      # tailscaled can be active while its backend is still in NoState.
      ExecStartPre = "${pkgs.tailscale}/bin/tailscale wait --timeout=60s";
      ExecStart = "${pkgs.tailscale}/bin/tailscale serve --bg --https=443 http://127.0.0.1:2283";
      ExecStop = "${pkgs.tailscale}/bin/tailscale serve --https=443 off";
    };
  };
}
