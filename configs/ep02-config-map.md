# EP02 配置地图：七项改动在 config.xml 里到底改了什么

`opnsense-checklist.md` 讲的是「在哪个页面点什么」。这份文件讲的是「点完之后，配置文件里多了/变了哪几行」，以及怎么用命令验证。

> 环境：OPNsense 26.7，LAN `vmx0` = `192.168.10.1/24`，WAN `vmx1` = `10.20.0.1/24`。
> 下面的值取自 EP02 录制时导出的 `config-ips-box.internal-20261224085006.xml`（37,275 字节）。

## 为什么仓库里没有 config.xml 本体

三个原因，都不是洁癖：

1. **有凭据。** `config.xml` 里有 `<system><user><password>`（root 的 bcrypt hash），以及 `<cert>` 下的 `<crt>` / `<prv>` —— 自签 Web GUI 证书的私钥。公开仓库放一份，等于把当时那台机的管理凭据和私钥一起发出去。
2. **是中间态。** EP02 里那次备份是在「开 IDS 之前」点的下载，所以这份 XML 的 `OPNsense/IDS/general` 是空的；`system/timeservers` 也还是出厂的 4 个 `x.opnsense.pool.ntp.org`。拿它当「EP02 终态」，跟视频里讲的不是一回事。
3. **导入不等于复现。** 换台机器导入，会连 hostname、网卡名、证书、网卡 MAC 绑定一起搬过去。OPNsense 大版本还必须一致，26.x 导进 25.x 会丢字段。

要一份能导入的起点，最稳的做法是：**自己装一台干净的 26.7，按 checklist 十项点一遍，再导出你自己的 XML。** 二十分钟，且你会知道每一行是谁写的。

## 七项改动 → 字段 → 验证

### 1. 管理入口收敛到 LAN

| config.xml 路径 | EP02 的实值 |
|---|---|
| `system/webgui/protocol` | `https` |
| `system/webgui/interfaces` | `lan` |
| `system/ssh/enabled` | `enabled` |
| `system/ssh/interfaces` | `lan` |
| `system/ssh/group` | `admins` |
| `system/ssh/noauto` | `1` |

`interfaces` 这一项就是页面上那个 **Listen Interfaces** 下拉框。`All` 时这个节点不写或写成 `all`，收敛到 LAN 后就是 `lan`。

```sh
# 只应看到 192.168.10.1:443、127.0.0.1:443、192.168.10.1:22
sockstat -4 -l | egrep ':22|:443'
```

### 2. 主机名 / 时区 / NTP

| config.xml 路径 | EP02 的实值 |
|---|---|
| `system/hostname` | `ips-box` |
| `system/domain` | `internal` |
| `system/timezone` | `Asia/Shanghai` |
| `system/timeservers` | `0.opnsense.pool.ntp.org 1.… 2.… 3.…`（出厂默认，**没改**） |

注意最后一行：视频里说「国内可以换 `cn.pool.ntp.org` / `ntp.aliyun.com`」是**建议**，EP02 那台机没实际改过，导出值仍是 OPNsense 公共池。

```sh
date            # 应显示 CST
ntpq -p         # 看当前同步的对端
```

### 3. 接口与地址

| config.xml 路径 | EP02 的实值 |
|---|---|
| `interfaces/lan/if` | `vmx0` |
| `interfaces/lan/ipaddr` | `192.168.10.1`（`/subnet` 24） |
| `interfaces/wan/if` | `vmx1` |
| `interfaces/wan/ipaddr` | `10.20.0.1`（`/subnet` 24） |
| `interfaces/wan/blockpriv` | 未设（即 **不**阻断私网地址） |
| `interfaces/wan/blockbogons` | `1` |

`blockpriv` 没写 = 页面上「Block private networks」没勾，这正是 checklist 第 4 项要求的。

### 4. 关闭三项硬件 offload

这项不在 `system` 下，容易被找错地方：

| config.xml 路径 | EP02 的实值 |
|---|---|
| `OPNsense/Interfaces/settings/disablechecksumoffloading` | `1` |
| `OPNsense/Interfaces/settings/disablesegmentationoffloading` | `1` |
| `OPNsense/Interfaces/settings/disablelargereceiveoffloading` | `1` |
| `OPNsense/Interfaces/settings/disablevlanhwfilter` | `2` |

```sh
ifconfig vmx0 | grep -o 'options=[^ ]*'   # 关掉后不应再出现 TSO4/LRO/CSUM 之类
```

### 5. 防火墙规则与 Anti-Lockout

| config.xml 路径 | EP02 的实值 |
|---|---|
| `filter/rule` | **0 条** |
| `system/webgui/noantilockout` | 未设（= 保留 anti-lockout） |

`filter/rule` 为 0 是正常的：LAN 上那两条「Anti-Lockout Rule」和「Default allow LAN to any」是系统自动生成的，不写进配置文件。所以判断标准是页面上 `/ui/firewall/filter` 只有这两条，**没有**你手加的任何入站规则。

### 6. DNS / DHCP 谁在管

| config.xml 路径 | EP02 的实值 |
|---|---|
| `dnsmasq/enable` | `1` |
| `dnsmasq/interface` | `lan` |
| `dnsmasq/port` | `53053` |
| `dnsmasq/dhcp_ranges` | 空 |
| `OPNsense/Kea/dhcp4` | 空（默认关） |

```sh
sockstat -4 -l | grep ':53'    # 53 归 Unbound，53053 归 Dnsmasq
configctl dnsmasq status
```

`dhcp_ranges` 为空，所以这台机不会自动发地址，EP01 那台客户端用的是静态 `192.168.10.100`。

### 7. 备份与启动环境快照

| 产物 | 值 |
|---|---|
| 导出的配置 | `config-ips-box.internal-20261224085006.xml`，37,275 字节 |
| ZFS 启动环境 | `ep02-verified` |

```sh
bectl list        # 应看到 default 与 ep02-verified
```

## 还有一项：IDS

`OPNsense/IDS/general` 是 Suricata 的开关位。EP02 里导出 XML 的时候这一页还没勾，所以备份里它是空的；勾选并 Apply 之后才会写入。验证看运行态更直接：

```sh
configctl ids status          # suricata is running as pid xxxxx
pkg info suricata | head -3   # suricata-8.0.x，随核心装，不是插件
```

## 一句话

清单告诉你点哪里，这份告诉你点完之后文件里多了什么。真要搬家，别搬我的 XML，搬这份字段表，在你自己那台上点一遍。
