# Immich on tw: photo/video management, media on the NAS, database on local NVMe.
{ lib, pkgs, ... }:

let
  mediaPath = "/mnt/nas/share/immich";
  publicHost = "tw.tailef5943.ts.net";

  # Rebuild ONNX Runtime with the CUDA execution provider for Immich's
  # machine-learning service. Keep the override local to Immich so other
  # packages that depend on ONNX Runtime can use the standard binary cache.
  # ONNX Runtime 1.27.1 needs a pre-Blackwell architecture to build the CUDA
  # MoE kernels; otherwise the CUDA provider has unresolved symbols.
  # Include sm_90 alongside the RTX 5060 Ti's sm_120 (upstream PR #29824).
  immichPkgs = pkgs.extend (
    _final: prev: {
      onnxruntime = prev.onnxruntime.override {
        cudaSupport = true;
        # Fall back to CPU if CUDA is unavailable; OpenVINO GPU model loading
        # fails on this host with CL_MEM_OBJECT_ALLOCATION_FAILURE.
        openvinoSupport = false;
        tensorrtSupport = false;
        ncclSupport = false;
        cudaPackages = prev.cudaPackages // {
          flags = prev.cudaPackages.flags // {
            cmakeCudaArchitecturesString = "90;120";
          };
        };
      };
    }
  );
in
{
  services.immich = {
    enable = true;
    package = immichPkgs.immich;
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
      ExecStart = "${pkgs.tailscale}/bin/tailscale serve --bg --https=443 http://127.0.0.1:2283";
      ExecStop = "${pkgs.tailscale}/bin/tailscale serve --https=443 off";
    };
  };
}
