# modules/home/hosts/glyd-24ba7c/default.nix
# ThinkPad P14s Gen 6 (hybrid Intel iGPU + NVIDIA dGPU)
{self, ...}: {
  flake.homeModules."hosts/glyd-24ba7c" = {pkgs, ...}: {
    imports = [
      self.homeModules."profiles/ubuntu-workstation"
      self.homeModules."hosts/glyd-24ba7c/monitors"
    ];

    home.packages = [pkgs.devbox];

    # The NVIDIA dGPU drives no outputs; holding it open keeps it out of runtime D3.
    programs.niri.settings.debug = {
      render-drm-device = ["/dev/dri/by-path/pci-0000:00:02.0-render"];
      ignore-drm-device = ["/dev/dri/by-path/pci-0000:01:00.0-render"];
    };
  };
}
