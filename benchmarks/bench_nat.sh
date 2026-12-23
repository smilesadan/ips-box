#!/usr/bin/env bash
# bench_nat.sh — 一键跑 iperf3 NAT 吞吐测试，3 轮取中位数，结果追加到 CSV
#
# 用法:
#   ./bench_nat.sh -c 10.20.0.2 -l "VM-VMXNET3-base" -t 30 -o ../benchmarks/实测数据总表.csv
# 依赖: iperf3, python3（Alpine 上先执行: apk add iperf3 python3）
#
# 说明:
#   - 在 LAN 侧的 Alpine-client 上运行；服务端 Alpine-server 先执行: iperf3 -s -D
#   - 默认 8 流 / 60 秒 / 3 轮；虚拟机测试建议加 -t 30

set -euo pipefail

SERVER=""
LABEL="unnamed"
OUT=""
STREAMS=8
DURATION=60
ROUNDS=3
PAUSE=10

usage() {
  echo "用法: $0 -c <服务端IP> [-l <标签>] [-P 流数] [-t 秒] [-r 轮数] [-o 输出CSV]"
  echo "示例: $0 -c 10.20.0.2 -l VM-VMXNET3-base -t 30 -o ../benchmarks/实测数据总表.csv"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -c) SERVER="$2"; shift 2 ;;
    -l) LABEL="$2"; shift 2 ;;
    -P) STREAMS="$2"; shift 2 ;;
    -t) DURATION="$2"; shift 2 ;;
    -r) ROUNDS="$2"; shift 2 ;;
    -o) OUT="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "未知参数: $1" >&2; usage; exit 1 ;;
  esac
done

[[ -z "$SERVER" ]] && { usage; exit 1; }
command -v iperf3 >/dev/null || { echo "缺少 iperf3，请先安装：Alpine 用 apk add iperf3，Debian/Ubuntu 用 apt install iperf3"; exit 1; }
command -v python3 >/dev/null || { echo "缺少 python3"; exit 1; }

if [[ -z "$OUT" ]]; then
  OUT="$(dirname "$0")/bench_log.csv"
fi

# 若文件不存在，写表头
if [[ ! -f "$OUT" ]]; then
  echo "时间,标签,轮次,服务端,流数,时长(s),发送吞吐(Gbps),接收吞吐(Gbps),重传次数,备注" > "$OUT"
fi

parse_json() {
  python3 -c '
import json,sys
d=json.load(sys.stdin)
e=d.get("end",{})
s=e.get("sum_sent",{})
r=e.get("sum_received",{})
sb=s.get("bits_per_second",0)/1e9
rb=r.get("bits_per_second",0)/1e9
rt=s.get("retransmits",0)
print("%.3f,%.3f,%s" % (sb, rb, rt))
'
}

echo "==> 目标 $SERVER | 标签 $LABEL | ${STREAMS} 流 | ${DURATION}s × ${ROUNDS} 轮"
echo "==> 提醒：测试期间在 OPNsense 上记录 CPU 峰值与内存占用（虚拟机没有功耗计）"

declare -a RESULTS=()
declare -a RESULTS_R=()
for i in $(seq 1 "$ROUNDS"); do
  echo "--- 第 $i 轮 ---"
  JSON="$(iperf3 -c "$SERVER" -P "$STREAMS" -t "$DURATION" -J --connect-timeout 5000)"
  LINE="$(printf '%s' "$JSON" | parse_json)"
  SENT="$(echo "$LINE" | cut -d, -f1)"
  RECV="$(echo "$LINE" | cut -d, -f2)"
  RETR="$(echo "$LINE" | cut -d, -f3)"
  TS="$(date '+%Y-%m-%d %H:%M:%S')"
  echo "$TS,$LABEL,$i,$SERVER,$STREAMS,$DURATION,$SENT,$RECV,$RETR," >> "$OUT"
  RESULTS+=("$SENT")
  RESULTS_R+=("$RECV")
  echo "第 $i 轮: 发送 ${SENT} Gbps / 接收 ${RECV} Gbps / 重传 ${RETR}"
  if [[ "$i" -lt "$ROUNDS" ]]; then sleep "$PAUSE"; fi
done

median() {
  printf '%s\n' "$@" | sort -n | awk '{a[NR]=$1} END{ if(NR%2==1) printf "%.3f", a[(NR+1)/2]; else printf "%.3f", (a[NR/2]+a[NR/2+1])/2 }'
}
MEDIAN_SENT="$(median "${RESULTS[@]}")"
MEDIAN_RECV="$(median "${RESULTS_R[@]}")"
echo "==> 中位数：发送 ${MEDIAN_SENT} Gbps / 接收 ${MEDIAN_RECV} Gbps（汇总进总表时注明口径）"
echo "==> 已写入: $OUT"
echo "==> 请把中位数与 CPU/内存占用汇总进 benchmarks/实测数据总表.csv"
