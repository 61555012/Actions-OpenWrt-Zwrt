#!/bin/bash
# DIY part 1: 在 feeds update 之前执行
# 作用:
#   1. 源码级关闭 GRE / ERSPAN 内核符号，让 ip_gre / ip6_gre 不再编译，erspan0 不会再被创建
#   2. 从目标默认包列表里删除 GRE / WireGuard / design 主题（cpufreq 保留）
#      （这些包在 DEFAULT_PACKAGES / DEVICE_PACKAGES 里被 select，
#        只在 .config 里写 "is not set" 会被 make defconfig 重新打开）
set -e

DIR=$(cd "$(dirname "$0")" && pwd)

echo "==== [diy-part1] 源码级关闭 GRE / ERSPAN 内核符号 ===="
shopt -s nullglob
found=0
for KC in target/linux/zte/zx279133/config-*; do
  [ -f "$KC" ] || continue
  found=1
  for sym in CONFIG_NET_IPGRE CONFIG_NET_IPGRE_DEMUX CONFIG_IPV6_GRE CONFIG_NET_IPGRE_BROADCAST; do
    if grep -q "^${sym}=" "$KC"; then
      sed -i "s|^${sym}=.*|# ${sym} is not set|" "$KC"
    elif ! grep -q "^# ${sym} is not set" "$KC"; then
      echo "# ${sym} is not set" >> "$KC"
    fi
  done
  echo "    $KC:"
  grep -E "IPGRE|IPV6_GRE" "$KC" | sed 's/^/      /'
done
if [ "$found" = "0" ]; then
  echo "未找到 target/linux/zte/zx279133/config-*，无法关闭 GRE/ERSPAN"
  exit 1
fi
echo "    ✅ GRE/ERSPAN 内核符号已置为 not set"

echo "==== [diy-part1] 从默认包列表移除 GRE / WireGuard / design ===="
PY=$(command -v python3 || command -v python || true)
if [ -n "$PY" ]; then
  "$PY" "$DIR/patch-defaults.py"
else
  echo "    [警告] 没有 python3，改用 sed 兜底"
  TM=target/linux/zte/zx279133/target.mk
  if [ -f "$TM" ]; then
    for p in kmod-gre kmod-gre6 gre luci-proto-gre \
             kmod-wireguard wireguard-tools luci-proto-wireguard; do
      sed -i "/^[[:space:]]*${p}[[:space:]]*\\\\\{0,1\}$/d" "$TM" || true
    done
  fi
  sed -i "/^[[:space:]]*luci-theme-design[[:space:]]*\\\\\{0,1\}$/d" \
    target/linux/zte/image/pon-onus.mk || true
fi

echo "    --- 校验（应只剩提示语，没有包名）---"
if grep -nE 'kmod-gre|kmod-gre6|(^|[[:space:]])gre([[:space:]]|$)|wireguard|luci-theme-design' \
  target/linux/zte/zx279133/target.mk \
  target/linux/zte/image/pon-onus.mk \
  target/linux/zte/image/Config.in \
  package/kernel/linux/modules/zte.mk \
  | grep -vE 'CROSS|upgrade|degree|描述|description'; then
  echo "    ⚠️ 上面的残留项需要人工确认"
else
  echo "    ✅ 默认包列表 / select / DEPENDS 已清理干净"
fi
echo "==== [diy-part1] 安装 G301 机型定义（DTS + board mk）===="
# 上游 fxfall/ZWRT next 尚未收录 ZTE ZXHN G301（ZX279132 + 1GiB DDR + MT7916），
# 这里把本仓库 diy/zte/zx279133/g301/ 下的板级文件拷进源码：
#   - zx279132-zte-g301.dts -> target/linux/zte/files/arch/arm64/boot/dts/zte/
#   - zte_g301.mk           -> target/linux/zte/image/boards/community/
# 其它机型构建也会带入该 device 定义，但只有 .config 选中 DEVICE_zte_g301 时才会编译它。
G301_SRC="$DIR/g301"
if [ -f "$G301_SRC/zx279132-zte-g301.dts" ] && [ -f "$G301_SRC/zte_g301.mk" ]; then
  DTS_DIR=target/linux/zte/files/arch/arm64/boot/dts/zte
  BOARD_DIR=target/linux/zte/image/boards/community
  [ -d "$DTS_DIR" ] || { echo "未找到 $DTS_DIR"; exit 1; }
  [ -d "$BOARD_DIR" ] || { echo "未找到 $BOARD_DIR"; exit 1; }
  cp "$G301_SRC/zx279132-zte-g301.dts" "$DTS_DIR/zx279132-zte-g301.dts"
  cp "$G301_SRC/zte_g301.mk" "$BOARD_DIR/zte_g301.mk"
  ls -l "$DTS_DIR/zx279132-zte-g301.dts" "$BOARD_DIR/zte_g301.mk" | sed 's/^/    /'
  echo "    ✅ G301 机型定义已安装"
else
  echo "    [警告] 未找到 $G301_SRC 下的 G301 板级文件，跳过（G301 工作流会失败）"
fi
echo "==== [diy-part1] 完成 ===="
