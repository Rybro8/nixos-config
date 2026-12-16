{ config, lib, pkgs, ... }:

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
  nix.settings.trusted-users = [];
  nixpkgs.config.allowUnfreePredicate = pkg:
    builtins.elem (lib.getName pkg) [
      "spotify"
      "steam"
      "steam-unwrapped"
      "claude-code"
      "lsfg-vk"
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

  users.users.rybro = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" "video" "docker" ];
  };

  system.stateVersion = "26.11";
}
