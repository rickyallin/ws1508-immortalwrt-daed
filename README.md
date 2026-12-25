# 迅雷赚钱宝 Pro (WS1508) ImmortalWrt 24.10 + 大鹅 (Daed) 精简固件编译工程

专为 **迅雷赚钱宝二代 / Pro（WS1508，晶晨 S805 / 4核 1.5GHz / 512MB RAM / 4GB eMMC 或 iNAND / 百兆 RMII 网口）** 定制的 **ImmortalWrt 24.10（Linux 6.6）** 极简固件编译仓库，完整解决 32 位 ARMv7 平台运行大鹅 **Daed** 的内核 BTF/eBPF/XDP 依赖、32 位 BPF JIT 回调与 `ARRAY_OF_MAPS` 查表兼容问题，**一次编译同时产出 `USB_Burning_Tool` 线刷直刷包和 U 盘启动包**。

> [!WARNING]
> **硬件闪存版本重要提示（刷前必看，切勿刷错！）**
>
> 本仓库产出的 **线刷直刷包（`*-burn-*.img`）仅适用于 eMMC / iNAND 闪存版 WS1508**，**不适用于纯 Raw NAND（TSOP48 / MTD 颗粒）版 WS1508**！
>
> | WS1508 闪存版本 | 闪存形态 / 系统识别 | 本固件兼容性 |
> | :--- | :--- | :--- |
> | **eMMC / iNAND 版**（如三星 `KLM4G1FEPD` / `4FPD3R`、闪迪 iNAND、东芝/海力士 BGA153 4GB eMMC） | 走 MMC 协议，Linux 识别为 `/dev/mmcblk1`（含 `mmcblk1boot0/1`），`/proc/mtd` 为空 | **完全支持**：支持 `USB_Burning_Tool` 线刷直刷机载 4GB 闪存，并支持 U 盘双启动 |
> | **纯 Raw NAND 版**（无内置 FTL 控制器，通常为 TSOP48 封装或走晶晨 `aml_nftl` / `/dev/mtd*`） | 走 Raw NAND 协议，无 `/dev/mmcblk1` 块设备 | **不支持线刷直刷**：本线刷包 U-Boot 与 Linux 6.6 内核不含 Raw NAND 驱动，强行线刷会导致烧录报错或无法启动（纯 Raw NAND 机型请使用专用 NAND U-Boot 底包 + U 盘引导方案） |
>
> **如何快速判断自己的 WS1508 是 eMMC/iNAND 还是纯 Raw NAND？**
> - 若你的机器**之前能直接用 `USB_Burning_Tool` 线刷直刷其他 eMMC/玩客云风格 OpenWrt 固件（例如“蓝蓝”等直刷包）并从机载闪存正常启动**，说明它走的是 **eMMC / iNAND 协议**，可以直接刷本固件；
> - 也可在已开机系统执行 `cat /sys/block/mmcblk*/device/name`（看到如 `4FPD3R` / `SEM04G` 等即确认为 eMMC/iNAND），或拆机观察主板上闪存颗粒封装（正方形 **BGA153** 多为 eMMC/iNAND，长方形两侧引脚 **TSOP48** 为纯 Raw NAND）。

---

## 本工程的核心特性与针对性修复

1. **硬件 100% 对齐实测 WS1508（eMMC / iNAND 版）**
   - 直接复用了在实机验证通过的 WS1508 专属 `uboot-ws1508/` 底包（含 512MB 适配的 `DDR.USB`、`UBOOT_COMP.USB`、`bootloader.img`、`resource.img`）。
   - 设备树 `meson8b-ws1508.dts` 精确配置了 **百兆 RMII 网口**（`phy-mode = "rmii"`、`eth_rmii_pins`，已移除无效 PHY IRQ 告警）、8-bit eMMC HS200、USB OTG/Host 与三色状态灯。
   - 优化 `boot.scr` 内核加载地址（`kernel_loadaddr=0x04000000`、`dtb_loadaddr=0x0c000000`），避免开启 BTF 后 `uImage` 体积增大在 512MB 内存上发生地址重叠。
2. **原生支持大鹅 `daed`（已修复两项 Linux 6.6 32 位 ARM 内核级 Bug）**
   - Linux 6.6 内核完整开启：`CONFIG_DEBUG_INFO_BTF=y`、`CONFIG_BPF_SYSCALL=y`、`CONFIG_BPF_JIT=y`、`CONFIG_CGROUP_BPF=y`、`CONFIG_BPF_EVENTS=y`、`CONFIG_KPROBES=y`、`CONFIG_XDP_SOCKETS=y`、`CONFIG_NETFILTER_EGRESS=y`。
   - **内核补丁 `906`**：为 32 位 ARMv7 BPF JIT 增加子程序与回调支持（`bpf_loop` / `bpf_timer_set_callback`），使 `daed` 全部 19 个 eBPF 程序原生 JIT 编译运行。
   - **内核补丁 `907`**：修复 Linux 6.6 `kernel/bpf/arraymap.c` 在 32 位架构下 `BPF_MAP_TYPE_ARRAY_OF_MAPS` 查表步长（8 字节）与写入步长（4 字节）不匹配导致 Daed 查询 `geoip:cn` 失败并丢弃外网流量的上游内核 Bug。
   - 自动修复 ImmortalWrt 24.10 官方 `daed` 在 32 位 ARM (`GO_ARCH=arm`) 编译时 `trace` eBPF 报错的问题，并预置 **Loyalsoldier 完整版** `geoip.dat` / `geosite.dat`（开箱支持 `geosite:apple-cn` 等默认规则）。
   - 预装 **双代理插件（二选一单独运行，请勿同时开启）**：
     - **`daed`**（默认开启）+ 定制版 `luci-app-daed`（菜单名为「大鹅Daed」，`基本设置` 旁直接点 `主页` 进入面板）+ `daed-geoip` + `daed-geosite` + `kmod-sched-bpf` + `kmod-xdp-sockets-diag` + `kmod-veth`；
     - **`luci-app-homeproxy`**（默认关闭）+ `luci-i18n-homeproxy-zh-cn` + **`sing-box`（full 版）** + `kmod-nft-tproxy` + `kmod-tun` + `kmod-inet-diag` + `kmod-netlink-diag` + `ucode-mod-digest`（已预设 `ipv6_support='0'` 适配旁路由）。
   - **Argon 主题品牌显示**：登录页与侧边栏显示为 **`Xunlei WS1508`**（底层主机名保持 RFC 1123 规范的 `Xunlei-WS1508`）。
3. **根治“内网通、外网不通”与旁路由冲突**
   - **彻底剔除 `turboacc` / SFE / Flow Offloading**，并关闭 `fw4` 的 `fullcone` / `drop_invalid`、为 LAN 区域开启 `masq_allow_invalid='1'`、关闭 `dnsmasq` 的 `dns_redirect` 53 端口劫持与 `send_redirects`，杜绝防火墙/DNS 与 Daed 透明代理冲突。
   - **极度精简插件**：仅保留基础网络、Argon 主题、中文 LuCI、Daed、ttyd 终端、ZRAM Swap、磁盘扩容与基础网络排障工具，杜绝多代理/多 DNS 冲突与 512MB OOM。
   - **自动开启 256MB ZRAM Swap** + **开机自动关闭 `stmmac` 网卡 EEE 节能**（防止 S805 百兆网卡长时间运行假死）。
4. **智能双启动 + 在线首次自动扩容**
   - 内置 `boot.scr` 优先尝试从 U 盘启动（`/dev/sda2`），未插启动 U 盘时自动从机载 4GB eMMC 闪存启动（`/dev/mmcblk1p2`）。
   - 根分区镜像已启用 ext4 `resize_inode`，首次开机自动在线扩容至 100%（约 3.3GB 可用空间）。

---

## 一、云端一键编译步骤（GitHub Actions 免费构建）

1. 登录 [GitHub](https://github.com/)，点击右上角 **`+` → `New repository`**，创建一个新仓库（例如 `ws1508-immortalwrt-daed`，公开或私有均可）。
2. 将本目录（`ws1508-immortalwrt-daed` 内的全部文件和文件夹，**注意必须包含隐藏目录 `.github`**）上传到该仓库的 `main` 分支：
   - **方式 1（命令行推荐）**：安装 Git 后在本目录执行：
     ```bash
     git init -b main
     git add .
     git commit -m "init ws1508 immortalwrt 24.10 daed"
     git remote add origin https://github.com/<你的用户名>/ws1508-immortalwrt-daed.git
     git push -u origin main
     ```
   - **方式 2（网页/GitHub Desktop）**：使用 GitHub Desktop 导入本目录并 Publish 到 GitHub（网页直接拖拽容易漏掉 `.github` 隐藏文件夹，**不建议用浏览器拖拽**）。
3. 打开仓库页面顶部 **`Actions`** 选项卡 → 若提示开启 Workflows 请点击启用 → 左侧选择 **`Build WS1508 ImmortalWrt 24.10 + Daed`** → 点击右侧 **`Run workflow`** 按钮触发编译。
   - 可选项 `enable_dae_cli`：默认关闭（仅装带 Web 面板的 `daed`）；若你还想额外保留纯命令行版 `dae` 备选，可勾选为 `true`。
4. 等待约 **60–110 分钟** 编译完成后，在仓库右侧 **`Releases`**（或本次运行页面底部的 **Artifacts**）下载成品压缩包：
   - **`ws1508-immortalwrt-24.10-daed-burn-YYYYMMDD.img.gz`**：线刷直刷包
   - **`ws1508-immortalwrt-24.10-daed-usb-YYYYMMDD.img.gz`**：U 盘启动包
   - **`SHA256SUMS.txt`**：文件 SHA256 校验值

---

## 二、刷机方法

> 下载后请先用 7-Zip / WinRAR 将 `.img.gz` 解压为 `.img` 文件，再按对应方式刷写。建议先把解压后的文件放到 `D:\WS1508\` 目录方便管理。

### 方式 1：线刷直刷机载 4GB 闪存（推荐）

1. 在电脑上打开 **Amlogic USB_Burning_Tool**（建议 2.1.6 / 2.2.0 版本）。
2. 点击 **`文件 → 导入烧录包`**，选择解压出来的 **`ws1508-immortalwrt-24.10-daed-burn-*.img`**。
3. 右侧烧录配置建议勾选：**`擦除 flash`（普通擦除）** + **`擦除 bootloader`**。
4. 点击 **`开始`**。
5. 使用双公头 USB 线连接电脑 USB 口与 WS1508 的 USB 口，**按住 WS1508 机身复位孔（或短接点）不放再插上电源**，待软件识别出现“连接成功”并开始读条后即可松手。
6. 等待进度条到达 **100%（烧录成功）**，点击 **`停止`**，拔掉 USB 线与电源。
7. 插上网线重新通电开机。**首次开机约 1–2 分钟会自动执行一次磁盘扩容并自动重启**（期间请勿断电！），重启后蓝灯常亮即进入系统。

### 方式 2：U 盘启动包使用步骤

> **前提**：你的 WS1508 机载闪存中需先刷入过**方式 1 的线刷包**（因为机载 `boot.scr` 已内置“优先引导 U 盘、无启动 U 盘回退机载闪存”的双启动逻辑）。

1. 准备一个 **4GB 及以上** 的 USB 2.0/3.0 优质 U 盘（会清空 U 盘内所有数据，请提前备份）。
2. 使用 **Rufus** 或 **BalenaEtcher**，选择解压后的 **`ws1508-immortalwrt-24.10-daed-usb-*.img`**，将其完整写入 U 盘。
3. WS1508 断电，将写好系统的 U 盘插到 WS1508 的 USB 口，再通电开机。
4. 首次开机同样会在 1–2 分钟内自动将 U 盘根分区扩容至 100% 并自动重启。
5. 以后需要切换系统非常方便：**插着启动 U 盘开机 = 跑 U 盘系统；拔掉 U 盘开机 = 跑机载 4GB 闪存系统**。

---

## 三、首次登录与已预置旁路由配置（插主路由即用）

- **默认后台地址**：`http://192.168.2.188`（默认 **Argon 主题**）
- **默认用户名**：`root`（默认空密码，登录后请在 `系统 → 管理权` 设置密码）
- **已预置旁路由参数**（无需繁琐手改，直接接主路由 LAN 口即可登录）：
  - LAN 静态 IPv4：`192.168.2.188` / `255.255.255.0`，默认网关 `192.168.2.1`，DNS `192.168.2.1` / `223.5.5.5`（如主路由不是 `192.168.2.1`，登录后在 `网络 → 接口 → LAN` 修改网关即可）；
  - 已关闭动态 IPv4 DHCP（勾选忽略此接口）并彻底禁用 IPv6（`RA` / `DHCPv6` / `NDP` / `odhcpd` / 防火墙 IPv6 均已关闭）；
  - 防火墙已按旁路由最佳实践预设（LAN 放行 + 动态伪装 + MSS 钳制，软件/硬件流量分载保持关闭）；
  - `系统 → 软件包` 已预配国内 **南京大学 ImmortalWrt 24.10 镜像源**并修正签名校验，点 **`更新列表`** 即可直接搜装 `HomeProxy` 等插件。

---

## 四、大鹅（Daed）启用与配置指南

1. 登录 `http://192.168.2.188` 后，在左侧点击 **`服务 → 大鹅Daed`**（大鹅后台已默认自启）。
2. 在顶部 **`基本设置`** 旁边直接点击 **`主页`**，即可在当前页面内嵌进入 Daed 控制面板（首次按提示创建管理员账号密码登录）。
3. 在 Daed 面板中：
   - **导入订阅 / 节点**：添加机场订阅并将其拖入代理分组（如 `proxy`）。
   - **配置全局设置（核心）**：
     - **LAN 接口（局域网接口）**：选择 **`br-lan`**（WS1508 单臂旁路由必选）；
     - **WAN 接口**：旁路由仅代理局域网设备可**留空**，若本机也要走代理则填 **`auto`**；
     - **群组选路策略**：建议将 `proxy` 群组策略改为 **`min_moving_avg`**（或 `min`），Daed 会自动定时探测节点延迟并优选节点；
     - **512MB 内存建议**：保持精简规则，Loyalsoldier 完整版 GeoIP / GeoSite 已预置在 `/usr/share/daed/`，无需重复下载。
   - 点击右上角开关启动 `daed` 核心，状态变绿即表示 eBPF 透明代理已成功挂载！
- **双代理切换提醒（重要）**：`daed` 与 `HomeProxy` 请**二选一单独运行，切勿同时开启**：
  - 使用 **HomeProxy**：先在 `服务 → 大鹅Daed → 基本设置` 取消勾选 **启用** 并保存应用，再到 `服务 → HomeProxy` 配置节点并启用；
  - 切回 **大鹅Daed**：先在 `服务 → HomeProxy` 关闭主节点并保存应用（会自动清理 `fw4` 规则与 `dnsmasq` 配置），再到 `服务 → 大鹅Daed → 基本设置` 勾选 **启用** 并保存应用。
4. **客户端接入旁路由**：
   - **单设备测试（推荐先测）**：在手机或电脑网络设置中，将 **网关（路由器）** 和 **DNS** 均设为 **`192.168.2.188`**，测试国内外网站分流是否正常。
   - **全屋接管**：测试稳定后，可在主路由的 DHCP 设置中，将默认网关和 DNS 指向 `192.168.2.188`。

---

## 五、常用验证与排障命令（SSH 或 LuCI `服务 → 终端`）

```bash
# 1. 验证内核 BTF 与 eBPF JIT 是否已正常启用（必须看到 vmlinux 文件和 1）
ls -lh /sys/kernel/btf/vmlinux
cat /proc/sys/net/core/bpf_jit_enable

# 2. 验证 daed 服务状态与日志
/etc/init.d/daed status
tail -n 50 /var/log/daed/daed.log

# 3. 查看内存与 ZRAM Swap 占用（确保未发生 OOM）
free -h
swapon -s

# 4. 查看磁盘扩容是否成功（/ 应接近 3.4G 或 U 盘总容量）
df -h

# 5. 检查百兆网卡协商状态与 EEE 是否已关闭
ethtool eth0 | grep -E "Speed|Duplex|Link"
ethtool --show-eee eth0
```
