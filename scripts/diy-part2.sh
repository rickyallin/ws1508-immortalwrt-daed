#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OPENWRT_DIR="${1:-$PWD}"

echo "=== [diy-part2] Applying ARMv7 daed build fixes & WS1508 rootfs overlay ==="

# 1. Fix daed compilation on 32-bit ARM (GO_ARCH=arm)
# Upstream daeuniverse/dae explicitly lists 'arm' in TRACE_UNSUPPORTED_GOARCH
# ("no member named 'uregs' in 'struct pt_regs'"), and dae-wing officially builds
# with -tags=embedallowed (without the optional CLI 'trace' debug tag).
DAED_MK="$OPENWRT_DIR/feeds/packages/net/daed/Makefile"
if [ ! -f "$DAED_MK" ]; then
  echo "ERROR: $DAED_MK not found! Did feeds update/install run?" >&2
  exit 1
fi

sed -i 's/GO_PKG_TAGS:=embedallowed,trace/GO_PKG_TAGS:=embedallowed/g' "$DAED_MK"
sed -i '/go generate .*trace\/trace\.go/d' "$DAED_MK"

echo "Patched $DAED_MK:"
grep -nE "GO_PKG_TAGS|go generate" "$DAED_MK"

if grep -q "trace/trace\.go" "$DAED_MK" || grep -q "embedallowed,trace" "$DAED_MK"; then
  echo "ERROR: Failed to patch trace target out of $DAED_MK" >&2
  exit 1
fi

# 2. Apply the same ARM32 trace fix to standalone 'dae' package (in case user enables it)
DAE_MK="$OPENWRT_DIR/feeds/packages/net/dae/Makefile"
if [ -f "$DAE_MK" ]; then
  sed -i 's/^GO_PKG_TAGS:=trace$/GO_PKG_TAGS:=/g' "$DAE_MK"
  sed -i '/go generate .*trace\/trace\.go/d' "$DAE_MK"
  echo "Patched $DAE_MK for ARM32 compatibility as well."
fi

# 3. Copy WS1508 rootfs overlay (smart resize.sh, EEE disable, sysctl, uci-defaults)
mkdir -p "$OPENWRT_DIR/files"
cp -a "$REPO_ROOT/files/." "$OPENWRT_DIR/files/"
chmod 0755 "$OPENWRT_DIR/files/root/resize.sh"
chmod 0755 "$OPENWRT_DIR/files/etc/uci-defaults/99-ws1508-init"
chmod 0644 "$OPENWRT_DIR/files/etc/rc.local"
chmod 0644 "$OPENWRT_DIR/files/etc/sysctl.d/99-ws1508-daed.conf"

echo "=== [diy-part2] Done ==="
