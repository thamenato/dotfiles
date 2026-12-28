_default:
    @just --list

# Get Age key from Bitwarden
get-age-key-from-bw:
    @./scripts/get-age-key-from-bw.sh

# Get Firefox Extension Id
get-firefox-ext-id link:
    @./scripts/get-firefox-ext-id.sh {{ quote(link) }}

# Set up / refresh GPU drivers on non-NixOS hosts (targets.genericLinux.gpu)
gpu-setup host=`hostname` user=`whoami`:
    @./scripts/gpu-setup.sh {{ quote(host) }} {{ quote(user) }}

# Build the packages no public cache serves (see modules/cache.nix) and upload
# them to ncps, so the other machines substitute them. Run after `nix flake update`.
push-cache:
    @./scripts/push-cache.sh

# Evaluate every host (and its assertions) without building or switching.
# `nix flake check` already evaluates each homeConfigurations entry's
# activation package ("build skipped"), so no extra checks.* outputs are needed.
check:
    nix flake check

# Read-only health check of a non-NixOS host (never fixes, never prompts for sudo)
doctor:
    ./scripts/ubuntu-bootstrap.sh doctor

# Scaffold a new Ubuntu host module (imports profiles/ubuntu-workstation)
new-host HOSTNAME=`hostname`:
    @./scripts/new-host.sh {{ quote(HOSTNAME) }}
