# OPNsense 装完必改的 10 项（虚拟机版 · EP02 用）

> 菜单名以 OPNsense 26.7 为准，个别版本文字略有差异。
>
> **状态标记**：✅ = 已在 EP01 这台虚拟机里跑通并验证；⏳ = EP02 逐项验证后再回填本文。若某条与实际界面或行为不一致，以 EP02 实测为准。
>
> 环境：VMware Workstation 16.2.3，OPNsense 2 vCPU / 2G 内存 / 双 VMXNET3 网卡，LAN `192.168.10.1/24`、WAN `10.20.0.1/24`。

| # | 项目 | 路径 | 怎么改 | 为什么要改 | 状态 |
|---|---|---|---|---|---|
| 1 | root 密码 + 限制管理入口 | System → Settings → Administration | OPNsense 默认登录名是 `root`（不是 pfSense 的 `admin`）；改 root 密码；开 HTTPS；Listen Interfaces 只勾 LAN；关掉 HTTP | 别把管理页暴露在 WAN 侧 | ⏳ EP02 |
| 2 | 主机名 / 时区 / NTP | System → Settings → General | 主机名 `ips-box`；时区 Asia/Shanghai；NTP 选可用服务器 | 日志时间对不上没法排查 | ⏳ EP02 |
| 3 | 接口分配 | Interfaces → Assignments | 对照虚拟机设置里的 MAC：接 VMnet3 的那块 = LAN，接 VMnet2 的那块 = WAN；FreeBSD 下 VMXNET3 显示为 `vmx0`/`vmx1` | 分错接口是最常见的「装了上不了网」 | ✅ EP01 已验 |
| 4 | WAN 静态 IP + 允许私网 | Interfaces → WAN | 设 `10.20.0.1/24`；**取消勾选 Block private networks**；不设网关 | 测试 WAN 是私网 10.20.0.0/24，不取消会被直接丢弃 | ✅ EP01 已验 |
| 5 | 改 LAN 网段 | Interfaces → LAN | 设 `192.168.10.1/24`，不开 DHCP（测试用静态） | 与宿主机 VMnet3 同网段，宿主才能打开管理页 | ✅ EP01 已验 |
| 6 | 关闭硬件 offload | Interfaces → Settings | 勾选 Disable hardware checksum offload / TSO / LRO | 后面做内联 IPS 时减少变数，贴近真实链路 | ⏳ EP02 |
| 7 | 防火墙规则 | Firewall → Rules | 确认 Anti-Lockout 只在 LAN；WAN 不放任何管理入站 | 最小暴露面 | ⏳ EP02 |
| 8 | 装插件 | System → Firmware → Plugins | `os-suricata`、`os-adguardhome`；WireGuard 在 VPN → WireGuard 里 | 后面每集一个功能 | ⏳ EP02 |
| 9 | DNS 指向盒子 | Services → Dnsmasq DNS/DHCP（26.1 起全新安装的默认 DHCP；要用 Kea 则是 Services → Kea DHCP → Kea DHCPv4；ISC DHCP 已降为 `os-isc-dhcp` 插件），或客户端静态配置 | 测 DNS 过滤时把客户端 DNS 指向 `192.168.10.1`；AdGuard Home 占用 53 后，Unbound 改 5353 或停用 | 避免 53 端口冲突 | ⏳ EP02（路径待 26.7 界面核对） |
| 10 | 备份 + 快照 | System → Configuration → Backups + VMware 快照 | 导出一份 XML；每改完一步打一个 VMware 快照 | 改坏了 3 分钟回滚，零成本 | ⏳ EP02 |

> 目前 10 项里 3 项（第 3/4/5 项）是 EP01 里真实做过并跑通的，其余 7 项属 EP02 计划，验证后会逐条回填。操作路径按实际界面写清，EP02 会配录屏。

## 虚拟机专属提醒

- 网卡类型选 **VMXNET3**：EP03 会对比 E1000 的差距
- 宿主机的 `VMware Network Adapter VMnet3` 手动设 `192.168.10.2/24`，才能打开 `https://192.168.10.1`（✅ EP01 已验）
- 给 OPNsense 拍快照前先关机或挂起

## 装完自检（控制台 / SSH）

```sh
# 接口识别
ifconfig -a

# 接口状态（VMXNET3 应显示 active）
ifconfig vmx0
ifconfig vmx1

# 系统版本
opnsense-version

# 从 OPNsense ping WAN 侧服务端（EP01 实测：三次全通，平均 0.306 ms，TTL 63）
ping -c 3 10.20.0.2
```

## 制作备注（EP02 录制用，不影响阅读）

- 第 3 步接口分配：全屏录，后面每集都会回来改
- 第 4 步取消 Block private networks：拍清楚，这是客户端能通 WAN 侧的前提
- 第 10 步备份：演示一次 VMware 快照回滚
