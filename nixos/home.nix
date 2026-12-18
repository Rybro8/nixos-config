{ config, pkgs, lib, ... }:

{
  imports = [
    ./modules/apps/default.nix
    ./modules/apps/archive.nix
    ./modules/hyprland/default.nix
  ];

  home.username = "rybro";
  home.homeDirectory = lib.mkForce "/home/rybro";
  # REVIEW: system.stateVersion is 26.11; keep 24.11 only if HM was first
  # activated on 24.11 (never bump it just to match).
  home.stateVersion = "24.11";
}
