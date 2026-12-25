#!/usr/bin/env bash
set -euo pipefail

OPENWRT_DIR="${1:-$PWD}"
CFG="$OPENWRT_DIR/.config"

echo "=== [verify-config] Checking host LLVM BPF tools & resolved .config ==="

for tool in clang llc llvm-dis opt llvm-strip; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "ERROR: Host LLVM tool '$tool' not found in PATH!" >&2
    exit 1
  fi
done
clang --version | head -n 1

REQUIRED=(
  "CONFIG_TARGET_amlogic=y"
  "CONFIG_TARGET_amlogic_meson8b=y"
  "CONFIG_TARGET_amlogic_meson8b_DEVICE_thunder-ws1508=y"
  "CONFIG_USE_LLVM_HOST=y"
  "CONFIG_KERNEL_DEBUG_INFO=y"
  "CONFIG_KERNEL_DEBUG_INFO_BTF=y"
  "CONFIG_KERNEL_BPF_EVENTS=y"
  "CONFIG_KERNEL_KPROBES=y"
  "CONFIG_KERNEL_XDP_SOCKETS=y"
  "CONFIG_PACKAGE_daed=y"
  "CONFIG_PACKAGE_daed-geoip=y"
  "CONFIG_PACKAGE_daed-geosite=y"
  "CONFIG_PACKAGE_luci-app-daed=y"
  "CONFIG_PACKAGE_luci-app-homeproxy=y"
  "CONFIG_PACKAGE_luci-i18n-homeproxy-zh-cn=y"
  "CONFIG_PACKAGE_sing-box=y"
  "CONFIG_PACKAGE_kmod-nft-tproxy=y"
  "CONFIG_PACKAGE_kmod-tun=y"
  "CONFIG_PACKAGE_kmod-inet-diag=y"
  "CONFIG_PACKAGE_kmod-netlink-diag=y"
  "CONFIG_PACKAGE_ucode-mod-digest=y"
  "CONFIG_PACKAGE_dnsmasq-full=y"
  "CONFIG_PACKAGE_luci-theme-argon=y"
  "CONFIG_PACKAGE_luci-app-argon-config=y"
  "CONFIG_PACKAGE_kmod-sched-core=y"
  "CONFIG_PACKAGE_kmod-sched-bpf=y"
  "CONFIG_PACKAGE_kmod-xdp-sockets-diag=y"
  "CONFIG_PACKAGE_kmod-veth=y"
  "CONFIG_PACKAGE_zram-swap=y"
  "CONFIG_PACKAGE_ethtool=y"
)

FAILED=0
for item in "${REQUIRED[@]}"; do
  if grep -qx "$item" "$CFG"; then
    echo "  [OK] $item"
  else
    echo "  [MISSING] $item" >&2
    FAILED=1
  fi
done

FORBIDDEN=(
  "CONFIG_KERNEL_DEBUG_INFO_REDUCED=y"
  "CONFIG_PACKAGE_luci-app-turboacc=y"
  "CONFIG_PACKAGE_kmod-shortcut-fe=y"
  "CONFIG_PACKAGE_libustream-mbedtls=y"
  "CONFIG_PACKAGE_sing-box-tiny=y"
)

for item in "${FORBIDDEN[@]}"; do
  if grep -qx "$item" "$CFG"; then
    echo "  [FORBIDDEN] $item must NOT be set!" >&2
    FAILED=1
  else
    echo "  [OK] not set: $item"
  fi
done

if [ "$FAILED" -ne 0 ]; then
  echo "ERROR: Configuration sanity check failed! Aborting before compile." >&2
  exit 1
fi

echo "=== [verify-config] All checks passed! Safe to compile. ==="
