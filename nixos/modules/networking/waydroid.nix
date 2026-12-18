# Waydroid networking fixes (NAT + routing around Tailscale).
# STATUS: under development -- Waydroid support is still being worked on and
# may not be fully functional yet.
{ pkgs, ... }:

{
  # virtualisation.waydroid itself (enable + package = waydroid-nftables) is set
  # in desktop/default.nix; this file only adds the networking around it.

  # waydroid0 is locked down in networking/default.nix: only DHCP (67/udp) and
  # DNS (53) to the host are allowed, so Android can't reach other host services.

  # Waydroid's net script isn't adding a MASQUERADE rule, so do NAT declaratively.
  # externalInterface is left unset on purpose: NATs out whichever uplink is active.
  networking.nat = {
    enable = true;
    internalInterfaces = [ "waydroid0" ];
  };
  # TODO (under development): nat.enable turns on IPv4 forwarding (Docker does
  # too) and the iptables firewall does not filter FORWARD. Closing that needs
  # networking.firewall.filterForward, which requires moving the firewall to
  # nftables (networking.nftables.enable) and re-testing Docker + Waydroid.

  # Tailscale's table 52 has a route covering 192.168.240.0/24, which sends
  # replies meant for Android into the tunnel. Make Waydroid's subnet use the
  # main table before Tailscale's rules (~5200) get a say.
  networking.localCommands = ''
    ${pkgs.iproute2}/bin/ip rule add to 192.168.240.0/24 lookup main priority 2500 || true
  '';

  # Alternative to the ip rule above, if this machine doesn't need tailnet subnet routes:
  # services.tailscale.extraSetFlags = [ "--accept-routes=false" ];
}
