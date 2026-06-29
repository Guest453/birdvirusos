#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Run as root: sudo $0" >&2
  exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/birdvirus.conf"

WORK="$ROOT_DIR/work"
OUT="$ROOT_DIR/out"
ISO_DIR="$WORK/iso"
MNT="$WORK/mnt"
CHROOT="$WORK/chroot"
BASE_ISO="$WORK/base.iso"

cleanup() {
  set +e
  mountpoint -q "$CHROOT/dev/pts" && umount -lf "$CHROOT/dev/pts"
  mountpoint -q "$CHROOT/dev" && umount -lf "$CHROOT/dev"
  mountpoint -q "$CHROOT/proc" && umount -lf "$CHROOT/proc"
  mountpoint -q "$CHROOT/sys" && umount -lf "$CHROOT/sys"
  mountpoint -q "$MNT" && umount -lf "$MNT"
}
trap cleanup EXIT

mkdir -p "$WORK" "$OUT" "$ISO_DIR" "$MNT"

if [[ ! -f "$BASE_ISO" ]]; then
  echo "Downloading base Ubuntu ISO..."
  wget -O "$BASE_ISO" "$BASE_ISO_URL"
fi

if [[ -n "${BASE_ISO_SHA256:-}" ]]; then
  echo "Verifying SHA256..."
  echo "$BASE_ISO_SHA256  $BASE_ISO" | sha256sum -c -
else
  echo "WARNING: BASE_ISO_SHA256 is empty; skipping hash verification. Add it to birdvirus.conf for reproducible builds."
fi

echo "Extracting ISO..."
rm -rf "$ISO_DIR" "$CHROOT"
mkdir -p "$ISO_DIR" "$CHROOT" "$MNT"
mount -o loop "$BASE_ISO" "$MNT"
rsync -a --exclude=/casper/filesystem.squashfs "$MNT/" "$ISO_DIR/"
unsquashfs -d "$CHROOT" "$MNT/casper/filesystem.squashfs"
umount "$MNT"

# Apply filesystem overlay
echo "Applying BirdVirus overlay..."
rsync -a "$ROOT_DIR/overlay/" "$CHROOT/"

# Make sure configured wallpaper is present
install -D -m 0644 "$ROOT_DIR/assets/$WALLPAPER" "$CHROOT/usr/share/backgrounds/birdvirus/$WALLPAPER"

# Chroot customization
echo "Running chroot customization..."
mount --bind /dev "$CHROOT/dev"
mount --bind /dev/pts "$CHROOT/dev/pts"
mount -t proc proc "$CHROOT/proc"
mount -t sysfs sys "$CHROOT/sys"
cp /etc/resolv.conf "$CHROOT/etc/resolv.conf"

chroot "$CHROOT" /bin/bash -eux <<'CHROOT_EOF'
export DEBIAN_FRONTEND=noninteractive
apt-get update
# Keep this minimal for now. Add packages later in docs/packages.txt or this list.
apt-get install -y neofetch curl ca-certificates
# Compile GNOME schema overrides so wallpaper default applies.
glib-compile-schemas /usr/share/glib-2.0/schemas || true
apt-get clean
rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*
CHROOT_EOF

cleanup
trap - EXIT

# Update manifest
echo "Generating package manifests..."
chroot "$CHROOT" dpkg-query -W --showformat='${Package} ${Version}\n' > "$ISO_DIR/casper/filesystem.manifest"
cp "$ISO_DIR/casper/filesystem.manifest" "$ISO_DIR/casper/filesystem.manifest-desktop"

# Rebuild squashfs
echo "Rebuilding SquashFS..."
rm -f "$ISO_DIR/casper/filesystem.squashfs"
mksquashfs "$CHROOT" "$ISO_DIR/casper/filesystem.squashfs" -comp xz -b 1048576 -Xdict-size 100% -noappend
printf "$(du -sx --block-size=1 "$CHROOT" | cut -f1)" > "$ISO_DIR/casper/filesystem.size"

# Update checksums
cd "$ISO_DIR"
find . -type f -print0 | xargs -0 md5sum | grep -v './md5sum.txt' > md5sum.txt

# Rebuild bootable ISO
echo "Creating ISO..."
cd "$ROOT_DIR"
if [[ -f "$ISO_DIR/boot/grub/i386-pc/eltorito.img" ]]; then
  xorriso -as mkisofs \
    -r -V "$ISO_LABEL" \
    -o "$OUT/$OUTPUT_ISO" \
    -J -joliet-long -l \
    -b boot/grub/i386-pc/eltorito.img \
    -c boot.catalog \
    -no-emul-boot -boot-load-size 4 -boot-info-table \
    -eltorito-alt-boot \
    -e EFI/boot/bootx64.efi \
    -no-emul-boot \
    -isohybrid-gpt-basdat \
    "$ISO_DIR"
else
  # Fallback for newer Ubuntu ISO layouts.
  xorriso -as mkisofs \
    -r -V "$ISO_LABEL" \
    -o "$OUT/$OUTPUT_ISO" \
    -J -joliet-long -l \
    -eltorito-alt-boot \
    -e EFI/boot/bootx64.efi \
    -no-emul-boot \
    -isohybrid-gpt-basdat \
    "$ISO_DIR"
fi

sha256sum "$OUT/$OUTPUT_ISO" | tee "$OUT/$OUTPUT_ISO.sha256"
echo "Done: $OUT/$OUTPUT_ISO"
