{ config, pkgs, ... }:

{
  programs.hyprland = {
    enable = true;
    xwayland.enable = true;
  };

  services.displayManager.ly.enable = true;
  # Hyprland 0.57 + rtkit: kernel SIGKILLs the realtime main thread past its 200ms budget, which forces safe mode
  environment.sessionVariables.HYPRLAND_NO_RT = "1";

  security.pam.services.hyprlock = {};

  # programs.hyprland only adds the hyprland portal (screencast/screenshot);
  # the GTK portal provides the file chooser and settings interfaces.
  xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
  # Backend for the hyprpolkitagent started in hyprland/default.nix
  security.polkit.enable = true;

  #Pipewire
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    jack.enable = true;
  };

  #Fonts
  fonts.packages = with pkgs; [
    font-awesome
    nerd-fonts.jetbrains-mono
  ];

  environment.systemPackages = with pkgs; [
    git
    duf
    bat
    tree
    fd
    procs
    eza
    dust
    delta
    lazygit
    tldr
    glances
    gping
    httpie
    doggo
    neovim
    brightnessctl
    pavucontrol
    tailscale
    ripgrep
    uv
    python3
  ];

  services.tailscale = {
    enable = true;
    useRoutingFeatures = "client";
  };

  programs.nix-ld.enable = true;
  environment.variables.SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
  programs.nix-ld.libraries = with pkgs; [
    glib nss nspr atk at-spi2-atk at-spi2-core cups dbus libdrm expat
    libxkbcommon pango cairo alsa-lib libgbm
    libx11 libxcomposite libxdamage libxext libxfixes libxrandr libxcb
  ];
  environment.shellAliases.rebuild = "sudo nixos-rebuild switch --flake /etc/nixos#secure-desktop";
  # uv tool installs (graphify, scrapling) live in ~/.local/bin
  environment.localBinInPath = true;

  # Resolve hard-coded shebangs like #!/bin/bash (used by some Claude Code plugin hooks)
  services.envfs.enable = true;

  programs.steam.enable = true;
  programs.steam.dedicatedServer.openFirewall = true;
  programs.steam.protontricks.enable = true;
  programs.gamemode.enable = true;

  virtualisation.waydroid.enable = true;
  virtualisation.waydroid.package = pkgs.waydroid-nftables;

  virtualisation.docker.enable = true;

  # Keep every Docker network inside 172.18.0.0/16 (docker0 stays on 172.17.0.0/16).
  virtualisation.docker.daemon.settings."default-address-pools" = [
    { base = "172.18.0.0/16"; size = 24; }
  ];

  # Tailscale exit node puts a default route in table 52, which also catches Docker bridge
  # traffic (localhost:PORT -> container). Send Docker subnets through the main table first.
  networking.localCommands = ''
    ${pkgs.iproute2}/bin/ip rule add to 172.17.0.0/16 lookup main priority 2500 || true
    ${pkgs.iproute2}/bin/ip rule add to 172.18.0.0/16 lookup main priority 2500 || true
  '';

}
