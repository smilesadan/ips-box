# OPNsense 装完必改的 10 项（虚拟机版 · EP02 用）

> 菜单名以 OPNsense 25/26.x 为准，个别版本文字略有差异；每一步都截图/录屏。
> 虚拟机环境：VMware Workstation，OPNsense 2 vCPU / 2G 内存 / 双 VMXNET3 网卡。

| # | 项目 | 路径 | 怎么改 | 为什么要改 |
|---|---|---|---|---|
| 1 | 改密码 + 限制管理入口 | System → Settings → Administration | 改 admin 密码；开 HTTPS；Listen Interfaces 只勾 LAN；关 HTTP | 别把管理页暴露在 WAN 侧 |
| 2 | 主机名 / 时区 / NTP | System → Settings → General | 主机名 `ips-box`；时区 Asia/Shanghai；NTP 选可用服务器 | 日志时间对不上没法排查 |
| 3 | 接口分配 | Interfaces → Assignments | 看虚拟机设置里的 MAC 地址：VMnet3 对应那块 = LAN，VMnet2 对应那块 = WAN；FreeBSD 下 VMXNET3 名字是 `vmx0`/`vmx1` | 分错接口是最常见「装了上不了网」的原因 |
| 4 | WAN 静态 IP + 允许私网 | Interfaces → WAN | 设 `10.20.0.1/24`；**取消勾选 Block private networks**；不设网关 | 测试 WAN 是私网 10.20.0.0/24，不取消会被拦 |
| 5 | 改 LAN 网段 | Interfaces → LAN | 设 `192.168.10.1/24`，不开 DHCP（测试用静态） | 与宿主机 VMnet3 网段一致 |
| 6 | 关闭硬件 offload | Interfaces → Settings | 勾选：Disable hardware checksum offload / Disable hardware TSO / Disable hardware LRO | 为内联 IPS 减少变数，贴近真实环境 |
| 7 | 防火墙规则 | Firewall → Rules | 确认 Anti-Lockout 只在 LAN；WAN 不放任何管理入站 | 最小暴露面 |
| 8 | 装插件 | System → Firmware → Plugins | 安装 `os-suricata`、`os-adguardhome`；WireGuard 在 VPN → WireGuard | 后面每集一个功能 |
| 9 | DNS 指向盒子 | Services → DHCPv4 → LAN（或静态配置） | 测 DNS 过滤时把客户端 DNS 指向 `192.168.10.1`；AdGuard Home 占 53 后，Unbound 改 5353 或停用 | 避免 53 端口冲突 |
| 10 | 备份 + 快照 | System → Configuration → Backups + VMware 快照 | 下载一份 XML；**每改完一步打一个 VMware 快照** | 折腾坏了 3 分钟回滚，零成本 |

## 虚拟机专属提醒

- 网卡类型选 **VMXNET3**：后面 EP03 会对比 E1000 的差距
- 宿主机的 `VMware Network Adapter VMnet3` 手动设 `192.168.10.2/24`，才能打开 `https://192.168.10.1`
- 给 OPNsense 拍快照前先关机或短暂挂起，截图里记得避开宿主机其他窗口

## 装完自检（OPNsense 控制台 / SSH）

```sh
# 接口识别
ifconfig -a

# 接口状态（VMXNET3 应显示 active）
ifconfig vmx0
ifconfig vmx1

# 系统版本
opnsense-version

# 从 OPNsense Ping WAN 侧服务端（Alpine-server）
ping -c 3 10.20.0.2
```

## 录制要点

- 第 3 步接口分配界面：全屏录，后面每集都会回来改
- 第 4 步取消 Block private networks：拍清楚，这是客户端能通 WAN 侧的前提
- 第 10 步备份 + 演示一次 VMware 快照回滚
