#!/usr/bin/env bash
# Get the age key from Bitwarden.
# Usage: get-age-key-from-bw.sh
set -e

mkdir -p $HOME/.config/sops/age
bw get attachment keys.txt  --itemid "2da195b6-61cb-4ecb-a455-b1e5018476a2" --output "$HOME/.config/sops/age/keys.txt"
