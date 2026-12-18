{ config, pkgs, lib, ... }:

{
  # Secure Boot via lanzaboote, which replaces systemd-boot.
  # First install: leave lanzaboote off and systemd-boot on, then
  # `sbctl create-keys` + `sbctl enroll-keys --microsoft` and switch to this.
  boot.loader.systemd-boot.enable = lib.mkForce false;
  boot.loader.efi.canTouchEfiVariables = true;

  boot.lanzaboote = {
    # Cap boot entries on the ESP (default is unlimited until nix.gc runs).
    configurationLimit = 10;
    enable = true;
    pkiBundle = "/var/lib/sbctl";
  };

  # TPM2 LUKS unlock (crypttab tpm2-device=auto, see modules/storage) is handled
  # by the systemd initrd, which is the only initrd in this nixpkgs (setting
  # boot.initrd.systemd.enable is a removed option and fails evaluation).
  # Enroll with: systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=7 /dev/<luks>
  # (PCR 7 = Secure Boot state, stable across lanzaboote kernel updates).
  # REVIEW: PCR 7 alone with no PIN is open to the "fake root with same UUID"
  # attack; consider --tpm2-with-pin=yes.
  boot.initrd.kernelModules = [ "tpm_tis" "tpm_crb" ];

  # Intel microcode is set by hardware-configuration.nix (nixos-generate-config
  # emits the line for the detected CPU); AMD kept as a fallback for other hosts.
  hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;

  # sudo asks for root's password, plus a U2F key (YubiKey) below.
  # Register a key with: pamu2fcfg -u rybro | sudo tee /etc/u2f_keys
  security.sudo.extraConfig = "Defaults rootpw";
  # Only wheel members may even execute the sudo binary.
  security.sudo.execWheelOnly = true;

  # Intentional: the U2F key is required for EVERY PAM service (ly login,
  # hyprlock, su, polkit, sudo...). Without the key, or with /etc/u2f_keys
  # missing, nothing can authenticate -- including unlocking after hypridle
  # auto-locks. Recovery is a live USB + the LUKS passphrase.
  security.pam.u2f = {
    enable = true;
    control = "required";
    settings = {
      cue = true;
      authfile = "/etc/u2f_keys";
    };
  };

  security.pam.services.sudo.u2f.enable = true;

  boot.kernel.sysctl = {
    "kernel.dmesg_restrict" = 1;
    "net.ipv4.conf.all.rp_filter" = 1;
    "net.ipv4.conf.default.rp_filter" = 1;
    "net.ipv4.conf.all.accept_redirects" = 0;
    "net.ipv4.conf.default.accept_redirects" = 0;
    "net.ipv4.conf.all.secure_redirects" = 0;
    "net.ipv4.conf.default.secure_redirects" = 0;
    "net.ipv6.conf.all.accept_redirects" = 0;
    "net.ipv6.conf.default.accept_redirects" = 0;
    "net.ipv4.tcp_syncookies" = 1;
    "net.ipv4.tcp_rfc1337" = 1;
    "net.ipv4.conf.all.send_redirects" = 0;
    "net.ipv4.conf.default.send_redirects" = 0;
    "kernel.kptr_restrict" = 2;
    "kernel.unprivileged_bpf_disabled" = 1;
    "net.core.bpf_jit_harden" = 2;
  };

  environment.systemPackages = with pkgs; [
    sbctl
    tpm2-tools
    cryptsetup
    pam_u2f
  ];
}
