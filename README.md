[![Hippocratic License HL3-BDS-CL](https://img.shields.io/static/v1?label=Hippocratic%20License&message=HL3-BDS-CL&labelColor=5e2751&color=bc8c3d)](https://firstdonoharm.dev/version/3/0/bds-cl.html)

# NixOS Multi-Host Configuration

Multi-host NixOS and macOS user configuration managed with Nix flakes and home-manager.

## Hosts

| Host     | Type                  | Desktop      | Notable Features                                 |
| -------- | --------------------- | ------------ | ------------------------------------------------ |
| msi      | Desktop               | KDE Plasma 6 | NVIDIA/CUDA, Waydroid, Podman, Geospatial tools  |
| tw       | Desktop               | KDE Plasma 6 | Nixvim, Podman, Geospatial tools, Windows 11 boot entry  |
| wsl      | WSL2                  | None         | Terminal-focused                                 |
| chie-mac | macOS (Apple Silicon) | SSH          | Standalone Home Manager for takahisa; shared Mac |

## Quick Start

### NixOS system configuration

Use `rebuild.sh` for system changes on `msi`, `tw`, and `wsl`.
The script uses `sudo` and defaults to `$HOSTNAME` and `switch`.

```bash
./rebuild.sh msi switch
./rebuild.sh msi test   # Apply temporarily and keep the current boot default
```

### Standalone Home Manager

Use `home-rebuild.sh` without `sudo` to apply user packages and dotfiles on all
hosts. The available targets are `takahisa@chie-mac`, `takahisa@msi`,
`takahisa@tw`, and `takahisa@wsl`. It defaults to `switch` and uses
`$USER@$HOSTNAME` on Linux or `$USER@chie-mac` on macOS.

```bash
./home-rebuild.sh takahisa@chie-mac switch
./home-rebuild.sh takahisa@tw switch
./home-rebuild.sh takahisa@msi build  # Build the standalone profile without activating
```

On `tw`, Home Manager applies the [Mozc keymap](modules/system/input/mozc_keymap.txt)
on each activation and preserves the other settings in Mozc's `config1.db`.
If Mozc is already running when the keymap changes, log out and back in to load it.

### Migrate from integrated Home Manager

On any NixOS host still configured with `home-manager-takahisa.service`, build the
standalone profile first. Switch the NixOS generation to remove the service,
then activate the standalone profile. Run these commands as `takahisa` from the
repository root, substituting your host for `msi`.

```bash
./home-rebuild.sh takahisa@msi build &&
  ./rebuild.sh msi switch &&
  ./home-rebuild.sh takahisa@msi switch
```

Restore the user age key at `~/.config/sops/age/keys.txt` before activating
Home Manager if the key is missing.

## Setup

### Shared MacBook Pro (chie-mac)

Chie's existing nix-darwin configuration manages the system and Nix daemon.
This repository manages only `/Users/takahisa` with standalone Home Manager;
it does not define a Darwin system configuration or require sudo for updates.
The macOS account and SSH access must already exist, and the Nix daemon must
permit this user to build packages. No `trusted-users` change is needed for
the normal workflow.

The Mac profile shares fish, tmux, Git, gh, ghq, lazygit, direnv, Atuin, search
tools, Codex, omp, agent instructions/skills, and the external Nixvim configuration
with the Linux profiles. Linux desktop modules, services, secret activation,
and omp's NixOS-specific browser instructions are not imported.

Connect with `ssh chie-mac` as `takahisa`. Repositories on the Mac use the same
ghq layout as MSI: `~/ghq/personal/github.com/<owner>/<repository>`.
Before Home Manager is installed, obtain ghq and Git temporarily through Nix:

```bash
env GHQ_ROOT="$HOME/ghq/personal" nix shell nixpkgs#ghq nixpkgs#git \
  -c ghq get --update https://github.com/amano-takahisa/nixos-config.git
cd "$HOME/ghq/personal/github.com/amano-takahisa/nixos-config"
./home-rebuild.sh takahisa@chie-mac build
```

`ghq get --update` clones the repository on the first run and pulls updates if
it already exists. `GHQ_ROOT` explicitly selects MSI's personal repository root
before the shared Git configuration is installed. HTTPS avoids needing GitHub
SSH keys for the initial clone. Neither ghq nor Git needs to be installed
globally for this command. See the [ghq documentation](https://github.com/x-motemen/ghq).

After the build succeeds, activate the user environment:

```bash
./home-rebuild.sh takahisa@chie-mac switch
```

The activated environment provides ghq and Git, with `ghq.root` set to
`~/ghq/personal`, so subsequent use does not need the temporary Nix command or
the `GHQ_ROOT` override.

New local files must be added to Git before building a Git flake. Home Manager reports
conflicting existing dotfiles: review and move those files aside individually
before retrying; do not overwrite them blindly. Authenticate Codex, omp, and GitHub
as `takahisa` separately; credentials are not copied from Chie or stored here.

Reconnect with `ssh chie-mac`. Interactive SSH sessions enter fish through the
managed zsh configuration, without changing the account's registered login shell.
Noninteractive SSH commands, scp, and sftp retain zsh behavior. New tmux panes use
fish too. Confirm the tools are available:

```fish
type -a fish tmux codex omp nvim git gh ghq direnv rg fd
tmux new-session -s dev
```

For subsequent updates, pull the published changes and build on the Mac:

```bash
cd "$HOME/ghq/personal/github.com/amano-takahisa/nixos-config"
git pull --ff-only
./home-rebuild.sh takahisa@chie-mac build
```

`build` creates the generation without activating it. When ready to apply it, run:

```bash
./home-rebuild.sh takahisa@chie-mac switch
```

On macOS the helper's default target is `takahisa@chie-mac` (using the current
`$USER`), so `./home-rebuild.sh` also applies updates. The helper uses
the Home Manager CLI pinned by this repository's lock file. Roll back a user
generation with `home-manager generations`, then execute the desired generation's
`activate` script. This does not roll back Chie's system configuration.

Each development project provides its own `flake.nix` and ML dependencies.
This repository's `nix develop` environment supports both `x86_64-linux` and
`aarch64-darwin` for configuration maintenance.

#### Verify PyTorch GPU access over SSH

Run this from the repository on the Mac, inside an SSH session. It obtains uv
from the pinned nixpkgs input and creates an isolated Python environment using
the PyTorch macOS wheel; PyTorch is not installed into the Home Manager profile:

```bash
nix shell --inputs-from . nixpkgs#uv -c uv run --no-project --isolated --python 3.12 --with torch scripts/check-mps.py
```

The check requires MPS to be built and available, executes matrix multiplication
and a backward pass on `mps`, synchronizes the GPU, and compares results with CPU
results. CPU fallback is disabled. A `PASS` confirms those operations in that
SSH session; it does not guarantee support for every model or operation. The
resolved PyTorch version is printed, and uv may retain downloaded packages in
its user cache. Project dependencies should be pinned separately.
See the [PyTorch MPS documentation](https://docs.pytorch.org/docs/stable/notes/mps.html).

tmux preserves sessions across SSH disconnections while the Mac is awake;
it does not prevent sleep or guarantee computation while the lid is closed.

Terminal host indicators use green on `tw`, blue on other Linux hosts, and
orange on the Mac. tmux shows the host and session at the top, with a brighter
border around the active pane. Fish uses the same accent for its host label. The Mac label is
`chie-mac`, independent of the SSH connection or the Mac's system hostname.
Interactive fish shells on the Mac export `LC_CTYPE=en_US.UTF-8` so tmux can
display Unicode characters even when SSH starts in the C locale.
After activating an update, open a new fish shell and reload an existing tmux
server with `tmux source-file ~/.config/tmux/tmux.conf`.

### WSL2

Install NixOS on WSL2 following [NixOS-WSL](https://nix-community.github.io/NixOS-WSL/).

Add to `%USERPROFILE%\.wslconfig` on Windows:

```txt
[wsl2]
memory=16GB
swap=16GB
networkingMode=mirrored
```

Bootstrap the configuration:

```bash
nix-shell -p wget --run "wget https://github.com/amano-takahisa/nixos-config/archive/main.zip"
nix-shell -p unzip --run "unzip main.zip"
cd nixos-config-main
nix-shell -p git
./rebuild.sh wsl switch
```

After re-login, restore `~/.ssh` from backup and clone properly:

```bash
nix-shell -p git ghq --run 'ghq get git@github.com:amano-takahisa/nixos-config.git'
```

From the cloned repository, rebuild NixOS and apply the user profile.
Restore the user age key as described in [Restore after Reinstall](#restore-after-reinstall).

```bash
./rebuild.sh wsl switch &&
  ./home-rebuild.sh takahisa@wsl switch
```

### Native NixOS

Use the NixOS installer and follow its guide.

#### First setup on `tw`

After the graphical installation, log in as `takahisa` and open Konsole. The
repository already contains the `tw` host configuration. If you repartitioned
or reinstalled, check the filesystem UUIDs and mount points against the new
`/etc/nixos/hardware-configuration.nix` before using the checked-in configuration.

1. Create a dedicated GitHub SSH key on `tw`. Accept the default filename if it
   is available.

   ```bash
   ssh-keygen -t ed25519 -C "takahisa@tw"
   cat ~/.ssh/id_ed25519.pub
   ```

   Register the displayed public key as an authentication key in [GitHub SSH
   settings](https://github.com/settings/keys), then test the connection.

   ```bash
   ssh -T git@github.com
   ```

   On first connection, compare the server fingerprint with [GitHub's published
   fingerprints](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints)
   before accepting it. GitHub should greet you by your account name.

2. Enable flakes for this shell and open a temporary Bash with ghq and Git.

   ```bash
   export NIX_CONFIG='extra-experimental-features = nix-command flakes'
   nix shell nixpkgs#ghq nixpkgs#git -c bash
   ```

   In that shell, clone the repository and build the configuration.

   ```bash
   GHQ_ROOT="$HOME/ghq/personal" ghq get git@github.com:amano-takahisa/nixos-config.git
   cd ~/ghq/personal/github.com/amano-takahisa/nixos-config
   ./rebuild.sh tw build
   ```

3. Restore the existing [user age key](#restore-after-reinstall) to
   `~/.config/sops/age/keys.txt`. Install a root-owned copy for the system
   sops-nix module, then test the NixOS configuration and activate Home Manager
   from the same shell.

   ```bash
   sudo install -Dm600 -o root -g root "$HOME/.config/sops/age/keys.txt" /var/lib/sops-nix/key.txt
   ./rebuild.sh tw test && ./home-rebuild.sh takahisa@tw switch
   ```

   If activation reports `Existing file` for `~/.config/user-dirs.dirs`, move
   that file to a unique backup directory and retry Home Manager.

   ```bash
   backup_dir=$(mktemp -d "$HOME/.config/hm-backup.XXXXXX") &&
     mv -- "$HOME/.config/user-dirs.dirs" "$backup_dir/" &&
     ./home-rebuild.sh takahisa@tw switch
   ```

4. After Home Manager activates successfully, check `nvim --version` in a new
   Konsole. To make the new configuration the boot default, run this from the
   repository root.

   ```bash
   NIX_CONFIG='extra-experimental-features = nix-command flakes' ./rebuild.sh tw switch &&
     sudo reboot
   ```

   After logging in again, verify the hostname, Nixvim, and user secrets.

   ```bash
   hostname
   nvim --version
   systemctl --user status sops-nix.service --no-pager
   ```

#### Connect from `msi` to `tw` with RDP

The `msi` system configuration installs Remmina as the RDP client. Plasma 6
includes the KRDP server, and the `tw` configuration allows incoming RDP
connections on TCP port 3389 over Tailscale.

After applying the system configuration, log in to Plasma Wayland on `tw`.
Open **System Settings → Security & Privacy → Remote Desktop**, configure
the RDP credentials, and enable the server. In Remmina on `msi`, select **RDP**
and connect to the Tailscale address of `tw` on port 3389. Keep the Plasma
session logged in while using KRDP. See the [KRDP documentation](https://github.com/KDE/krdp#getting-started).

#### Post-installation

Steps 1–3 apply when adding a native host without a checked-in configuration.

1. Generate hardware configuration:

   ```bash
   sudo nixos-generate-config --dir hosts/HOST_NAME/
   ```

2. Update timezone/locale in `hosts/HOST_NAME/configuration.nix`.

3. Configure the user age key as described in [Secret Management](#secret-management-sops-nix),
   then apply the system and user profiles:

   ```bash
   ./rebuild.sh HOST_NAME switch &&
     ./home-rebuild.sh takahisa@HOST_NAME switch
   ```

4. **Disable 5 GHz Wi-Fi** (if authentication fails repeatedly):

   ```bash
   nix-shell -p networkmanagerapplet --run nm-connection-editor
   ```

   Select Band B/G (2.4 GHz) for your Wi-Fi connection.

5. **Japanese input (Fcitx 5 / Mozc on `msi` and `tw`)**

   NixOS installs Fcitx 5 and Mozc, and Home Manager selects Fcitx 5 as
   Plasma's Wayland input method. After applying both profiles, log out and
   back in. If your Fcitx profile does not already list Mozc, add it under
   System Settings > Input Method > Add Input Method.

6. **Caps Lock as Ctrl**:

   System Settings > Keyboard > Key Bindings > Configure keyboard options > Ctrl position > Caps Lock as Ctrl

7. **Login to services**:

   ```bash
   # GitHub CLI
   gh auth login -p ssh -h github.com -w
   ssh -T git@github.com

   # Neovim Copilot
   # :Copilot auth

   # Docker (rootless, on msi)
   systemctl --user enable --now docker
   docker run hello-world
   ```

8. **Clone repositories**:

   ```bash
   gh repo list "amano-takahisa" --limit 1000 --json sshUrl \
     | jq -r '.[].sshUrl' \
     | xargs -n1 ghq get --shallow
   ```

#### Install Orca on Plasma (`msi` and `tw`)

Home Manager adds the Orca launcher and runs it through `appimage-run`. Download the Linux x64 AppImage
(`orca-linux.AppImage`) from the [official Orca releases](https://github.com/stablyai/orca/releases/latest).

If you saved it to `~/Downloads`, run this as your regular user. The command
creates the destination directory and sets executable permissions.

```bash
install -Dm755 "$HOME/Downloads/orca-linux.appimage" \
  "$HOME/Applications/orca/orca-linux.appimage"
```

After activating Home Manager, launch **Orca** from the Plasma application menu.

## Package Management

### nixpkgs

```bash
nix flake update
```

### llm-agents.nix

LLM agents (Claude Code, etc.) are provided by [llm-agents.nix](https://github.com/numtide/llm-agents.nix) with daily updates and pre-built binaries.

```bash
nix flake update llm-agents
```

### oh-my-pi (omp)

[oh-my-pi](https://github.com/can1357/oh-my-pi) (`omp`) is installed on the msi
host from nixpkgs (`pkgs.omp`) to use its binary cache when available, accepting
a potentially older version. The pinned `oh-my-pi` flake input provides only
the home-manager module (`modules/home-manager/ai/oh-my-pi/default.nix`).
Declarative settings go in `programs.omp.settings`.

```bash
nix flake update nixpkgs # Update the installed omp package
nix flake update oh-my-pi # Update only the settings module
```

### fetchFromGitHub packages

Hashes need to be updated manually when bumping a pinned `rev`/`version`. Two
patterns are used in this repo:

- **Tagged releases** — e.g. `gwq`
  (`modules/home-manager/vcs/gwq/default.nix`):
  - `version` is the upstream release version (e.g. `"0.1.1"`).
  - `rev` is derived from it: `rev = "v${version}"`.
  - `hash` is the sha256 of the GitHub source tarball at that `rev`.
  - `vendorHash` (Go modules only, via `buildGoModule`) is the sha256 of the
    vendored Go module dependencies. It changes independently of `hash`
    whenever upstream's `go.mod`/`go.sum` changes, so it must be bumped
    separately.

- **Rolling/unstable pins** — e.g. `mplus-outline-fonts-latest`
  (`modules/system/ui/fonts.nix`):
  - `rev` is a specific commit SHA (there's no release tag being tracked).
  - `version` is `"unstable-YYYY-MM-DD"`, set to the commit date of `rev`
    (not the date of the bump), so it's clear at a glance which upstream
    state is pinned.
  - There is no `vendorHash` since it's a plain `stdenvNoCC.mkDerivation`,
    not a Go build.

Don't trust `nix-prefetch-git`'s hash blindly: it hashes a plain `git clone`, while
`fetchFromGitHub` hashes a GitHub tarball, and the two don't always agree (they can
also just go stale between nixpkgs releases). Verify with a real build using the
`fakeHash` trick instead:

1. Bump `rev`/`version` in the package's `default.nix` (for a tagged release,
   bump `version` and let `rev` follow; for a rolling pin, bump `rev` to the
   new commit SHA and set `version` to that commit's date), and temporarily
   set `hash = pkgs.lib.fakeHash;` (also `vendorHash = pkgs.lib.fakeHash;` for
   `buildGoModule` packages like `gwq`).
2. Build the affected configuration. Use `./rebuild.sh HOST_NAME build` for
   NixOS packages and `./home-rebuild.sh takahisa@HOST_NAME build` for Home Manager
   packages such as `gwq`.

   Or test the derivation in isolation, e.g. for `gwq`:

   ```bash
   nix-build --no-out-link -E '
   with import <nixpkgs> {};
   buildGoModule rec {
     pname = "gwq";
     version = "0.1.1";
     src = fetchFromGitHub {
       owner = "d-kuro";
       repo = "gwq";
       rev = "v${version}";
       hash = lib.fakeHash;
     };
     vendorHash = lib.fakeHash;
     doCheck = false;
   }
   '
   ```

3. Nix fails with `error: hash mismatch ... got: sha256-...` - copy that value into
   `hash`, then rebuild. If `vendorHash` also needs updating, the next build fails
   the same way for it; repeat once more.
4. Confirm the final build succeeds before committing.

## Secret Management (sops-nix)

Secrets are encrypted with [age](https://github.com/FiloSottile/age) via [sops-nix](https://github.com/Mic92/sops-nix). System secrets are decrypted using SSH host keys; user secrets use an age key file.

| Type   | Decryption Key                                 | Runtime Path                        |
| ------ | ---------------------------------------------- | ----------------------------------- |
| System | SSH host key (`/etc/ssh/ssh_host_ed25519_key`) | `/run/secrets/<name>`               |
| User   | Age key (`~/.config/sops/age/keys.txt`)        | `~/.config/sops-nix/secrets/<name>` |

### New Host Setup

For hosts that use system secrets, prepare a decryption key using the steps
below. For the current `tw` configuration, follow [First setup on `tw`](#first-setup-on-tw)
and restore the user key.

1. Build the system to generate SSH host keys:

   ```bash
   ./rebuild.sh HOST_NAME switch
   ```

2. Get the host's age public key:

   ```bash
   nix-shell -p ssh-to-age --run 'cat /etc/ssh/ssh_host_ed25519_key.pub | ssh-to-age'
   ```

3. Add the key to `.sops.yaml` under `keys` and uncomment the host anchor in `creation_rules`.

4. Re-encrypt secrets with the new key:

   ```bash
   nix-shell -p sops --run 'sops updatekeys secrets/example.yaml'
   nix-shell -p sops --run 'sops updatekeys secrets/user/takahisa.yaml'
   ```

5. Install the age secret key for editing:

   ```bash
   mkdir -p ~/.config/sops/age
   nvim ~/.config/sops/age/keys.txt   # paste AGE-SECRET-KEY-... from password manager
   chmod 600 ~/.config/sops/age/keys.txt
   ```

6. (Optional) Install system-level fallback key:

   ```bash
   sudo mkdir -p /var/lib/sops-nix
   sudo cp ~/.config/sops/age/keys.txt /var/lib/sops-nix/key.txt
   sudo chmod 600 /var/lib/sops-nix/key.txt
   ```

### Restore after Reinstall

On NixOS, restore the user age key for standalone Home Manager. On `tw` and
other hosts that use the root-owned age key for system secrets, restore that
copy as well. Restore SSH host keys on hosts that use them to decrypt system
secrets.

```bash
# Restore the SSH host key if this host uses it to decrypt system secrets
sudo install -m600 -o root -g root /path/to/backup/ssh_host_ed25519_key /etc/ssh/ssh_host_ed25519_key
sudo install -m644 -o root -g root /path/to/backup/ssh_host_ed25519_key.pub /etc/ssh/ssh_host_ed25519_key.pub

# Restore age user key
install -m600 -D /path/to/backup/age-key.txt ~/.config/sops/age/keys.txt

# Restore the system age key on tw and other hosts that use this key
sudo install -Dm600 -o root -g root /path/to/backup/age-key.txt /var/lib/sops-nix/key.txt
```

Apply the NixOS system and Home Manager profiles as described in [Quick Start](#quick-start).

### Editing Secrets

```bash
# Edit system secrets
nix-shell -p sops --run 'sops secrets/example.yaml'

# Edit user secrets
nix-shell -p sops --run 'sops secrets/user/takahisa.yaml'

# Create and encrypt a new secret file
echo 'my_secret: "secret-value"' > secrets/new-secret.yaml
nix-shell -p sops --run 'sops --encrypt --in-place secrets/new-secret.yaml'
```

Add system secrets in `modules/system/sops/default.nix`:

```nix
{
  sops.defaultSopsFile = ../../../secrets/example.yaml;
  sops.secrets.my_secret = { };
  sops.secrets.db_password = {
    owner = "postgres";
    mode = "0400";
  };
}
```

### User Secrets (Home-Manager)

Add user secrets in `modules/home-manager/common/default.nix`:

```nix
{
  sops.secrets.my_secret = { };
  sops.secrets.api_key = {
    path = "${config.home.homeDirectory}/.config/myapp/api_key";
  };
}
```

After activating the profile you use, check the user secret service and links:

```bash
ls -la ~/.config/sops-nix/secrets/
systemctl --user status sops-nix.service
```

## Waydroid (Android Container)

Android container for msi host. Supports location services (geoclue2), clipboard sharing (wl-clipboard), and ARM translation for x86_64.

### Setup

Initialize with Google Apps:

```bash
sudo waydroid init -s GAPPS -f
```

Install ARM translation layer for ARM apps (e.g. Kindle) on x86_64:

```bash
git clone https://github.com/casualsnek/waydroid_script
cd waydroid_script
python3 -m venv venv
venv/bin/pip install -r requirements.txt
sudo venv/bin/python3 main.py
```

Verify ARM support:

```bash
sudo waydroid shell getprop ro.product.cpu.abilist
# Expected: x86_64,x86,arm64-v8a,armeabi-v7a,armeabi
```

For Google Play certification errors, see [FAQ](https://docs.waydro.id/faq/google-play-certification):

```bash
sudo waydroid shell -- sh -c "sqlite3 /data/data/*/*/gservices.db 'select * from main where name = \"android_id\";'"
```

Register the ID at <https://www.google.com/android/uncertified>, then restart:

```bash
waydroid session stop
```

### Usage

```bash
# Start
sudo systemctl start waydroid-container
waydroid session start
waydroid show-full-ui

# Launch a specific app
waydroid app launch <package-name>

# List / install apps
waydroid app list
waydroid app install /path/to/app.apk

# Stop
waydroid session stop
sudo systemctl stop waydroid-container

# Enable autostart
sudo systemctl enable waydroid-container
```

### Upgrading

```bash
sudo waydroid upgrade        # upgrade system images
sudo waydroid upgrade -o     # force reinstall
```

### Troubleshooting

```bash
# Check status
sudo systemctl status waydroid-container
waydroid status

# View logs
waydroid log
sudo journalctl -u waydroid-container

# Full reset (removes all data)
waydroid session stop
sudo systemctl stop waydroid-container
sudo rm -rf /var/lib/waydroid /home/.waydroid ~/waydroid
sudo waydroid init -s GAPPS -f
```

## OpenVPN (msi)

OpenVPN client for msi host. DNS is automatically updated on connect/disconnect via `updateResolvConf`.

### Setup

Place your `.ovpn` file:

```bash
sudo cp your-client.ovpn /etc/openvpn/client.ovpn
sudo chmod 600 /etc/openvpn/client.ovpn
```

### Usage

```bash
# Start
sudo systemctl start openvpn-client

# Stop
sudo systemctl stop openvpn-client

# Check status / logs
sudo systemctl status openvpn-client
sudo journalctl -u openvpn-client
```

## Immich (tw)

Immich runs on `tw` with its media library on the NAS at
`/mnt/nas/share/immich`. PostgreSQL and Redis stay on the local NVMe, and Immich
listens only on `127.0.0.1:2283`. Tailscale Serve exposes it over HTTPS at
`https://tw.tailef5943.ts.net` to devices in the tailnet; no public ports are
opened. Use that URL on `tw` and on the Android phone while Tailscale is
connected.

### Prepare the NAS directory

The media directory is not managed by `tmpfiles` because the NFS export squashes
root. Create it once on the NAS, group-writable by `users` (the `immich` service
user is a member of that group):

```bash
mkdir -p /mnt/nas/share/immich
chgrp users /mnt/nas/share/immich
chmod 2770 /mnt/nas/share/immich
```

### Apply and first login

```bash
./rebuild.sh tw switch
```

Open `https://tw.tailef5943.ts.net` and create the administrator account on the
first visit. In **Administration → Settings**, set the external domain to
`https://tw.tailef5943.ts.net` so shared links use the Tailscale address. In the
Android app, sign in with the same URL while Tailscale is connected.

If the NAS is unavailable at boot, `immich-start-retry.service` retries
startup every minute until Immich starts successfully. The NAS mount remains
mandatory. A later manual stop stays in effect. To retry immediately:

```bash
sudo systemctl start immich-server.service
```

### GPU acceleration

The native Immich server sends machine-learning requests to
`http://127.0.0.1:3003`. Podman runs the official
`ghcr.io/immich-app/immich-machine-learning:v<server-version>-cuda` image
with NVIDIA CDI access to the RTX 5060 Ti. The image tag follows the Nixpkgs
Immich version. This avoids compiling CUDA-enabled ONNX Runtime locally.
Rootless Docker remains available for development.

The first start needs network access to pull the image and download models.
Podman stores models in the `immich-model-cache` volume mounted at `/cache`.
The container has no NAS mount. After switching, check the service and GPU
access, then trigger a smart search job and look for `CUDAExecutionProvider`
in the logs.

```bash
systemctl status podman-immich-machine-learning.service
sudo podman exec immich-machine-learning nvidia-smi
sudo podman logs --tail 100 immich-machine-learning
```

For video transcoding, enable NVIDIA NVENC under **Administration → Settings
→ Video Transcoding**. The native server retains direct GPU access.

### Migrate from Google Photos

Use [immich-go](https://github.com/simulot/immich-go) with a Google Photos
Takeout archive.

1. At <https://takeout.google.com>, select only **Google Photos**, choose `.zip`
   and a 50 GB archive size, and download the archives. Save them on the NAS,
   for example in `/mnt/nas/share/immich-import/`, so they do not fill the local
   NVMe.
2. In Immich, open **Account Settings → API Keys** and create a key for the
   administrator account.
3. From the repository on `tw`, run a dry run first, then the real import:

```bash
export IMMICH_API_KEY='...'
nix shell --inputs-from . nixpkgs#immich-go -c immich-go upload \
  from-google-photos \
  --server http://127.0.0.1:2283 \
  --api-key "$IMMICH_API_KEY" \
  --admin-api-key "$IMMICH_API_KEY" \
  --dry-run \
  /mnt/nas/share/immich-import/takeout-*.zip
```

Remove `--dry-run` once the report looks right. immich-go keeps Takeout
metadata, restores albums, and skips assets already on the server, so
re-running is safe. Review the final summary and Immich's job queue afterwards.

The existing photo archive at `/mnt/nas/share/photo` is not imported
automatically; add it as an external library from **Administration → External
Libraries** if it should also be browsable in Immich. Immich's server has
read-only access to this archive, so the original files cannot be modified or
deleted through Immich.

## TODO

- <https://github.com/rickhowe/spotdiff.vim>
