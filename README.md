# Actions-OpenWrt-Zwrt

基于 [61555012/Actions-OpenWrt-S20P](https://github.com/61555012/Actions-OpenWrt-S20P) 模板改造，使用 GitHub Actions 在线编译 [fxfall/ZWRT](https://github.com/fxfall/ZWRT)（ImmortalWrt 25.12.1 / Linux 7.3）固件。

## 目标机型

- **ZTE ZXHN F7005MV3**
- Target: `zte / zx279133`
- Profile: `DEVICE_zte_f7005mv3`
- 架构: `aarch64_cortex-a53`

## 工作流

`.github/workflows/f7005mv3-zwrt.yml`

触发方式：手动 `workflow_dispatch`、仓库 `repository_dispatch`、每天北京时间 06:00 定时构建。

## 已做的定制

| 项目 | 说明 |
|---|---|
| 源码 | `fxfall/ZWRT`，分支 `master` |
| 配置 | `configs/zte/zx279133/f7005mv3.config`（由桌面 `.config` 精简生成） |
| 主题 | Argon **v3.2.0**（最新 release）+ `luci-app-argon-config` 主题设置 |
| 主题默认值 | 登录页样式 `centered`、在线壁纸来源 `bing` |
| WireGuard | 全部取消勾选（`kmod-wireguard` / `luci-proto-wireguard` / `wireguard-tools` 等） |
| erspan0 | **源码级关闭**：`diy-part1.sh` 把 `target/linux/zte/zx279133/config-*` 里的 `CONFIG_NET_IPGRE` / `CONFIG_NET_IPGRE_DEMUX` / `CONFIG_IPV6_GRE` 置为 `not set`，不编译 `ip_gre`/`ip6_gre`，不再出现 `erspan0`；不使用任何开机脚本 |
| CPU 性能调节 | 移除 `cpufreq` 与 `luci-app-cpufreq`（配置 + 工作流断言双重保证） |
| 包签名校验 | 关闭：`files/etc/apk/config` 写入 `allow-untrusted`；`files/etc/opkg.conf` 写入 `option check_signature 0` |
| apk 源 | `files/etc/apk/repositories.d/distfeeds.list` 每条源**直接指向 `packages.adb`**（写成目录会被 apk 再拼 `<arch>/APKINDEX.tar.gz` → 404）；不存在的 `targets/zte/zx279133` 源已注释 |
| files/ | 仓库根目录 `files/` 在构建时合并进 `openwrt/files/`，**随固件编译** |
| 工具链缓存 | `actions/cache` + Release(`toolchain-cache`) 双级缓存；另有 dl / ccache 缓存 |
| 发布 | 编译成功后固件上传到本仓库 Releases |

## 目录结构

```
.github/workflows/f7005mv3-zwrt.yml        # 编译工作流
configs/zte/zx279133/f7005mv3.config       # 编译配置
diy/zte/zx279133/diy-part1.sh              # feeds update 前
diy/zte/zx279133/diy-part2.sh              # feeds update 后 / install 前（Argon）
files/                                     # 直接编译进固件
  etc/apk/repositories.d/distfeeds.list    # apk 源（必须 packages.adb 结尾）
  etc/apk/config                           # allow-untrusted（关闭签名校验）
  etc/opkg.conf                            # option check_signature 0（旧 opkg 固件）
  etc/config/{network,firewall,pon}
  etc/shadow
```

## 安全提醒

`files/` 中包含 PPPoE 账号密码与 `/etc/shadow` 的 root 密码哈希。本仓库按**私有仓库**创建；如需改为公开，请先移除这些敏感文件。另：请勿在聊天中明文发送 GitHub Token，一旦发送请立即吊销并重新生成。
