#!/usr/bin/env bash
# Scaffold a new Ubuntu host module (imports profiles/ubuntu-workstation).
# Usage: new-host.sh HOSTNAME
set -euo pipefail

cd "$(dirname "$0")/.."

hostname=${1:?missing HOSTNAME}

dst="modules/home/hosts/$hostname"
cfg="modules/home/default.nix"

if [ -d "$dst" ]; then
    echo "$dst already exists -- nothing to do"
    exit 1
fi

echo ">>> writing $dst/default.nix"
mkdir -p "$dst"
sed "s/@HOSTNAME@/$hostname/g" > "$dst/default.nix" <<'EOF'
# modules/home/hosts/@HOSTNAME@/default.nix
{self, ...}: {
  flake.homeModules."hosts/@HOSTNAME@" = {backgrounds, ...}: let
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

if grep -q "\"\${username}@$hostname\"" "$cfg"; then
    echo ">>> $cfg already lists $hostname, leaving it alone"
else
    echo ">>> registering $hostname in flake.homeConfigurations"
    entry="    \"\${username}@$hostname\" = mkHome \"$hostname\";"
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
echo ">>> scaffolded $hostname"
echo
echo "Before switching, set the real outputs and wallpaper in $dst/default.nix"
echo "(see hosts/glyd-24ba7c/monitors.nix for a multi-monitor + kanshi example)."
echo
echo "Then verify and switch:"
echo "  nix eval .#homeConfigurations --apply builtins.attrNames"
echo "  nh home switch"
