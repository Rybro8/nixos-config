{ config, pkgs, ... }:

{

  imports = [ ./waydroid.nix ];

  networking.hostName = "carbon";

  networking.networkmanager = {
    enable = true;
    dns = "systemd-resolved";
    settings = {
      device = { "wifi.scan-rand-mac-address" = "yes"; };
      connection = {
        "wifi.cloned-mac-address" = "random";
        "ethernet.cloned-mac-address" = "random";
      };
    };
  };

  services.resolved = {
    enable = true;
    settings.Resolve = {
      DNSSEC = "true";
      Domains = [ "~." ];
      FallbackDNS = [ "1.1.1.1#one.one.one.one" "1.0.0.1#one.one.one.one" ];
      DNSOverTLS = "true";
    };
  };
  networking.nameservers = [ "1.1.1.1#one.one.one.one" "1.0.0.1#one.one.one.one" ];

  #Bluetooth
  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;
  services.blueman.enable = true;

  networking.firewall = {
    enable = true;
    allowPing = false;
    allowedTCPPorts = [];
    allowedUDPPorts = [ config.services.tailscale.port ];
    checkReversePath = "loose";
    trustedInterfaces = [ "waydroid0" ];
  };
}
