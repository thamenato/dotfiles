# modules/home/programs/taskwarrior.nix
{...}: {
  flake.homeModules."programs/taskwarrior" = {pkgs, ...}: {
    programs.taskwarrior = {
      # TODO: back to plain `taskwarrior3` once nixpkgs#608140 is fixed. Since cargo
      # 1.100, `cargo install` honors the lockfile inside the cxxbridge-cmd crate,
      # which pins a clap that taskwarrior doesn't vendor.
      package = pkgs.taskwarrior3.overrideAttrs (old: {
        postPatch =
          (old.postPatch or "")
          + ''
            rm -f "$cargoDepsCopy"/source-registry-0/cxxbridge-cmd-*/Cargo.lock
          '';
      });
      enable = true;

      config = {
        # Deadlines belong in Jira or the calendar; a wall of overdue red is what
        # makes the list unopenable. Ideas and blocked items sink below committed work.
        urgency.due.coefficient = 4.0;
        urgency.user.tag.idea.coefficient = -8.0;
        urgency.user.tag.waiting.coefficient = -4.0;
      };
    };
  };
}
