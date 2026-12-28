_default:
    @just --list

# New install on a remote machine
remote-install HOSTNAME USER IP:
    #!/usr/bin/env bash
    set -e

    temp=$(mktemp -d)

    cleanup() {
        rm -rf "$temp"
    }
    trap cleanup EXIT

    install -d -m755 "$temp/sops/age"
    cp {{ home_dir() }}/.config/sops/age/keys.txt "$temp/sops/age/keys.txt"
    chmod 600 "$temp/sops/age/keys.txt"

    nix run github:nix-community/nixos-anywhere -- --flake ".#{{ HOSTNAME }}" \
        --generate-hardware-config nixos-generate-config ./hosts/{{ HOSTNAME }}/hardware-configuration.nix \
        --extra-files "$temp" \
        {{ USER }}@{{ IP }}

# Get Age key from Bitwarden
get-age-key-from-bw:
    mkdir -p {{ home_dir() }}/.config/sops/age
    bw get attachment keys.txt  --itemid "2da195b6-61cb-4ecb-a455-b1e5018476a2" --output "{{ home_dir() }}/.config/sops/age/keys.txt"

# Restore host SSH key that is stored in the repo
restore-ssh-key host=`hostname` user=`whoami` key="id_ed25519":
    #!/usr/bin/env bash
    set -e

    echo "Using host={{ host }} and user={{ user }}"
    filepath={{ home_dir() }}/.ssh/{{ key }}

    write_key() {
        install -d -m700 {{ home_dir() }}/.ssh
        sops decrypt secrets/sshKeys.yaml | yq '.{{ host }}.{{ user }}' -r > "$filepath"
        chmod 600 "$filepath"
        ssh-keygen -y -f "$filepath" > "$filepath.pub"
    }

    if [ ! -f $filepath ]; then
        echo "Decrypting SSH key to $filepath"
        write_key
        exit 0
    else
        echo "File exists!"
        printf "Overwrite file $filepath? (y/n): "
        read -r response
    fi

    if [ "$response" = "y" ]; then
        echo "Overwritting SSH key at $filepath"
        write_key
    else
        echo "Not doing anything"
    fi

# Get Firefox Extension Id
get-firefox-ext-id link:
    #!/usr/bin/env bash
    ext_name=$(
        echo "{{ link }}" \
         | sed -E 's|https://addons.mozilla.org/firefox/downloads/file/[0-9]+/([^/]+)-[^/]+\.xpi|\1|' \
         | tr '_' '-'
    )
    download=$(
        echo "$ext_name" \
         | awk '{print "https://addons.mozilla.org/firefox/downloads/latest/" $1 "/latest.xpi"}'
    )
    cd $(mktemp -d)
    wget "$download"
    unzip latest.xpi -d my-extension && cd my-extension
    ext_id=$(cat manifest.json | jq -r '.browser_specific_settings.gecko.id')
    echo "\"${ext_id}\" = \"${ext_name}\";"

# Set up / refresh GPU drivers on non-NixOS hosts (targets.genericLinux.gpu)
gpu-setup host=`hostname` user=`whoami`:
    #!/usr/bin/env bash
    set -e

    setup="{{ home_dir() }}/.nix-profile/bin/non-nixos-gpu-setup"
    if [ ! -x "$setup" ]; then
        echo "non-nixos-gpu-setup not found — is targets.genericLinux.gpu enabled for {{ user }}@{{ host }}?"
        exit 1
    fi

    new=$(nix eval --raw ".#homeConfigurations.\"{{ user }}@{{ host }}\".config.targets.genericLinux.gpu.drivers")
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

# Build the packages no public cache serves (see modules/cache.nix) and upload
# them to ncps, so the other machines substitute them. Run after `nix flake update`.
push-cache:
    #!/usr/bin/env bash
    set -euo pipefail

    cache="https://nix-cache.cthyllaxy.xyz"
    key="{{ home_dir() }}/.config/nix/ncps-upload.sec"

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
    #!/usr/bin/env bash
    set -euo pipefail

    dst="modules/home/hosts/{{ HOSTNAME }}"
    cfg="modules/home/default.nix"

    if [ -d "$dst" ]; then
        echo "$dst already exists -- nothing to do"
        exit 1
    fi

    echo ">>> writing $dst/default.nix"
    mkdir -p "$dst"
    cat > "$dst/default.nix" <<'EOF'
    # modules/home/hosts/{{ HOSTNAME }}/default.nix
    {self, ...}: {
      flake.homeModules."hosts/{{ HOSTNAME }}" = {backgrounds, ...}: let
        wallpaper = "${backgrounds."wallhaven-kxo38d_1920x1080.png"}";
      in {
        imports = [
          self.homeModules."profiles/ubuntu-workstation"
        ];

        programs = {
          # `niri msg outputs` lists connector names and modes.
          niri.settings.outputs."eDP-1" = {
            position = {
              x = 0;
              y = 0;
            };
          };

          noctalia.settings.wallpaper = {
            default.path = wallpaper;
            monitors."eDP-1".path = wallpaper;
          };
        };
      };
    }
    EOF

    if grep -q '"${username}@{{ HOSTNAME }}"' "$cfg"; then
        echo ">>> $cfg already lists {{ HOSTNAME }}, leaving it alone"
    else
        echo ">>> registering {{ HOSTNAME }} in flake.homeConfigurations"
        entry='    "${username}@{{ HOSTNAME }}" = mkHome "{{ HOSTNAME }}";'
        awk -v entry="$entry" '
            /flake\.homeConfigurations = \{/ { inblock = 1; print; next }
            inblock && index($0, "@") && !placed && $0 > entry {
                print entry
                placed = 1
            }
            inblock && $0 ~ /^[[:space:]]*\};/ && !placed {
                print entry
                placed = 1
            }
            /^[[:space:]]*\};/ { inblock = 0 }
            { print }
        ' "$cfg" > "$cfg.tmp"
        mv "$cfg.tmp" "$cfg"
    fi

    if command -v alejandra >/dev/null 2>&1; then
        alejandra --quiet "$dst" "$cfg" >/dev/null 2>&1 || true
    fi

    echo
    echo ">>> scaffolded {{ HOSTNAME }}"
    echo
    echo "Before switching, set the real outputs and wallpaper in $dst/default.nix"
    echo "(see hosts/glyd-24ba7c/monitors.nix for a multi-monitor + kanshi example)."
    echo
    echo "Then verify and switch:"
    echo "  nix eval .#homeConfigurations --apply builtins.attrNames"
    echo "  nh home switch"
