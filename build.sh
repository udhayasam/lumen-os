#!/usr/bin/env bash
# Lumen OS build script
# Builds a bootable, installable live ISO: Ubuntu 24.04 base + XFCE styled like Windows.
# Run on Ubuntu 24.04 (or a VM with it) as root:   sudo ./build.sh
# Output: out/lumen-os-<version>-amd64.iso
set -euo pipefail

OS_NAME="Lumen OS"
OS_ID="lumen"
OS_VERSION="1.0"
UBUNTU_SUITE="noble"
MIRROR="http://archive.ubuntu.com/ubuntu"

HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="${WORK:-$HERE/work}"
CHROOT="$WORK/chroot"
ISO_DIR="$WORK/iso"
OUT="$HERE/out"
ISO="$OUT/${OS_ID}-os-${OS_VERSION}-amd64.iso"

log() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }

[ "$(id -u)" -eq 0 ] || { echo "Run as root: sudo $0"; exit 1; }

log "Installing build tools on this machine"
export DEBIAN_FRONTEND=noninteractive
apt-get install -y -qq debootstrap xorriso squashfs-tools grub-pc-bin \
  grub-efi-amd64-bin grub-common mtools dosfstools >/dev/null

mkdir -p "$WORK" "$OUT"

# ---------------------------------------------------------------- base system
if [ ! -x "$CHROOT/bin/bash" ]; then
  log "Bootstrapping Ubuntu $UBUNTU_SUITE base"
  debootstrap --variant=minbase --arch=amd64 "$UBUNTU_SUITE" "$CHROOT" "$MIRROR"
fi

mount_chroot() {
  for d in dev dev/pts proc sys run; do
    mountpoint -q "$CHROOT/$d" || mount --bind "/$d" "$CHROOT/$d"
  done
}
umount_chroot() {
  for d in run sys proc dev/pts dev; do
    mountpoint -q "$CHROOT/$d" && umount -l "$CHROOT/$d" || true
  done
}
trap umount_chroot EXIT
in_chroot() { chroot "$CHROOT" /usr/bin/env -i HOME=/root PATH=/usr/sbin:/usr/bin:/sbin:/bin \
  DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8 "$@"; }

mount_chroot

cat > "$CHROOT/etc/apt/sources.list" <<EOF
deb $MIRROR $UBUNTU_SUITE main restricted universe multiverse
deb $MIRROR $UBUNTU_SUITE-updates main restricted universe multiverse
deb http://security.ubuntu.com/ubuntu $UBUNTU_SUITE-security main restricted universe multiverse
EOF
cp /etc/resolv.conf "$CHROOT/etc/resolv.conf" 2>/dev/null || true
# Stop services from starting inside the build chroot
printf '#!/bin/sh\nexit 101\n' > "$CHROOT/usr/sbin/policy-rc.d"; chmod +x "$CHROOT/usr/sbin/policy-rc.d"
# Never pull in snaps (keeps it light and avoids the Firefox snap)
mkdir -p "$CHROOT/etc/apt/preferences.d"
printf 'Package: snapd\nPin: release a=*\nPin-Priority: -10\n' > "$CHROOT/etc/apt/preferences.d/no-snap"

# ---------------------------------------------------------------- packages
log "Installing packages (this is the slow part)"
PKGS=$(grep -vE '^\s*(#|$)' "$HERE/packages.list" | tr '\n' ' ')
in_chroot apt-get update -qq
in_chroot apt-get install -y -qq --no-install-recommends $PKGS
in_chroot apt-get -y -qq full-upgrade

# ---------------------------------------------------------------- customize
log "Applying $OS_NAME look and branding"
cp -a "$HERE/overlay/." "$CHROOT/"
cp "$HERE/customize.sh" "$CHROOT/tmp/customize.sh"
in_chroot env OS_NAME="$OS_NAME" OS_ID="$OS_ID" OS_VERSION="$OS_VERSION" bash /tmp/customize.sh
rm -f "$CHROOT/tmp/customize.sh"

# ---------------------------------------------------------------- cleanup
log "Cleaning up"
in_chroot apt-get clean
rm -rf "$CHROOT"/var/lib/apt/lists/* "$CHROOT"/tmp/* "$CHROOT"/var/tmp/* \
       "$CHROOT/usr/sbin/policy-rc.d" "$CHROOT/etc/resolv.conf"
: > "$CHROOT/etc/machine-id"
umount_chroot

# ---------------------------------------------------------------- ISO
log "Building squashfs and ISO"
rm -rf "$ISO_DIR"; mkdir -p "$ISO_DIR/live" "$ISO_DIR/boot/grub"
cp "$(ls -1 "$CHROOT"/boot/vmlinuz-* | sort -V | tail -1)"    "$ISO_DIR/live/vmlinuz"
cp "$(ls -1 "$CHROOT"/boot/initrd.img-* | sort -V | tail -1)" "$ISO_DIR/live/initrd.img"
mksquashfs "$CHROOT" "$ISO_DIR/live/filesystem.squashfs" -comp xz -Xbcj x86 -b 1M -noappend -quiet

BOOTARGS="boot=live components username=$OS_ID user-fullname=Lumen hostname=${OS_ID}-os locales=en_US.UTF-8 quiet splash"
cat > "$ISO_DIR/boot/grub/grub.cfg" <<EOF
set timeout=5
set default=0
insmod all_video
set gfxpayload=keep
set menu_color_normal=white/black
set menu_color_highlight=black/cyan

menuentry "Try or install $OS_NAME $OS_VERSION" {
  linux /live/vmlinuz $BOOTARGS
  initrd /live/initrd.img
}
menuentry "$OS_NAME (safe graphics)" {
  linux /live/vmlinuz $BOOTARGS nomodeset
  initrd /live/initrd.img
}
menuentry "Boot from first hard disk" {
  set root=(hd0)
  chainloader +1
}
EOF
grub-mkrescue -o "$ISO" "$ISO_DIR" -- -volid "LUMEN_OS" >/dev/null 2>&1
log "Done: $ISO ($(du -h "$ISO" | cut -f1))"
