# modules/cache.nix
# `.#cache-push`: the packages every host needs that no public cache serves,
# gathered so `just push-cache` can upload them to our ncps cache once and the
# other machines substitute them instead of building/downloading again.
#
# Packages only, never generations or config: the cache is a private LAN
# mirror, but generated config still has no business in a binary cache.
{
  self,
  lib,
  ...
}: {
  perSystem = {pkgs, ...}: {
    packages.cache-push = let
      unfree = p: builtins.any (l: !(l.free or true)) (lib.toList (p.meta.license or []));

      forHost = home: let
        cfg = home.config;
      in
        # noctalia: ~7 min compile, rebuilt on every nixpkgs bump
        # (Ubuntu hosts get a PAM-patched variant).
        lib.optional cfg.programs.noctalia.enable cfg.programs.noctalia.package
        # zen: from the zen flake, which has no cache. The zen flake bakes
        # policies.json (browser toggles + extension IDs, nothing secret) into
        # the unwrapped package too, so Ubuntu and NixOS hosts get one build each.
        ++ lib.optional cfg.programs.zen-browser.enable cfg.programs.zen-browser.package.unwrapped
        # Unfree packages (zoom, 1password, slack, spotify, ...): cache.nixos.org
        # doesn't serve them, so every machine re-downloads them from the vendor.
        ++ builtins.filter unfree cfg.home.packages;

      drvs = lib.concatMap forHost (builtins.attrValues self.homeConfigurations);
    in
      pkgs.linkFarm "cache-push" (builtins.listToAttrs (map (drv: {
          name = builtins.unsafeDiscardStringContext (baseNameOf drv.outPath);
          value = drv;
        })
        drvs));
  };
}
