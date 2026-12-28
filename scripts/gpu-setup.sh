#!/usr/bin/env bash
# Set up / refresh GPU drivers on non-NixOS hosts (targets.genericLinux.gpu).
# Usage: gpu-setup.sh HOST USER
set -e

cd "$(dirname "$0")/.."

host=${1:?missing HOST}
user=${2:?missing USER}

setup="$HOME/.nix-profile/bin/non-nixos-gpu-setup"
if [ ! -x "$setup" ]; then
    echo "non-nixos-gpu-setup not found — is targets.genericLinux.gpu enabled for $user@$host?"
    exit 1
fi

new=$(nix eval --raw ".#homeConfigurations.\"$user@$host\".config.targets.genericLinux.gpu.drivers")
current=$(readlink /run/opengl-driver || true)

if [ "$current" = "$new" ]; then
    echo "GPU drivers already up to date ($new)"
    exit 0
fi

echo "GPU drivers stale or missing:"
echo "  current: ${current:-<none>}"
echo "  new:     $new"
echo "Running: sudo $setup"
sudo "$setup"
