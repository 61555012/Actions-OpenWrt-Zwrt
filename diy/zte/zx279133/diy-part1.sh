#!/bin/bash
# DIY part 1: 在 feeds update 之前执行
# 作用:
#   1. 源码级关闭 GRE / ERSPAN 内核符号，让 ip_gre / ip6_gre 不再编译，erspan0 不会再被创建
#   2. 从目标默认包列表里删除 GRE / WireGuard / cpufreq / design 主题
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

echo "==== [diy-part1] 从默认包列表移除 GRE / WireGuard / cpufreq / design ===="
PY=$(command -v python3 || command -v python || true)
if [ -n "$PY" ]; then
  "$PY" "$DIR/patch-defaults.py"
else
  echo "    [警告] 没有 python3，改用 sed 兜底"
  TM=target/linux/zte/zx279133/target.mk
  if [ -f "$TM" ]; then
    for p in kmod-gre kmod-gre6 gre luci-proto-gre \
             kmod-wireguard wireguard-tools luci-proto-wireguard \
             cpufreq luci-app-cpufreq luci-i18n-cpufreq-zh-cn; do
      sed -i "/^[[:space:]]*${p}[[:space:]]*\\\\\{0,1\}$/d" "$TM" || true
    done
  fi
  sed -i "/^[[:space:]]*luci-theme-design[[:space:]]*\\\\\{0,1\}$/d" \
    target/linux/zte/image/pon-onus.mk || true
fi

echo "    --- 校验（应只剩提示语，没有包名）---"
if grep -nE 'kmod-gre|kmod-gre6|(^|[[:space:]])gre([[:space:]]|$)|wireguard|cpufreq|luci-theme-design' \
  target/linux/zte/zx279133/target.mk \
  target/linux/zte/image/pon-onus.mk \
  target/linux/zte/image/Config.in \
  package/kernel/linux/modules/zte.mk \
  | grep -vE 'CROSS|upgrade|degree|描述|description'; then
  echo "    ⚠️ 上面的残留项需要人工确认"
else
  echo "    ✅ 默认包列表 / select / DEPENDS 已清理干净"
fi
echo "==== [diy-part1] 完成 ===="
