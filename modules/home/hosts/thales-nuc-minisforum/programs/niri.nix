# modules/home/hosts/thales-nuc-minisforum/programs/niri.nix
{...}: {
  flake.homeModules."hosts/thales-nuc-minisforum/programs/niri" = {...}: {
    programs.niri = {
      settings = {
        spawn-at-startup = [
          {argv = ["1password"];}
          {argv = ["slack"];}
        ];

        outputs = {
          "DP-1" = {
            # single monitor -- no mode set, so niri uses the preferred one
            position = {
              x = 0;
              y = 0;
            };
          };
        };
      };
    };
  };
}
