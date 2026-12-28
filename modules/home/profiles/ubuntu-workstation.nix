# modules/home/profiles/ubuntu-workstation.nix
# Turns a host into an Ubuntu host (see GLOSSARY.md): everything a non-NixOS
# niri + noctalia workstation needs, so the host module only carries what is
# specific to that machine (monitors, wallpapers, hardware quirks).
{self, ...}: {
  flake.homeModules."profiles/ubuntu-workstation" = {
    config,
    inputs,
    lib,
    pkgs,
    ...
  }: let
    # Build noctalia with "noctalia" as its PAM service instead of "login".
    # On Ubuntu (non-NixOS), nix's libpam can't parse /etc/pam.d/login (@include syntax),
    # so we point it at /etc/pam.d/noctalia which uses absolute paths to system modules.
    patchedNoctalia = inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs (old: {
      mesonFlags = (old.mesonFlags or []) ++ [(lib.mesonOption "pam_service" "noctalia")];
    });

    # extensions: https://github.com/0xc000022070/zen-browser-flake?tab=readme-ov-file#extensions
    mkExtensionSettings = builtins.mapAttrs (_: pluginId: {
      install_url = "https://addons.mozilla.org/firefox/downloads/latest/${pluginId}/latest.xpi";
      installation_mode = "force_installed";
    });
  in {
    imports = [
      self.homeModules."wayland/niri"
    ];

    config = lib.mkMerge [
      # -------------------------------------------------------------------
      # Platform: what makes a non-NixOS Ubuntu machine work at all
      # -------------------------------------------------------------------
      {
        targets.genericLinux = {
          enable = true;
          gpu.enable = true;
        };

        home.sessionVariables.BROWSER = "zen-beta";

        # Shadows /etc/xdg/systemd/user/niri.service, which starts a hand-installed /usr/bin/niri.
        # X-SwitchMethod=keep-old: without it, sd-switch restarts niri whenever the unit changes
        # (every niri bump), killing the session and leaving an orphaned niri.service behind
        # that makes the next niri-session login fail with "A niri session is already running".
        xdg.configFile."systemd/user/niri.service".source = pkgs.runCommand "niri.service" {} ''
          cat ${config.programs.niri.package}/share/systemd/user/niri.service > $out
          printf '\n[Unit]\nX-SwitchMethod=keep-old\n' >> $out
        '';

        # Substitute from our LAN ncps cache, so packages another machine pushed with
        # `just push-cache` aren't rebuilt/re-downloaded here. Honored because the
        # Determinate installer puts us in trusted-users. connect-timeout keeps
        # off-LAN builds from stalling on the unreachable cache.
        xdg.configFile."nix/nix.conf".text = ''
          extra-substituters = https://nix-cache.cthyllaxy.xyz
          extra-trusted-public-keys = nix-cache.cthyllaxy.xyz:JIJkt6Drj50OAeIy/5XTbV0AP1d38IAanVkxjvTBTzY=
          connect-timeout = 5
        '';

        services = {
          gnome-keyring = {
            enable = true;
            components = ["secrets"];
          };
          polkit-gnome.enable = true;
        };

        programs = {
          noctalia.package = lib.mkForce patchedNoctalia;
          go.enable = lib.mkForce false;
          ncspot.package = pkgs.emptyDirectory;
          obs-studio.enable = true;

          # Daily `nh clean user` via a home-manager systemd user timer
          # (nh-clean.service + nh-clean.timer, Persistent=true so missed runs catch up).
          # NixOS hosts clean through their system config instead.
          nh.clean = {
            enable = true;
            dates = "daily";
            extraArgs = ["--keep" "5" "--keep-since" "7d"];
          };
        };

        home.packages = lib.mkAfter (with pkgs; [
          # TODO: back to plain `image-roll` once it builds with rust >= 1.100, which
          # no longer infers `()` as the return type of these calls in ashpd 0.3.
          (image-roll.overrideAttrs (old: {
            postPatch =
              (old.postPatch or "")
              + ''
                sed -i -E 's/^( +)call_method\((self\.inner\(\), "Uninstall".*)?$/\1call_method::<(), _>(\2/' \
                  "$cargoDepsCopy"/source-registry-0/ashpd-0.3.*/src/desktop/dynamic_launcher.rs
              '';
          }))
          pwvucontrol
          satty
          signal-desktop
          slurp
          spotify
          thunar
          uv
          xwayland-satellite
        ]);
      }

      # -------------------------------------------------------------------
      # Work: 1Password, Slack/Zoom, signing key, Zen Work space.
      # Every Ubuntu host is a work machine today; split this section into
      # its own profile once that stops being true.
      # -------------------------------------------------------------------
      {
        home.packages = lib.mkAfter (with pkgs; [
          _1password-cli
          _1password-gui
          slack
          zoom-us
        ]);

        programs.niri.settings.spawn-at-startup = lib.mkAfter [
          {argv = ["1password"];}
          {argv = ["slack"];}
        ];

        programs.git = {
          settings.gpg.ssh.program = "op-ssh-sign";
          signing.key = lib.mkForce "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIB5BLR7Qc8IUUyRbdUY4YYKQOI8/vXaVaMkFKyUpBduP";
        };

        programs.zen-browser = {
          policies.ExtensionSettings = mkExtensionSettings {
            "null" = "1password-x-password-manager";
          };

          profiles."default" = {
            containersForce = true;
            containers."Work" = {
              color = "green";
              icon = "briefcase";
              id = 2;
            };
            spacesForce = true;
            spaces."Work" = {
              container = config.programs.zen-browser.profiles."default".containers."Work".id;
              position = 2000;
              theme = {
                type = "gradient";
                colors = [
                  {
                    red = 121;
                    green = 57;
                    blue = 137;
                    algorithm = "floating";
                  }
                  {
                    red = 74;
                    green = 165;
                    blue = 144;
                    algorithm = "complementary";
                  }
                ];
                opacity = 0.4;
                texture = 0.5;
              };
            };
          };
        };
      }
    ];
  };
}
