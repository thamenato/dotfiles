# modules/home/hosts/thales-nuc-minisforum/default.nix
{self, ...}: {
  flake.homeModules."hosts/thales-nuc-minisforum" = {backgrounds, ...}: let
    wallpaper = "${backgrounds."wallhaven-kxo38d_5120x1440.png"}";
  in {
    imports = [
      self.homeModules."profiles/ubuntu-workstation"
    ];

    programs = {
      niri.settings.outputs."DP-1" = {
        # single monitor -- no mode set, so niri uses the preferred one
        position = {
          x = 0;
          y = 0;
        };
      };

      noctalia.settings.wallpaper = {
        default.path = wallpaper;
        monitors."DP-1".path = wallpaper;
      };
    };
  };
}
