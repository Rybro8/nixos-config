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
      # No LLMNR/mDNS name resolution on untrusted networks (spoofing/poisoning vectors).
      LLMNR = "false";
      MulticastDNS = "false";
    };
  };
  # Strict DNSOverTLS/DNSSEC is intentional (accepted trade-off: captive portals
  # and plain-DNS resolvers such as Tailscale MagicDNS may not work).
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
    # Waydroid (UNDER DEVELOPMENT): waydroid0 is not trusted. Android only gets
    # DHCP + DNS from the host's dnsmasq; every other host service stays closed.
    interfaces.waydroid0 = {
      allowedUDPPorts = [ 53 67 ];
      allowedTCPPorts = [ 53 ];
    };
  };
}
