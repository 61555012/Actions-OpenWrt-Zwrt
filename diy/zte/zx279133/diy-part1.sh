#!/bin/bash
# DIY part 1: 在 feeds update 之前执行
# 作用: 源码级关闭 GRE / ERSPAN，让 ip_gre / ip6_gre 根本不被编译，
#       erspan0 不会再被创建（不依赖任何开机脚本）。
set -e

echo "==== [diy-part1] 源码级关闭 GRE / ERSPAN ===="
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
