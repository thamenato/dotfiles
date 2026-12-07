# modules/home/base.nix
# Base homeModule that all hosts inherit from
{self, ...}: {
  flake.homeModules.base = {
    config,
    lib,
    ...
  }: {
    imports = [
      # Core modules
      self.homeModules.packages
      self.homeModules.stylix
      self.homeModules.dconf
      self.homeModules.gtk
      self.homeModules.qt
      self.homeModules.xdg

      # All programs
      self.homeModules."programs/alacritty"
      self.homeModules."programs/atuin"
      self.homeModules."programs/bat"
      self.homeModules."programs/btop"
      self.homeModules."programs/claude-code"
      self.homeModules."programs/direnv"
      self.homeModules."programs/eza"
      self.homeModules."programs/fd"
      self.homeModules."programs/fzf"
      self.homeModules."programs/gh-dash"
      self.homeModules."programs/gh"
      self.homeModules."programs/git"
      self.homeModules."programs/go"
      self.homeModules."programs/helix"
      self.homeModules."programs/hyprlock"
      self.homeModules."programs/k9s"
      self.homeModules."programs/lazygit"
      self.homeModules."programs/mergiraf"
      self.homeModules."programs/ncspot"
      self.homeModules."programs/nh"
      self.homeModules."programs/noctalia"
      self.homeModules."programs/nvf"
      self.homeModules."programs/opencode"
      self.homeModules."programs/ripgrep"
      self.homeModules."programs/rofi"
      self.homeModules."programs/ruff"
      self.homeModules."programs/taskwarrior"
      self.homeModules."programs/waybar"
      self.homeModules."programs/worktrunk"
      self.homeModules."programs/yazi"
      self.homeModules."programs/zellij"
      self.homeModules."programs/zen"
      self.homeModules."programs/zoxide"
      self.homeModules."programs/zsh"

      # Services
      self.homeModules."services/easyeffects"
      self.homeModules."services/mako"
    ];

    home = {
      username = "thamenato";
      homeDirectory = "/home/thamenato";

      shellAliases = {
        lg = "lazygit";
        man = "batman";
      };

      sessionVariables = {
        EDITOR = "nvim";
        ELECTRON_OZONE_PLATFORM_HINT = "wayland";
        OZONE_PLATFORM = "wayland";
        GDK_BACKEND = "wayland";
      };
    };

    fonts.fontconfig.enable = true;

    home.stateVersion = "22.11";

    # Let Home Manager install and manage itself.
    programs.home-manager.enable = true;

    # Invariants every Ubuntu host needs (see GLOSSARY.md). They hold whenever
    # the host imports profiles/ubuntu-workstation; these catch a host that
    # sets targets.genericLinux without it. Run with `just check`.
    assertions = lib.optionals config.targets.genericLinux.enable [
      {
        assertion = config.xdg.configFile ? "systemd/user/niri.service";
        message = "Ubuntu host without the keep-old niri.service override: a switch inside niri would kill the session. Import profiles/ubuntu-workstation.";
      }
      {
        assertion = builtins.elem "-Dpam_service=noctalia" (config.programs.noctalia.package.mesonFlags or []);
        message = "Ubuntu host with noctalia built for the 'login' PAM service: the lock screen can't unlock. Import profiles/ubuntu-workstation.";
      }
    ];
  };
}
