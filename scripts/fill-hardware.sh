#!/usr/bin/env bash
# Fill the REPLACE-WITH-…-UUID placeholders in hardware-configuration.nix
# with this machine's LUKS and EFI partition UUIDs.
#
#   sudo scripts/fill-hardware.sh                 # running system -> /etc/nixos
#   sudo scripts/fill-hardware.sh --root /mnt     # from the installer -> /mnt/etc/nixos
#   scripts/fill-hardware.sh --dry-run            # just show what it found
#   scripts/fill-hardware.sh --luks /dev/nvme0n1p2 --efi /dev/nvme0n1p1 FILE
#
# The repo copy stays sanitized: by default this writes to the deployed file
# under <root>/etc/nixos, never to the copy in this repo.
set -euo pipefail

root=""
luks_dev=""
efi_dev=""
dry_run=0
target=""

die()  { echo "error: $*" >&2; exit 1; }
info() { echo "==> $*"; }

usage() { sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

while [ $# -gt 0 ]; do
  case "$1" in
    --root)    root=${2:?--root needs a path}; shift 2 ;;
    --luks)    luks_dev=${2:?--luks needs a device}; shift 2 ;;
    --efi)     efi_dev=${2:?--efi needs a device}; shift 2 ;;
    --dry-run|-n) dry_run=1; shift ;;
    -h|--help) usage 0 ;;
    -*)        echo "unknown option: $1" >&2; usage 1 ;;
    *)         target=$1; shift ;;
  esac
done

root=${root%/}
target=${target:-$root/etc/nixos/hardware-configuration.nix}

for cmd in lsblk findmnt; do
  command -v "$cmd" >/dev/null || die "$cmd not found (util-linux)"
done

uuid_of() { lsblk -dno UUID "$1" 2>/dev/null | head -n1; }
fstype_of() { lsblk -dno FSTYPE "$1" 2>/dev/null | head -n1; }

# ---------- LUKS partition (the device behind /dev/mapper/cryptroot) ----------
if [ -n "$luks_dev" ]; then
  [ -b "$luks_dev" ] || die "$luks_dev is not a block device"
  [ "$(fstype_of "$luks_dev")" = crypto_LUKS ] || die "$luks_dev is not a LUKS partition"
  luks_uuid=$(uuid_of "$luks_dev")
else
  # Walk down from whatever is mounted at / (btrfs shows up as /dev/mapper/cryptroot[/@]).
  rootsrc=$(findmnt -no SOURCE "${root:-/}" 2>/dev/null | sed 's/\[.*//' | head -n1 || true)
  luks_uuid=""
  if [ -n "$rootsrc" ] && [ -b "$rootsrc" ]; then
    luks_uuid=$(lsblk -snro UUID,FSTYPE "$rootsrc" | awk '$2=="crypto_LUKS"{print $1; exit}')
    luks_dev=$(lsblk -snrpo NAME,FSTYPE "$rootsrc" | awk '$2=="crypto_LUKS"{print $1; exit}')
  fi
  if [ -z "$luks_uuid" ]; then
    # Nothing mounted (or not on LUKS): accept it only if there is exactly one LUKS partition.
    mapfile -t all < <(lsblk -nrpo NAME,FSTYPE | awk '$2=="crypto_LUKS"{print $1}')
    case ${#all[@]} in
      1) luks_dev=${all[0]}; luks_uuid=$(uuid_of "$luks_dev") ;;
      0) die "no LUKS partition found; pass --luks /dev/…" ;;
      *) die "several LUKS partitions (${all[*]}); pick one with --luks" ;;
    esac
  fi
fi

# ---------- EFI system partition (mounted at /boot) ----------
if [ -n "$efi_dev" ]; then
  [ -b "$efi_dev" ] || die "$efi_dev is not a block device"
else
  efi_dev=$(findmnt -no SOURCE "$root/boot" 2>/dev/null | head -n1 || true)
  [ -n "$efi_dev" ] || die "nothing mounted at $root/boot; mount the EFI partition or pass --efi /dev/…"
fi
[ "$(fstype_of "$efi_dev")" = vfat ] || die "$efi_dev is not vfat, so not an EFI system partition"
efi_uuid=$(uuid_of "$efi_dev")

# ---------- sanity checks ----------
[[ $luks_uuid =~ ^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$ ]] \
  || die "LUKS UUID looks wrong: '$luks_uuid' (try running with sudo)"
[[ $efi_uuid =~ ^[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}$ ]] \
  || die "EFI UUID looks wrong: '$efi_uuid' (try running with sudo)"

info "LUKS partition: $luks_dev  UUID=$luks_uuid"
info "EFI partition:  $efi_dev  UUID=$efi_uuid"

[ -f "$target" ] || die "$target not found (copy the repo's nixos/ there first)"
if ! grep -q 'REPLACE-WITH-' "$target"; then
  # Already filled: re-running is a no-op, not an error.
  info "$target has no placeholders left; nothing to do"
  exit 0
fi

if [ "$dry_run" = 1 ]; then
  info "dry run, $target would change like this:"
  sed -e "s|REPLACE-WITH-LUKS-PARTITION-UUID|$luks_uuid|" \
      -e "s|REPLACE-WITH-EFI-PARTITION-UUID|$efi_uuid|" "$target" \
    | diff -u "$target" - || true
  exit 0
fi

[ -w "$target" ] || die "can't write $target; run with sudo"

# Don't put real UUIDs into a git repo that might get pushed.
if git -C "$(dirname "$target")" ls-files --error-unmatch "$target" >/dev/null 2>&1; then
  remote=$(git -C "$(dirname "$target")" remote 2>/dev/null | head -n1)
  [ -z "$remote" ] || echo "warning: $target is tracked in a git repo with remote '$remote'; don't push this change" >&2
fi

cp -p "$target" "$target.bak-placeholders"
sed -i -e "s|REPLACE-WITH-LUKS-PARTITION-UUID|$luks_uuid|" \
       -e "s|REPLACE-WITH-EFI-PARTITION-UUID|$efi_uuid|" "$target"

if grep -q 'REPLACE-WITH-' "$target"; then
  die "placeholders still present in $target (original kept at $target.bak-placeholders)"
fi
info "filled $target (original kept at $target.bak-placeholders)"
