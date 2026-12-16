{ config, pkgs, lib, ... }:

{
  imports = [
    ./modules/apps/default.nix
    ./modules/apps/archive.nix
    ./modules/hyprland/default.nix
  ];

  home.username = "rybro";
  home.homeDirectory = lib.mkForce "/home/rybro";
  home.stateVersion = "24.11";
}
