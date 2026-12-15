# 迅雷赚钱宝 Pro (WS1508) ImmortalWrt 24.10 + 大鹅 (Daed) 精简固件编译工程

专为 **迅雷赚钱宝二代 / Pro（WS1508，晶晨 S805 / 4核 1.5GHz / 512MB RAM / 4GB eMMC 或 iNAND / 百兆 RMII 网口）** 定制的 **ImmortalWrt 24.10（Linux 6.6）** 极简固件编译仓库，完整解决 32 位 ARMv7 平台运行大鹅 **Daed** 的内核 BTF/eBPF/XDP 依赖与 512MB 内存稳定性问题，**一次编译同时产出 `USB_Burning_Tool` 线刷直刷包和 U 盘启动包**。

---

## 本工程的核心特性与针对性修复

1. **硬件 100% 对齐实测 WS1508**
   - 直接复用了在实机验证通过的 WS1508 专属 `uboot-ws1508/` 底包（含 512MB 适配的 `DDR.USB`、`UBOOT_COMP.USB`、`bootloader.img`、`resource.img`）。
   - 设备树 `meson8b-ws1508.dts` 精确配置了 **百兆 RMII 网口**（`phy-mode = "rmii"`、`eth_rmii_pins`）、8-bit eMMC HS200、USB OTG/Host 与三色状态灯。
   - 优化 `boot.scr` 内核加载地址（`kernel_loadaddr=0x04000000`、`dtb_loadaddr=0x0c000000`），避免开启 BTF 后 `uImage` 体积增大在 512MB 内存上发生地址重叠。
2. **原生支持大鹅 `daed`（开箱即用，不缺依赖、不缺核心）**
   - Linux 6.6 内核完整开启：`CONFIG_DEBUG_INFO_BTF=y`、`CONFIG_BPF_SYSCALL=y`、`CONFIG_BPF_JIT=y`、`CONFIG_CGROUP_BPF=y`、`CONFIG_BPF_EVENTS=y`、`CONFIG_KPROBES=y`、`CONFIG_XDP_SOCKETS=y`、`CONFIG_NETFILTER_EGRESS=y`。
   - 自动修复 ImmortalWrt 24.10 官方 `daed` 在 32 位 ARM (`GO_ARCH=arm`) 编译时 `trace` eBPF 报错的问题。
   - 预装 `daed` + `luci-app-daed`（含中文）+ `daed-geoip` + `daed-geosite` + `kmod-sched-bpf` + `kmod-xdp-sockets-diag` + `kmod-veth`。
3. **根治“用一段时间就内网通、外网不通”**
   - **彻底剔除 `turboacc` / SFE / Flow Offloading**，杜绝快转绕过 Netfilter 导致透明代理断流。
   - **极度精简插件**：仅保留基础网络、中文 LuCI、Daed、ttyd 终端、ZRAM Swap、磁盘扩容与基础网络排障工具，杜绝多代理/多 DNS 冲突与 512MB OOM。
   - **自动开启 256MB ZRAM Swap** + **开机自动关闭 `stmmac` 网卡 EEE 节能**（防止 S805 百兆网卡长时间运行假死）。
4. **智能双启动 + 智能首次扩容**
   - 内置 `boot.scr` 优先尝试从 U 盘启动（`/dev/sda2`），未插启动 U 盘时自动从机载 4GB 闪存启动（`/dev/mmcblk1p2`）。
   - 首次开机自动识别当前实际启动盘（机载闪存或 U 盘），自动将根分区扩容至 100% 并重启一次。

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

## 三、首次登录与旁路由配置（防断网核心步骤）

- **默认后台地址**：`http://192.168.1.1`
- **默认用户名**：`root`
- **默认密码**：空（无需密码，登录后请立即在 `系统 → 管理权` 设置密码）

### 首次强烈建议：电脑网线直连 WS1508 配置旁路由

1. 先用一根网线把**电脑直连 WS1508 网口**（不要直接插主路由，避免 `192.168.1.1` 与主路由冲突），浏览器打开 `http://192.168.1.1`。
2. 进入 **`网络 → 接口 → LAN → 修改`**：
   - **IPv4 地址**：改为你主路由同网段内未被占用的静态 IP（例如主路由是 `192.168.31.1`，这里可设 `192.168.31.2`）；
   - **IPv4 子网掩码**：`255.255.255.0`；
   - **IPv4 网关**：填写**主路由 IP**（如 `192.168.31.1`）；
   - **使用自定义的 DNS 服务器**：填写主路由 IP 或 `223.5.5.5`、`119.29.29.29`；
   - 切换到 **`DHCP 服务器`** 选项卡：
     - **基本设置**：勾选 **`忽略此接口`**（关闭 IPv4 DHCP，避免和主路由抢分配）；
     - **IPv6 设置**：`RA 服务`、`DHCPv6 服务`、`NDP 代理` 全部设为 **`已禁用`**（防止 IPv6 路由冲突导致外网不通）。
3. 进入 **`网络 → 防火墙 → 常规设置`**：
   - 确认 **`软件流量分载` 和 `硬件流量分载` 均未勾选**（本固件默认已关闭，请保持关闭）；
   - 在下方区域 `lan` 一行，建议保持入站/出站/转发均为 **`接受`**；如果仅用 `daed` 透明代理，一般无需给 `lan` 开动态伪装（若局域网设备走旁路由网关后发现部分国内直连网站不通，再勾选 `lan` 的 **`IP 动态伪装`**）。
4. 点击 **`保存并应用`**，然后拔掉电脑直连线，将 WS1508 用网线接到**主路由的 LAN 口**，电脑通过新设置的旁路由 IP（如 `http://192.168.31.2`）重新登录管理界面。

---

## 四、大鹅（Daed）启用与配置指南

1. 登录 ImmortalWrt 后，进入 **`服务 → 大鹅面板 (daed)`**：
   - 勾选 **`启用`**，监听地址保持 `0.0.0.0:2023`，点击 **`保存并应用`**。
2. 浏览器访问 **`http://<WS1508的IP>:2023`** 打开 Daed Web 面板，按提示创建管理员账号密码并登录。
3. 在 Daed 面板中：
   - **导入订阅 / 节点**：点击左侧 `订阅` 或 `节点` 添加你的机场订阅，并将其拖入代理分组（如 `proxy`）。
   - **配置全局设置（核心）**：
     - **LAN 接口（局域网接口）**：选择 **`eth0`**（WS1508 单臂旁路由必选，用于透明代理局域网其他设备指向本机网关的流量）；
     - **WAN 接口**：选择 **`auto`**（或 **`eth0`**）；
     - **绑定本机流量（可选）**：单臂旁路由默认开启即可；
     - **检查内存占用（512MB 设备建议）**：在 `配置 → 分流规则` 中保持精简规则，避免在订阅里同时勾选数千个无用节点或超大型自定义规则集；GeoIP / GeoSite 已预置在 `/usr/share/daed/`，无需额外手动下载。
   - 点击右上角开关启动 `daed` 核心，状态变绿即表示 eBPF 透明代理已成功挂载！
4. **客户端接入旁路由**：
   - **单设备测试（推荐先测）**：在手机或电脑的 Wi-Fi/以太网手动设置中，将 **网关（路由器）** 和 **DNS** 都改为 WS1508 的 IP（如 `192.168.31.2`），测试国内外网站分流是否正常。
   - **全屋接管**：测试稳定后，可在主路由的 DHCP 设置中，将默认网关和 DNS 指向 WS1508 的 IP。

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
