{ lib, ... }:

{
  imports = [
    ./modules/crypto/default.nix
    ./modules/networking/default.nix
    ./modules/storage/default.nix
    ./modules/desktop/default.nix
    ./modules/desktop/wallpaper.nix
    ./modules/desktop/waybar.nix
  ];

  time.timeZone = "America/New_York";
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  # Only root may change daemon settings or import unsigned paths (wheel is not
  # trusted). Same as the Nix default, written out so it isn't widened by accident.
  nix.settings.trusted-users = [ "root" ];
  # Hard-link identical files in the store, and drop old generations weekly.
  nix.settings.auto-optimise-store = true;
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  # Firmware blobs + CPU microcode (Intel: hardware-configuration.nix, AMD
  # fallback: modules/crypto), and fwupd for BIOS/SSD/dock updates:
  # `fwupdmgr refresh && fwupdmgr update`.
  hardware.enableRedistributableFirmware = true;
  services.fwupd.enable = true;

  # Intel thermal daemon (the CPU is Intel, see kvm-intel in hardware-configuration.nix).
  # Runs alongside power-profiles-daemon (desktop/waybar.nix); no TLP here to clash with.
  # mkDefault so a host whose firmware handles thermals better can turn it off.
  services.thermald.enable = lib.mkDefault true;

  # Keep the journal from slowly eating the root subvolume.
  services.journald.settings.Journal = {
    SystemMaxUse = "500M";
    MaxRetentionSec = "1month";
  };

  nixpkgs.config.allowUnfreePredicate = pkg:
    builtins.elem (lib.getName pkg) [
      "spotify"
      "steam"
      "steam-unwrapped"
      "claude-code"
      "burpsuite"
      "obsidian"
      "discord"
      "discord-unwrapped"
    ];
  programs.git = {
    enable = true;
    config = {
      safe.directory = ["/etc/nixos" ];
    };
  };

  # REVIEW: "docker" membership is root-equivalent (docker run -v /:/host).
  # Consider rootless Docker or dropping the group if that matters to you.
  users.users.rybro = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" "video" "docker" ];
  };

  system.stateVersion = "26.11";
}
