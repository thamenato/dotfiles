# Glossary

Domain terms for this repo. Use these words in code comments, commits and docs.

**Host**: one machine with a home-manager configuration, i.e. a directory under
`modules/home/hosts/<hostname>/` registered as `"<user>@<hostname>"` in
`modules/home/default.nix`. A host module holds only what is specific to that
machine: its monitors, wallpapers and hardware quirks.

**Ubuntu host**: a host that runs home-manager on Ubuntu instead of NixOS
(`targets.genericLinux.enable`). A host becomes one by importing the
Ubuntu workstation profile, never by setting `targets.genericLinux` itself.
_Avoid_: non-NixOS host (fine in prose, but the code says Ubuntu).

**Ubuntu workstation profile**: `modules/home/profiles/ubuntu-workstation.nix`.
The module that turns a host into an Ubuntu host: genericLinux + GPU, the
PAM-patched noctalia, the keep-old `niri.service`, keyring/polkit, and the work
setup (1Password, Slack/Zoom, signing key, Zen Work space). Bootstrapped by
`scripts/ubuntu-bootstrap.sh`; checked by `just doctor`.
