# OPNsense 装完必改的 10 项（虚拟机版 · 26.7 实测）

> 路径以 **OPNsense 26.7** 为准。EP02 在真机 VM 里逐页点过一遍，旧版路径失效的单独标注。
>
> **状态标记**：✅ = 在这台虚拟机里跑通并验证；⚠️ = 已验证但受环境限制未完成；EP01 验 3 项，EP02 验 7 项。
>
> 环境：VMware Workstation 16.2.3，OPNsense 2 vCPU / 2G 内存 / 双 VMXNET3 网卡，LAN `192.168.10.1/24`、WAN `10.20.0.1/24`。

| # | 项目 | 26.7 真实路径 | 怎么改 | 为什么要改 | 状态 |
|---|---|---|---|---|---|
| 1 | root 密码 + 限制管理入口 | System → Settings → Administration（`/system_advanced_admin.php`） | 默认登录名是 `root`（不是 pfSense 的 `admin`）；改密码；Protocol 选 HTTPS；Web GUI 与 Secure Shell 的 `Listen Interfaces` 都从 `All` 改成 `LAN`；保留 HTTP Redirect | 别把管理页暴露在 WAN 侧 | ✅ EP02：`sockstat` 只剩 `192.168.10.1:443` + `127.0.0.1:443`，ssh 只剩 `192.168.10.1:22` |
| 2 | 主机名 / 时区 / NTP | System → Settings → General（`/system_general.php`）+ Services → Network Time（`/services_ntpd.php`） | hostname 改 `ips-box`、timezone 改 `Asia/Shanghai`；NTP 默认 4 个 `x.opnsense.pool.ntp.org`，国内可换 `cn.pool.ntp.org` / `ntp.aliyun.com` | 日志时间对不上没法排查 | ✅ EP02：`date` 为 `CST`，提示符变 `root@ips-box.internal` |
| 3 | 接口分配 | Interfaces → Assignments | 对照虚拟机 MAC：接 VMnet3 的那块 = LAN，接 VMnet2 的那块 = WAN；FreeBSD 下 VMXNET3 显示为 `vmx0`/`vmx1` | 分错接口是最常见的「装了上不了网」 | ✅ EP01 已验 |
| 4 | WAN 静态 IP + 允许私网 | Interfaces → WAN | 设 `10.20.0.1/24`；**取消勾选 Block private networks**；不设网关 | 测试 WAN 是私网 10.20.0.0/24，不取消会被直接丢弃 | ✅ EP01 已验 |
| 5 | 改 LAN 网段 | Interfaces → LAN | 设 `192.168.10.1/24` | 与宿主机 VMnet3 同网段，宿主才能打开管理页 | ✅ EP01 已验 |
| 6 | 关闭硬件 offload | Interfaces → Settings（`/ui/interfaces/settings`） | 勾选 Disable hardware checksum offload / TCP segmentation offload / large receive offload，点 Apply | 做内联 IPS 时减少变数，贴近真实链路 | ✅ EP02：三项均已勾选 |
| 7 | 防火墙规则 / Anti-Lockout | Firewall → Rules（`/ui/firewall/filter`）+ Firewall → Settings → Advanced（`/system_advanced_firewall.php`） | LAN 默认两条自动规则即可；Advanced 里确认 `Disable anti-lockout` **没勾**；WAN 不放任何管理入站 | 最小暴露面，别把自己锁在外面 | ✅ EP02：`noantilockout=false`、`no_sshlockout=false` |
| 8 | 开入侵检测（Suricata） | Services → Intrusion Detection（`/ui/ids`） | **26.x 里 Suricata 是核心功能，不是插件**（`pkg info` 自带 `suricata-8.0.x`，`os-suricata` 在仓库里根本不存在）；AdGuard Home 也不在官方源（218 个 `os-*` 里没有 `os-adguardhome`）。做法：Administration 勾 Enabled、Capture mode 选 PCAP live mode (IDS)、Interfaces 只勾 LAN、开 Promiscuous → 保存应用；规则集（ET open）在 Download Rules 页另外装 | 后面每集一个功能 | ✅ EP02：已启用，`configctl ids status` 显示 `suricata is running as pid 48853`；规则集未装（`/usr/local/etc/suricata/rules/` 仅 3 个元数据文件 6 KB），留 EP03 |
| 9 | 默认 DHCP / DNS 引擎 | Services → Dnsmasq DNS & DHCP（`/ui/dnsmasq/settings`）、Services → Kea DHCP（`/ui/kea/dhcp/v4`）、Services → Unbound DNS（`/ui/unbound/general`） | 26.7 全新安装：DNS 主解析是 **Unbound（占 53）**，DHCP 是 **Dnsmasq**（自身 DNS 走 53053），Kea DHCPv4 默认关闭；要给客户端自动发地址需在 Dnsmasq → DHCP ranges 加池（默认空） | 避免 53 端口冲突、搞清谁在发地址 | ✅ EP02：Dnsmasq running/enable=1、Kea enabled=0、Unbound 占 53；DHCP ranges 为空（EP01 客户端用静态地址） |
| 10 | 备份 + 快照 | System → Configuration → Backups（`/diag_backup.php`）+ System → Snapshots（`/ui/core/snapshots`）+ VMware 快照 | ① 点 Download configuration 存 XML；② 系统盘是 ZFS，可用 Snapshots 一键建启动环境（`bectl create`），比 VMware 快照轻；③ VMware 侧快照建议用 GUI | 改坏了 3 分钟回滚，零成本 | ✅ EP02：导出 `config-ips-box.internal-20261224085006.xml`（37 KB）+ BE 快照 `ep02-verified` |

## 26.7 已失效的旧路径

| 旧写法 | 26.7 正确路径 |
|---|---|
| `/interfaces_settings.php` | `/ui/interfaces/settings` |
| `/firewall_rules.php` | `/ui/firewall/filter` |
| `/ui/dnsmasq/dnsmasq` | `/ui/dnsmasq/settings` |
| Services → DHCPv4（ISC DHCP） | Services → Dnsmasq DNS & DHCP（ISC DHCP 已降为 `os-isc-dhcp` 插件） |

## 虚拟机专属提醒

- 网卡类型选 **VMXNET3**：EP03 会对比 E1000 的差距
- 宿主机的 `VMware Network Adapter VMnet3` 手动设 `192.168.10.2/24`，才能打开 `https://192.168.10.1`（✅ EP01 已验）
- 改 Web GUI / SSH 监听接口会弹 "Warning!" 框，需点 **I know what I am doing** 才生效
- 仪表盘顶部若长期显示 "Starting initial configuration!…"，是安装向导没走完，点左上角 Logo 绕过，不影响功能

## 装完自检（控制台 / SSH）

```sh
# 接口识别
ifconfig -a

# 接口状态（VMXNET3 应显示 active）
ifconfig vmx0
ifconfig vmx1

# 系统版本
opnsense-version

# 管理面是否只监听 LAN
sockstat -4 -l | egrep ':53|:443|:22'

# 时区
date

# 快照
bectl list
```
