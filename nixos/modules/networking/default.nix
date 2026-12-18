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
  # REVIEW: strict DNSOverTLS/DNSSEC apply to every link, including tailscale0
  # (MagicDNS at 100.100.100.100 speaks plain DNS, no DoT/DNSSEC). If tailnet
  # names stop resolving, switch to DNSOverTLS = "opportunistic" or
  # DNSSEC = "allow-downgrade". Strict modes also break most captive portals.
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
    # REVIEW: trusting waydroid0 exposes every host service to Android apps.
    # Waydroid should only need DHCP + DNS from the host; consider replacing it with
    #   interfaces.waydroid0 = { allowedUDPPorts = [ 53 67 ]; allowedTCPPorts = [ 53 ]; };
    # and testing that Android still gets an address and resolves names.
  };
}
