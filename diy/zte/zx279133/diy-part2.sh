#!/bin/bash
# DIY part 2: feeds update 之后、feeds install 之前执行
# 目标: 拉取最新 Argon 主题(v3.2.0) + 主题设置, 设置 centered + Bing 壁纸
set -e

echo "==== [diy-part2] 关闭内核 GRE/ERSPAN，避免 erspan0 被创建 ====="
KC=target/linux/zte/zx279133/config-7.3
if [ -f "$KC" ]; then
  sed -i \
    -e 's/^CONFIG_NET_IPGRE=m$/# CONFIG_NET_IPGRE is not set/' \
    -e 's/^CONFIG_NET_IPGRE_DEMUX=m$/# CONFIG_NET_IPGRE_DEMUX is not set/' \
    -e 's/^CONFIG_IPV6_GRE=m$/# CONFIG_IPV6_GRE is not set/' \
    "$KC"
  echo "    $KC: GRE/ERSPAN 内核模块已关闭"
else
  echo "    [警告] 未找到 $KC"
fi

echo "==== [diy-part2] Argon: 拉取最新主题 + 主题设置 ====="
ARGON_REPO=https://github.com/jerrykuku/luci-theme-argon
ARGON_REF=v3.2.0

# 清掉源码/feeds 里自带的旧版 argon, 避免同名包冲突
rm -rf package/luci-theme-argon package/luci-app-argon-config
find ./feeds ./package -maxdepth 5 -type d \
  \( -name "luci-theme-argon*" -o -name "luci-app-argon-config*" \) \
  -exec rm -rf {} + 2>/dev/null || true
find ./package/feeds -maxdepth 4 \
  \( -name "luci-theme-argon*" -o -name "luci-app-argon-config*" \) \
  -exec rm -rf {} + 2>/dev/null || true

git clone --depth 1 -b "$ARGON_REF" "$ARGON_REPO" package/luci-theme-argon
if [ -d package/luci-theme-argon/compat/luci-app-argon-config ]; then
  cp -a package/luci-theme-argon/compat/luci-app-argon-config package/luci-app-argon-config
  echo "    ✅ 已放入 luci-app-argon-config 兼容包"
fi
echo "    argon: $ARGON_REF / $(grep -m1 '^PKG_VERSION' package/luci-theme-argon/Makefile)"

echo "==== [diy-part2] Argon 默认: 登录页 centered + 壁纸 Bing ====="
ARGON_CFG=package/luci-theme-argon/root/etc/config/argon
ARGON_DEF=package/luci-theme-argon/root/etc/uci-defaults/30_luci-theme-argon
if [ -f "$ARGON_CFG" ]; then
  sed -i \
    -e "s/^\([[:space:]]*option login_style\).*/\1 'centered'/" \
    -e "s/^\([[:space:]]*option online_wallpaper\).*/\1 'bing'/" \
    "$ARGON_CFG"
  echo "    config: $(grep -E 'login_style|online_wallpaper' "$ARGON_CFG" | tr -d '\t' | tr '\n' ' ')"
else
  echo "    [警告] 未找到 $ARGON_CFG"
fi
if [ -f "$ARGON_DEF" ]; then
  sed -i \
    -e 's/^login_style classic$/login_style centered/' \
    -e 's/^online_wallpaper none$/online_wallpaper bing/' \
    "$ARGON_DEF"
  echo "    uci-defaults: $(grep -E '^(login_style|online_wallpaper) ' "$ARGON_DEF" | tr '\n' ' ')"
else
  echo "    [警告] 未找到 $ARGON_DEF"
fi

echo "==== [diy-part2] 确保 erspan0 不会由配置产生 ====="
# .config 已关闭 gre/erspan 包; files/etc/uci-defaults/99-remove-erspan0
# 会在首次启动时清理任何残留 erspan0 接口/设备。
echo "    ✅ erspan0 清理脚本已随 files/ 编译进固件"

echo "==== [diy-part2] 完成 ====="
