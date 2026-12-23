# 测试方法（零预算 · 虚拟机版）

> 第一季所有数据都在 VMware 虚拟机内测得。**只做相对对比，不代表物理硬件线速。**
> 视频里每次展示数据时必须口播这句话。

## 1. 虚拟机环境

| 虚拟机 | vCPU | 内存 | 磁盘 | 网卡 | 网段 |
|---|---|---|---|---|---|
| OPNsense | 2 | 2 GB | 8 GB | VMXNET3 ×2（VMnet3=LAN，VMnet2=WAN） | LAN 192.168.10.1 / WAN 10.20.0.1 |
| Alpine-client | 1 | 256 MB | 1 GB | VMXNET3（VMnet3） | 192.168.10.100/24，gw 192.168.10.1 |
| Alpine-server | 1 | 256 MB | 1 GB | VMXNET3（VMnet2） | 10.20.0.2/24，gw 10.20.0.1 |

宿主机：VMnet3 虚拟网卡设 `192.168.10.2/24`，浏览器访问 `https://192.168.10.1`。
OPNsense WAN 口必须**取消勾选 Block private networks**，否则 10.20.0.0/24 被拦。

## 2. 拓扑

```
[Alpine-client] --VMnet3(192.168.10.0/24)--> [OPNsense] --VMnet2(10.20.0.0/24)--> [Alpine-server]
```

## 3. 测 NAT 吞吐（EP01 / EP03 / EP04）

1. 在 server 上：`iperf3 -s -D`（Alpine：`apk add iperf3`）
2. 在 client 上：`iperf3 -c 10.20.0.2 -P 8 -t 30`，跑 3 轮取中位数
3. 同时记录：宿主机任务管理器里 VMware 进程 CPU 占用、OPNsense 面板 CPU
4. 测 EP03 时，把 OPNsense 两块网卡分别改成 E1000 再测一遍，同条件对比

> 虚拟交换机与宿主 CPU 会成为瓶颈；所以每轮都要记宿主 CPU，CPU 满了的数据要标注「宿主机瓶颈」。

## 4. 测 IPS 吞吐（EP04）

1. 先测无 IPS 基线（第 3 节）
2. Services → Intrusion Detection：开 IPS，模式 **Inline（Netmap）**，接口选 WAN + LAN
3. 规则全开 ET Open，重启服务
4. 用完全相同的 iperf3 命令重跑 3 轮
5. 记录：规则条数、吞吐、OPNsense CPU、宿主 CPU

## 5. 测规则裁剪（EP05）

- 档位 1：全量 ET Open（记录总条数）
- 档位 2：只留 `emerging-malware` / `emerging-exploit` / `emerging-trojan` / `emerging-web_server` / `emerging-dns`
- 档位 3：在档位 2 基础上看 24h 告警，进一步只留命中过的
- 每档跑 3 轮 iperf3，做「规则条数 vs 吞吐」表

## 6. 每条数据必须带的上下文

- 环境：VM + 网卡类型（VMXNET3/E1000）
- OPNsense 版本、vCPU/内存
- 是否开 IPS、规则集与条数
- iperf3 参数、轮数
- 宿主机 CPU 峰值（判断是否被宿主拖累）

## 7. 常见干扰与排除

| 现象 | 原因 | 处理 |
|---|---|---|
| 吞吐忽高忽低 | 宿主机在跑别的程序/更新 | 关掉其他程序，固定电源模式 |
| 第一轮偏低 | 冷启动/ARP | 丢弃首轮或热身 10 秒 |
| 吞吐卡在某个整数 | 宿主 CPU 单核满 | 看任务管理器，加 vCPU 或记录为瓶颈 |
| 换 E1000 后更慢 | 虚拟网卡模拟开销 | 说明 VMXNET3 的价值，据此讲 EP03 |
| 改完 IPS 没生效 | 服务没重启/接口没选 | 重启服务并看日志 |
