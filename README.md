# ips-box · 0 元做一台安全网关

用现有电脑 + 免费软件，把一台可用的安全网关（OPNsense）从零跑起来。每期只解决一个问题，配可复制的配置，数据全部公开。

> 所有吞吐数据均在虚拟机内测得，**只做相对对比，不代表物理硬件线速**。全部测试只针对自有设备与自有网络。

## 系列进度

| 集 | 主题 | 结果 | 视频 |
| --- | --- | --- | --- |
| EP01 | 虚拟机装 OPNsense，搭三机拓扑，跑第一组 NAT 基线 | 安装 5 分 34 秒；NAT 中位 0.603 Gbps | [B站](https://www.bilibili.com/video/BV1hYUXz3E2S/) ｜ [知乎图文](https://zhuanlan.zhihu.com/p/2119198423610139603) |
| EP02 | 装完必改的七项（管理入口/时区 NTP/硬件卸载/防锁死/地址与 DNS/备份快照/入侵检测） | 七项逐条走通；纠正 EP01「去插件页装 os-suricata」的错——26.7 已把 Suricata 进核心 | [B站](https://www.bilibili.com/video/BV12TS7zNETU/) ｜ [知乎图文](https://zhuanlan.zhihu.com/p/2120273917726167517) |

## 实验环境

- 宿主机：i7-11800H / 16G / Windows 10 / VMware Workstation 16.2.3
- 网关：OPNsense 26.7，2 vCPU / 2G / 20G，双 VMXNET3（vmx0=LAN，vmx1=WAN）
- 终端：Alpine Linux 3.25.1 virt ×2，各 1 vCPU / 256M
- 网络：VMnet2 = WAN `10.20.0.0/24`（仅主机、无宿主网卡）；VMnet3 = LAN `192.168.10.0/24`（宿主适配器 `192.168.10.2`）

```
[Alpine client 192.168.10.100] --VMnet3--> [OPNsense LAN 192.168.10.1 | WAN 10.20.0.1] --VMnet2--> [Alpine server 10.20.0.2]
```

## 目录

```
configs/opnsense-checklist.md   OPNsense 装完必改的 10 项（EP02 用；EP01 已验 3 项）
configs/ep02-config-map.md      EP02 七项改动对应 config.xml 的字段与验证命令
hardware/selection-1500.md      1500 元档软路由选型表（只讲参数与方法，未实测）
benchmarks/method.md            测试方法与口径（怎么测、口径怎么定）
benchmarks/bench_nat.sh         一键跑 3 轮 iperf3，取中位数并写 CSV
benchmarks/bench-ep01.csv       EP01 汇总数据（一行一集）
episodes/EP01-bench.csv         EP01 逐项实测记录（安装耗时/CPU/内存/重传等）
```

## EP01 实测结果（3 轮，iperf3 -P 8 -t 30）

| 指标 | 数值 |
| --- | --- |
| 接收吞吐 | 0.603 / 0.609 / 0.603 Gbps（中位 0.603） |
| 发送吞吐（中位） | 0.605 Gbps |
| TCP 重传 | 1106 / 1086 / 1233 |
| 宿主 CPU | 峰值 39.1%，空闲均值 12.3% |
| OPNsense CPU | 稳态约 48–50%，峰值 81% |
| 内存 | OPNsense RSS 1912 MB；三台 VM 合计约 2555 MB |

## 三个真实的坑

1. OPNsense 26.7 安装器在 ZFS 分区阶段需要 8G swap，8G 虚拟磁盘会报 `gpart autofill: No space left on device`，扩到 20G 即可。
2. 安装进度卡在约 90%：被挡住的「设置 root 密码」窗口在等输入，按回车。
3. Alpine virt 镜像不带 iperf3/sshd，WAN 侧又无外网：客户端用宿主机本地 apk 仓库在线装，服务端用 ISO 挂第二光驱离线装。

## 使用说明

配置仅供参考，请在自己的设备与网络环境中验证。请勿用于未授权的网络测试。

## License

MIT
