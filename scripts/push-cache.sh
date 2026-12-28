#!/usr/bin/env bash
# Build the packages no public cache serves (see modules/cache.nix) and upload
# them to ncps, so the other machines substitute them.
# Usage: push-cache.sh
set -euo pipefail

cd "$(dirname "$0")/.."

cache="https://nix-cache.cthyllaxy.xyz"
key="$HOME/.config/nix/ncps-upload.sec"

if [ ! -f "$key" ]; then
    echo "no upload key at $key. Create one, then trust it in ncps:"
    echo "  mkdir -p ~/.config/nix"
    echo "  (umask 077; nix key generate-secret --key-name \"\$(hostname)-ncps-upload-1\" > $key)"
    echo "  nix key convert-secret-to-public < $key   # -> --cache-trusted-upload-key=<this>"
    exit 1
fi

echo ">>> building .#cache-push"
root=$(nix build --no-link --print-out-paths .#cache-push)

# The packages themselves; the link farm stays local.
paths=$(nix-store --query --references "$root")
echo "$paths"

# Upload only the closure paths cache.nixos.org lacks: ncps proxies that
# upstream already, and clients substitute each path on its own, so
# re-uploading glibc, gtk, ... just burns time. --no-recursive keeps
# nix copy from dragging the upstream closure back in.
echo ">>> finding paths cache.nixos.org doesn't serve"
# shellcheck disable=SC2086
missing=$(nix-store --query --requisites $paths \
    | xargs -P32 -I{} sh -c 'h=$(basename {} | cut -d- -f1)
        [ "$(curl -s -o /dev/null -w "%{http_code}" https://cache.nixos.org/$h.narinfo)" = 200 ] || echo {}')
echo "$(echo "$missing" | wc -l) paths, $(nix path-info --json-format 1 --json $missing | jq '[.[].narSize]|add/1e9*100|round/100') GB"

# nix copy refuses a path whose direct references aren't in the destination,
# and /upload answers only for what ncps has stored, never its upstreams.
# Asking the normal endpoint first makes ncps pull and store them.
echo ">>> having ncps fetch the upstream references"
# shellcheck disable=SC2086
nix-store --query --references $missing | sort -u \
    | { grep -vxF "$missing" || true; } \
    | xargs -r -P16 -I{} sh -c 'h=$(basename {} | cut -d- -f1)
        curl -sSf --retry 3 -o /dev/null "$1/$h.narinfo" || { echo "ncps cannot serve {}" >&2; exit 1; }' _ "$cache"

# ncps only accepts uploads carrying our key. zstd instead of nix copy's
# default single-threaded xz, which dominated the upload time.
echo ">>> signing and uploading to $cache"
# shellcheck disable=SC2086
nix store sign --key-file "$key" $missing
# Negative TTL 0: don't trust "not there" answers cached by an earlier run.
# shellcheck disable=SC2086
nix copy --no-recursive --narinfo-cache-negative-ttl 0 --to "$cache/upload?compression=zstd" $missing
echo ">>> done"
