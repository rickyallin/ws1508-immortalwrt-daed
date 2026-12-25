#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OPENWRT_DIR="${1:-$PWD}"
OUT_DIR="${2:-$REPO_ROOT/release}"
DATE_TAG="$(date +'%Y%m%d')"

mkdir -p "$OUT_DIR"

echo "=== [pack-images] Locating compiled WS1508 disk image ==="
TARGET_BIN="$OPENWRT_DIR/bin/targets/amlogic/meson8b"
SRC_IMG_GZ="$(find "$TARGET_BIN" -maxdepth 1 -name '*thunder-ws1508*ext4-emmc.img.gz' | head -n 1)"

if [ -z "$SRC_IMG_GZ" ] || [ ! -f "$SRC_IMG_GZ" ]; then
  echo "ERROR: Could not find WS1508 emmc.img.gz in $TARGET_BIN" >&2
  ls -la "$TARGET_BIN" >&2 || true
  exit 1
fi
echo "Found built image: $SRC_IMG_GZ"

# 1. Verify compiled Linux kernel .config for BTF/BPF/XDP
KCFG="$(find "$OPENWRT_DIR/build_dir" -maxdepth 4 -path '*/linux-amlogic_meson8b/linux-6.6*/.config' | head -n 1 || true)"
if [ -n "$KCFG" ] && [ -f "$KCFG" ]; then
  cp -f "$KCFG" "$OUT_DIR/ws1508-kernel-6.6.config"
  echo "=== Verifying built Linux 6.6 kernel config for daed ==="
  for flag in CONFIG_DEBUG_INFO_BTF=y CONFIG_BPF_SYSCALL=y CONFIG_BPF_JIT=y CONFIG_CGROUP_BPF=y CONFIG_XDP_SOCKETS=y CONFIG_KPROBES=y CONFIG_BPF_EVENTS=y; do
    if grep -qx "$flag" "$KCFG"; then
      echo "  [OK] $flag"
    else
      echo "  [WARN/FAIL] $flag missing in built kernel .config!" >&2
      exit 1
    fi
  done
fi

# 2. Unpack disk image, verify boot partition, and rebuild rootfs ext4 with resize_inode
#    so both internal eMMC (3.4GB) and USB drives (up to 64GB) expand online cleanly on first boot.
WORK_DIR="$(mktemp -d)"
LOOP_DEV=""
BOOT_MNT=""
ROOT_MNT=""
cleanup() {
  set +e
  if [ -n "$BOOT_MNT" ] && mountpoint -q "$BOOT_MNT"; then
    sudo umount "$BOOT_MNT"
  fi
  if [ -n "$ROOT_MNT" ] && mountpoint -q "$ROOT_MNT"; then
    sudo umount "$ROOT_MNT"
  fi
  if [ -n "$LOOP_DEV" ]; then
    sudo losetup -d "$LOOP_DEV"
  fi
  sudo rm -rf "$WORK_DIR"
}
trap cleanup EXIT

DISK_IMG="$WORK_DIR/ws1508.img"
gunzip -c "$SRC_IMG_GZ" > "$DISK_IMG"

LOOP_DEV="$(sudo losetup --find --show --partscan "$DISK_IMG")"
sleep 1
if [ ! -b "${LOOP_DEV}p1" ] || [ ! -b "${LOOP_DEV}p2" ]; then
  sudo partprobe "$LOOP_DEV" || true
  sleep 1
fi

# Sanity check boot partition contents (boot.scr, uImage, ws1508.dtb)
BOOT_MNT="$WORK_DIR/boot_mnt"
mkdir -p "$BOOT_MNT"
sudo mount -o ro "${LOOP_DEV}p1" "$BOOT_MNT"
echo "=== Boot partition contents ==="
ls -lh "$BOOT_MNT"
for req in boot.scr uImage ws1508.dtb; do
  if [ ! -f "$BOOT_MNT/$req" ]; then
    echo "ERROR: Required boot file '$req' missing from boot partition!" >&2
    exit 1
  fi
done
sudo umount "$BOOT_MNT"

# Rebuild ext4 rootfs with resize_inode (reserved GDT up to 64G) while preserving all permissions/xattrs
echo "=== Rebuilding rootfs ext4 with resize_inode (up to 64GB online resize) ==="
ROOT_MNT="$WORK_DIR/root_mnt"
ROOT_STAGE="$WORK_DIR/root_stage"
mkdir -p "$ROOT_MNT" "$ROOT_STAGE"
sudo mount -o ro "${LOOP_DEV}p2" "$ROOT_MNT"
sudo cp -a "$ROOT_MNT/." "$ROOT_STAGE/"
sudo umount "$ROOT_MNT"

sudo mkfs.ext4 -F -q -b 4096 -L rootfs -O resize_inode -E resize=64G -d "$ROOT_STAGE" "${LOOP_DEV}p2"
e2_rc=0
sudo e2fsck -fy "${LOOP_DEV}p2" || e2_rc=$?
if [ "$e2_rc" -gt 1 ]; then
  echo "ERROR: e2fsck failed with exit code $e2_rc" >&2
  exit "$e2_rc"
fi
sudo tune2fs -l "${LOOP_DEV}p2" | grep -E 'Filesystem features|Reserved GDT|Block count|Block size'
sudo sync

# Convert boot & rootfs partitions to Android sparse images for Amlogic USB_Burning_Tool
PACK_DIR="$WORK_DIR/burn_pack"
mkdir -p "$PACK_DIR"

if [ -d "$REPO_ROOT/uboot-ws1508" ] && [ -f "$REPO_ROOT/uboot-ws1508/bootloader.img" ]; then
  echo "Using hardware-verified WS1508 U-Boot base from uboot-ws1508/..."
  cp -a "$REPO_ROOT/uboot-ws1508/." "$PACK_DIR/"
else
  echo "Downloading fallback eMMC.burn.img from hzyitc/u-boot..."
  curl -fsSL --retry 5 \
    "https://github.com/hzyitc/u-boot/releases/download/build-20221028-0940/eMMC.burn.img" \
    -o "$WORK_DIR/eMMC.burn.img"
  curl -fsSL --retry 5 \
    "https://github.com/hzyitc/AmlImg/releases/download/v0.3.1/AmlImg_v0.3.1_linux_amd64" \
    -o "$WORK_DIR/AmlImg"
  chmod +x "$WORK_DIR/AmlImg"
  "$WORK_DIR/AmlImg" unpack "$WORK_DIR/eMMC.burn.img" "$PACK_DIR/"
fi

# Download AmlImg tool if not already present
if [ ! -x "$WORK_DIR/AmlImg" ]; then
  curl -fsSL --retry 5 \
    "https://github.com/hzyitc/AmlImg/releases/download/v0.3.1/AmlImg_v0.3.1_linux_amd64" \
    -o "$WORK_DIR/AmlImg"
  chmod +x "$WORK_DIR/AmlImg"
fi

echo "Converting boot and rootfs partitions to sparse images..."
sudo img2simg "${LOOP_DEV}p1" "$PACK_DIR/boot.simg"
sudo img2simg "${LOOP_DEV}p2" "$PACK_DIR/rootfs.simg"
sudo chown "$(id -u):$(id -g)" "$PACK_DIR/boot.simg" "$PACK_DIR/rootfs.simg"

sudo losetup -d "$LOOP_DEV"
LOOP_DEV=""

# 3. Compress updated USB boot image (with resize_inode enabled)
USB_IMG_GZ="$OUT_DIR/ws1508-immortalwrt-24.10-daed-homeproxy-usb-${DATE_TAG}.img.gz"
gzip -9 -c "$DISK_IMG" > "$USB_IMG_GZ"
echo "[1/2] Created USB boot image: $USB_IMG_GZ"

# 4. Pack USB_Burning_Tool eMMC burn image (.burn.img.gz)
cat <<'EOF' >> "$PACK_DIR/commands.txt"
PARTITION:boot:sparse:boot.simg
PARTITION:rootfs:sparse:rootfs.simg
EOF

BURN_IMG="$WORK_DIR/ws1508-immortalwrt-24.10-daed-homeproxy-burn-${DATE_TAG}.img"
"$WORK_DIR/AmlImg" pack "$BURN_IMG" "$PACK_DIR/"

BURN_IMG_GZ="$OUT_DIR/ws1508-immortalwrt-24.10-daed-homeproxy-burn-${DATE_TAG}.img.gz"
gzip -9 -c "$BURN_IMG" > "$BURN_IMG_GZ"
echo "[2/2] Created USB_Burning_Tool burn image: $BURN_IMG_GZ"

# Save manifest & SHA256SUMS
cp -f "$TARGET_BIN/"*.manifest "$OUT_DIR/" 2>/dev/null || true
(
  cd "$OUT_DIR"
  sha256sum ws1508-immortalwrt-24.10-daed-homeproxy-*.img.gz > SHA256SUMS.txt
)

echo "=== [pack-images] Release artifacts ==="
ls -lh "$OUT_DIR"
cat "$OUT_DIR/SHA256SUMS.txt"
