#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OPENWRT_DIR="${1:-$PWD}"

echo "=== [diy-part1] Installing Amlogic Meson8b (WS1508) Linux 6.6 target into $OPENWRT_DIR ==="

TARGET_DIR="$OPENWRT_DIR/target/linux/amlogic"
rm -rf "$TARGET_DIR"
mkdir -p "$TARGET_DIR"
cp -a "$REPO_ROOT/target-amlogic/." "$TARGET_DIR/"

# Fetch base Linux 6.6 kernel configs for amlogic/meson8b from coolsnowwolf/lede
echo "Fetching base amlogic/meson8b config-6.6 from coolsnowwolf/lede..."
curl -fsSL --retry 5 \
  "https://raw.githubusercontent.com/coolsnowwolf/lede/master/target/linux/amlogic/config-6.6" \
  -o "$TARGET_DIR/config-6.6"
curl -fsSL --retry 5 \
  "https://raw.githubusercontent.com/coolsnowwolf/lede/master/target/linux/amlogic/meson8b/config-6.6" \
  -o "$TARGET_DIR/meson8b/config-6.6"

# Clean any conflicting flags and ensure required daed eBPF/BPF_JIT/USB-boot built-ins are enabled
sed -i -E \
  -e '/^(# )?CONFIG_DEBUG_INFO_REDUCED([ =].*)?$/d' \
  -e '/^(# )?CONFIG_NETFILTER_EGRESS([ =].*)?$/d' \
  -e '/^(# )?CONFIG_BPF_JIT([ =].*)?$/d' \
  -e '/^(# )?CONFIG_BPF_SYSCALL([ =].*)?$/d' \
  -e '/^(# )?CONFIG_NET_CLS_ACT([ =].*)?$/d' \
  "$TARGET_DIR/meson8b/config-6.6"

cat <<'EOF' >> "$TARGET_DIR/meson8b/config-6.6"

# --- WS1508 + daed eBPF / BTF / XDP / USB-boot kernel built-ins ---
CONFIG_BPF=y
CONFIG_BPF_SYSCALL=y
CONFIG_BPF_JIT=y
CONFIG_BPF_JIT_DEFAULT_ON=y
CONFIG_CGROUP_BPF=y
CONFIG_NETFILTER_EGRESS=y
CONFIG_NET_CLS_ACT=y
CONFIG_USB=y
CONFIG_USB_DWC2=y
CONFIG_USB_STORAGE=y
CONFIG_SCSI=y
CONFIG_BLK_DEV_SD=y
CONFIG_EXT4_FS=y
EOF

chmod +x "$TARGET_DIR/image/gen_aml_emmc_img.sh"
chmod +x "$TARGET_DIR/meson8b/base-files/lib/preinit/79_move_config"

echo "=== [diy-part1] Target target/linux/amlogic ready ==="
