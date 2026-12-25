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

# 3. Ensure Linux 6.6 Kconfig resolves any (NEW) symbols cleanly via olddefconfig
# Prevents non-interactive syncconfig failures when merging LEDE meson8b config-6.6
# with ImmortalWrt 24.10 generic config-6.6 + BTF/KPROBES/XDP options.
KDEF_MK="$OPENWRT_DIR/include/kernel-defaults.mk"
if [ -f "$KDEF_MK" ] && ! grep -q "KERNEL_MAKE) olddefconfig" "$KDEF_MK"; then
  sed -i '/cp \$(LINUX_DIR)\/\.config\.set \$(LINUX_DIR)\/\.config\.prev; \\/{n;s/^\t}$/\t}\n\t\$(_SINGLE)\$(KERNEL_MAKE) olddefconfig/}' "$KDEF_MK"
  echo "Patched $KDEF_MK to run olddefconfig:"
  grep -n -C 2 "olddefconfig" "$KDEF_MK"
  if ! grep -q "KERNEL_MAKE) olddefconfig" "$KDEF_MK"; then
    echo "ERROR: Failed to patch olddefconfig into $KDEF_MK" >&2
    exit 1
  fi
fi

# 4. Customize luci-app-daed: rename menu to "大鹅Daed" & add embedded "主页" tab next to "基本设置"
LUCI_DAED_DIR="$OPENWRT_DIR/feeds/luci/applications/luci-app-daed"
if [ ! -d "$LUCI_DAED_DIR" ]; then
  echo "ERROR: $LUCI_DAED_DIR not found!" >&2
  exit 1
fi
cp -f "$REPO_ROOT/patches-luci/daed/luci-app-daed.json" "$LUCI_DAED_DIR/root/usr/share/luci/menu.d/luci-app-daed.json"
cp -f "$REPO_ROOT/patches-luci/daed/dashboard.js" "$LUCI_DAED_DIR/htdocs/luci-static/resources/view/daed/dashboard.js"
# Fix upstream config.js listen_addr lookup typo ('address' -> 'listen_addr') and title
sed -i "s/uci\.get(data\[0\], 'config', 'address')/uci.get(data[0], 'config', 'listen_addr')/g" \
  "$LUCI_DAED_DIR/htdocs/luci-static/resources/view/daed/config.js"
sed -i "s/new form\.Map('daed', _('daed')/new form.Map('daed', '大鹅Daed'/g" \
  "$LUCI_DAED_DIR/htdocs/luci-static/resources/view/daed/config.js"
echo "Customized luci-app-daed menu & added dashboard tab."

# 5. Customize luci-theme-argon display brand: render "Xunlei WS1508" (with space)
#    while keeping OS/SSH/DNS hostname RFC-1123 valid as "Xunlei-WS1508".
ARGON_TPL_DIR="$OPENWRT_DIR/feeds/luci/themes/luci-theme-argon/ucode/template/themes/argon"
if [ -d "$ARGON_TPL_DIR" ]; then
  for tpl in header.ut sysauth.ut header_login.ut; do
    f="$ARGON_TPL_DIR/$tpl"
    if [ ! -f "$f" ]; then
      echo "ERROR: $f not found!" >&2
      exit 1
    fi
    sed -i "s/const hostname = striptags(boardinfo?\.hostname ?? '?');/const _ws_host = striptags(boardinfo?.hostname ?? '?'); const hostname = (_ws_host === 'Xunlei-WS1508') ? 'Xunlei WS1508' : _ws_host;/g" "$f"
    if ! grep -q "Xunlei WS1508" "$f"; then
      echo "ERROR: Failed to patch brand display in $f" >&2
      exit 1
    fi
  done
  echo "Customized luci-theme-argon brand display to 'Xunlei WS1508'."
else
  echo "ERROR: $ARGON_TPL_DIR not found!" >&2
  exit 1
fi

# 6. Copy WS1508 rootfs overlay (smart resize.sh, EEE disable, sysctl, uci-defaults)
rm -rf "$OPENWRT_DIR/files"
mkdir -p "$OPENWRT_DIR/files"
cp -a "$REPO_ROOT/files/." "$OPENWRT_DIR/files/"
chmod 0755 "$OPENWRT_DIR/files/root/resize.sh"
chmod 0755 "$OPENWRT_DIR/files/etc/uci-defaults/zzz-99-ws1508-init"
chmod 0644 "$OPENWRT_DIR/files/etc/rc.local"
chmod 0644 "$OPENWRT_DIR/files/etc/sysctl.d/99-ws1508-daed.conf"

# 7. Bundle Loyalsoldier full geoip.dat & geosite.dat so daed default rules
#    (including geosite:apple-cn, geoip:cn, geoip:private) work out-of-the-box.
#    In OpenWrt, files/ overlays package-installed /usr/share/v2ray/*.dat cleanly,
#    and /usr/share/daed/{geoip,geosite}.dat symlinks point to ../v2ray/.
mkdir -p "$OPENWRT_DIR/files/usr/share/v2ray"
for dat in geoip.dat geosite.dat; do
  echo "Downloading Loyalsoldier $dat ..."
  curl -fsSL --retry 5 --retry-delay 3 \
    "https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/$dat" \
    -o "$OPENWRT_DIR/files/usr/share/v2ray/$dat"
  chmod 0644 "$OPENWRT_DIR/files/usr/share/v2ray/$dat"
  ls -lh "$OPENWRT_DIR/files/usr/share/v2ray/$dat"
  if [ "$(stat -c %s "$OPENWRT_DIR/files/usr/share/v2ray/$dat")" -lt 1000000 ]; then
    echo "ERROR: Downloaded $dat is unexpectedly small!" >&2
    exit 1
  fi
done

echo "=== [diy-part2] Done ==="
