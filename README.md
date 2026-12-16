# laptop-setup

NixOS flake for my laptop: Hyprland (Lua config), Home Manager, LUKS2 + TPM2
unlock, Secure Boot via lanzaboote, and a hardened network setup.

## Layout

```
nixos/
  flake.nix                  # nixosConfigurations.secure-desktop
  configuration.nix          # system entry point
  home.nix                   # Home Manager entry point
  hardware-configuration.nix # machine-specific (placeholders, see below)
  modules/
    crypto/      # lanzaboote, TPM, U2F sudo, sysctl hardening
    storage/     # btrfs subvolumes, zram, tmpfs /tmp
    networking/  # NetworkManager MAC randomisation, DNS-over-TLS, firewall, Waydroid NAT
    desktop/     # Hyprland, PipeWire, Docker, Tailscale, Steam, Waybar, wallpaper
    hyprland/    # Home Manager Hyprland + hyprlock
    apps/        # user packages, fastfetch, alacritty, Thunar archive actions
dotfiles/        # configs not managed by Nix (rofi, zed)
scripts/
  fill-hardware.sh # fills the disk UUID placeholders for this machine
```

## Using it on a new machine

1. Install NixOS with LUKS on a btrfs volume with `@`, `@home` and `@nix` subvolumes.
2. Copy `nixos/` to `/etc/nixos`.
3. Fill in the two `REPLACE-WITH-…-UUID` placeholders in
   `hardware-configuration.nix` with your partition UUIDs:
   ```
   sudo scripts/fill-hardware.sh --dry-run   # show what it found
   sudo scripts/fill-hardware.sh             # write /etc/nixos/hardware-configuration.nix
   sudo scripts/fill-hardware.sh --root /mnt # from the installer, before nixos-install
   ```
   It finds the LUKS partition behind `/` and the EFI partition at `/boot`
   (or takes `--luks /dev/…` / `--efi /dev/…`), and keeps a `.bak-placeholders`
   copy. It never edits the repo copy, so real UUIDs don't get pushed.
   On different hardware, use `nixos-generate-config --show-hardware-config`
   for the kernel modules too.
4. Change the user name `rybro` in `flake.nix`, `configuration.nix`, `home.nix`
   and `modules/desktop/waybar.nix`.
5. Secure Boot: for the first build, disable `boot.lanzaboote` and enable
   systemd-boot in `modules/crypto/default.nix`. After booting, run
   `sudo sbctl create-keys`, enroll them, then switch back.
6. **U2F sudo is required.** Register a key before you rebuild, or you will lock
   yourself out of sudo: `pamu2fcfg > /etc/u2f_keys` (as root).
7. Build: `sudo nixos-rebuild switch --flake /etc/nixos#secure-desktop`
   (afterwards the `rebuild` alias does this).
8. TPM unlock: `sudo systemd-cryptenroll --tpm2-device=auto /dev/<luks-partition>`.

Wallpapers are read from `~/Pictures/Wallpapers` (`SUPER+W` picks a random one).
