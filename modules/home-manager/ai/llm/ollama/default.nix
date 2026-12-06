{ pkgs, ... }:
# This module only provides the `ollama` CLI. On tw the server itself runs as
# `services.ollama` (hosts/tw/configuration.nix) on 127.0.0.1:11435, so client
# commands need OLLAMA_HOST=127.0.0.1:11435.
#
# Open WebUI runs as a Docker container (not managed by nix). It uses the
# `unless-stopped` restart policy, so it starts with the rootless Docker user
# service (lingering is enabled in hosts/tw/configuration.nix).
#
# First-time setup (creates the container once):
#  docker run -d \
#        --network=host \
#        --restart unless-stopped \
#        -e OLLAMA_BASE_URL=http://127.0.0.1:11435 \
#        -v open-webui:/app/backend/data \
#        --name open-webui \
#        ghcr.io/open-webui/open-webui:main
#
# Existing container created with `--restart no`:
#  docker update --restart unless-stopped open-webui
#
# Daily usage:
#  docker stop open-webui    # stays stopped until started manually
#  docker start open-webui   # start again
{
  home.packages = with pkgs; [
    ollama
  ];
}
