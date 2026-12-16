# Waydroid networking fixes (NAT + routing around Tailscale).
{ pkgs, ... }:

{
  virtualisation.waydroid.enable = true;

  # waydroid0 is trusted in networking/default.nix so Android's DHCP/DNS
  # reaches dnsmasq on the bridge.

  # Waydroid's net script isn't adding a MASQUERADE rule, so do NAT declaratively.
  # externalInterface is left unset on purpose: NATs out whichever uplink is active.
  networking.nat = {
    enable = true;
    internalInterfaces = [ "waydroid0" ];
  };

  # Tailscale's table 52 has a route covering 192.168.240.0/24, which sends
  # replies meant for Android into the tunnel. Make Waydroid's subnet use the
  # main table before Tailscale's rules (~5200) get a say.
  networking.localCommands = ''
    ${pkgs.iproute2}/bin/ip rule add to 192.168.240.0/24 lookup main priority 2500 || true
  '';

  # Alternative to the ip rule above, if this machine doesn't need tailnet subnet routes:
  # services.tailscale.extraSetFlags = [ "--accept-routes=false" ];
}
