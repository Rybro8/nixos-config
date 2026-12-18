{ config, pkgs, lib, ... }:

{
  # LUKS device and partition UUIDs come from hardware-configuration.nix.
  # tpm2-device=auto only takes effect with the systemd initrd
  # (boot.initrd.systemd.enable, set in modules/crypto).
  boot.initrd.luks.devices."cryptroot" = {
    crypttabExtraOpts = [ "tpm2-device=auto" ];
    # Pass TRIM through dm-crypt; without it services.fstrim does nothing.
    allowDiscards = true;
  };

  fileSystems."/" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [ "subvol=@" "compress=zstd" "noatime" ];
  };

  fileSystems."/home" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [ "subvol=@home" "compress=zstd" "noatime" ];
  };

  fileSystems."/nix" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [ "subvol=@nix" "compress=zstd" "noatime" ];
  };

  # mkForce so a regenerated hardware-configuration.nix (older generators
  # emit 0022) can't append looser masks; keeps the ESP and random-seed root-only.
  fileSystems."/boot" = {
    options = lib.mkForce [ "fmask=0077" "dmask=0077" ];
  };

  zramSwap = {
    enable = true;
    memoryPercent = 50;
    algorithm = "zstd";
  };

  # zram is cheap compared to disk swap, so swap to it eagerly and
  # skip readahead (values from the Arch wiki / Fedora zram defaults).
  boot.kernel.sysctl = {
    "vm.swappiness" = 180;
    "vm.page-cluster" = 0;
  };

  # REVIEW: with /tmp on tmpfs, large nix builds may fill RAM if nix-daemon
  # still builds under /tmp; if that bites, set nix.settings.build-dir or
  # systemd.services.nix-daemon.environment.TMPDIR = "/var/tmp".
  boot.tmp = {
    useTmpfs = true;
    tmpfsSize = "50%";
    cleanOnBoot = true;
  };

  services.fstrim.enable = true;

  # Monthly checksum scrub. All subvolumes share one filesystem, so scrub "/"
  # only (the default would scrub every btrfs mount point, i.e. three times).
  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
    fileSystems = [ "/" ];
  };
}
