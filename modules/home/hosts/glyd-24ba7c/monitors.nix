# modules/home/hosts/glyd-24ba7c/monitors.nix
# Everything tied to this host's physical outputs: niri layout, kanshi
# hotplug profiles, per-output wallpaper and lock-screen login boxes.
{...}: {
  flake.homeModules."hosts/glyd-24ba7c/monitors" = {backgrounds, ...}: {
    programs.niri.settings.outputs = {
      "DP-3" = {
        # samsung (main, right of the laptop)
        mode = {
          width = 5120;
          height = 1440;
          refresh = 143.987;
        };
        position = {
          # laptop's logical width: 2560 / 1.6
          x = 1600;
          y = 0;
        };
      };
      "eDP-1" = {
        # laptop (left)
        mode = {
          width = 2560;
          height = 1600;
          refresh = 90.0;
        };
        scale = 1.6;
        position = {
          x = 0;
          y = 0;
        };
      };
      #"DP-2" = {
      #  # portable (right)
      #  mode = {
      #    width = 1920;
      #    height = 1080;
      #    refresh = 60.000;
      #  };
      #  position = {
      #    x = 1920 * 2;
      #    y = 0;
      #  };
      #};
    };

    # Handles DP-3 appearing after niri starts (5120x1440@144Hz link negotiation
    # can race with compositor startup). Kanshi listens for hotplug events and
    # re-applies the correct layout whenever an output comes or goes.
    services.kanshi = {
      enable = true;
      systemdTarget = "graphical-session.target";
      settings = [
        {
          profile.name = "dual";
          profile.outputs = [
            {
              criteria = "Samsung Electric Company Odyssey G91SD HNTYC00800";
              mode = "5120x1440@143.987";
              position = "1600,0";
            }
            {
              # Laptop on the left; 2560x1600 at scale 1.6 -> 1600x1000 logical.
              criteria = "eDP-1";
              mode = "2560x1600@90.000";
              position = "0,0";
              scale = 1.6;
            }
          ];
        }
        {
          # ThinkPad P14s Gen 6 panel: AUO B145QAN01.K, 2560x1600@90, scale 1.6 -> 1600x1000 logical.
          # Portable display on DP-3, laptop on the left.
          # Must stay after "dual" (Samsung is also DP-3).
          profile.name = "portable";
          profile.outputs = [
            {
              criteria = "eDP-1";
              mode = "2560x1600@90";
              position = "0,0";
              scale = 1.6;
            }
            {
              criteria = "DP-3";
              mode = "1920x1080@60.000";
              position = "1600,0";
            }
          ];
        }
        {
          profile.name = "laptop";
          profile.outputs = [
            {
              criteria = "eDP-1";
              mode = "2560x1600@90";
              position = "0,0";
              scale = 1.6;
            }
          ];
        }
        {
          profile.name = "external";
          profile.outputs = [
            {
              criteria = "Samsung Electric Company Odyssey G91SD HNTYC00800";
              mode = "5120x1440@143.987";
              position = "0,0";
            }
          ];
        }
      ];
    };

    programs.noctalia.settings = {
      wallpaper = {
        default.path = "${backgrounds."wallhaven-rrvygj_5120x1440.png"}";
        monitors = {
          "DP-3".path = "${backgrounds."wallhaven-rrvygj_5120x1440.png"}";
          "eDP-1".path = "${backgrounds."wallhaven-kxo38d_1920x1080.png"}";
        };
      };

      # Login-box geometry is per-output, so it belongs to the host rather
      # than the shared noctalia config.
      lockscreen_widgets = {
        widget_order = [
          "lockscreen-login-box@DP-3"
          "lockscreen-login-box@eDP-1"
        ];
        widget = {
          "lockscreen-login-box@DP-3" = {
            box_height = 0.0;
            box_width = 0.0;
            cx = 2560.0;
            cy = 1317.0;
            output = "DP-3";
            rotation = 0.0;
            type = "login_box";
          };
          "lockscreen-login-box@eDP-1" = {
            box_height = 0.0;
            box_width = 0.0;
            cx = 800.0;
            cy = 877.0;
            output = "eDP-1";
            rotation = 0.0;
            type = "login_box";
          };
        };
      };
    };
  };
}
