# Actions-OpenWrt-Zwrt

基于 [61555012/Actions-OpenWrt-S20P](https://github.com/61555012/Actions-OpenWrt-S20P) 模板改造，使用 GitHub Actions 在线编译 [fxfall/ZWRT](https://github.com/fxfall/ZWRT)（ImmortalWrt 25.12.1 / Linux 7.3）固件。

## 目标机型

| 机型 | Target | Profile | 说明 |
|---|---|---|---|
| **ZTE ZXHN F7005MV3** | `zte / zx279133` | `DEVICE_zte_f7005mv3` | ZX279133 双核 A53，无 WiFi，256 MiB SPI-NAND（16M kernel + UBI） |
| **ZTE ZXHN G7615 V1** | `zte / zx279133` | `DEVICE_zte_g7615` | ZX279132 四核 A53，**带 WiFi MT7916**，Syzygy M6.17-OPEN `prod-single-104` 双 UBI（12M kernel + 104M rootfs + rootfs_data） |
| **ZTE ZXHN G301** | `zte / zx279133` | `DEVICE_zte_g301` | ZX279132 四核 A53，1 GiB DDR，**带 WiFi MT7916**，Syzygy M6.17-OPEN `prod-single-104` 双 UBI；板级 DTS / mk 由本仓库随构建注入（上游 next 尚未收录） |

架构：`aarch64_cortex-a53`

## 工作流

| 工作流 | 机型 | 配置 | 触发 |
|---|---|---|---|
| `.github/workflows/f7005mv3-zwrt.yml` | F7005MV3 | `configs/zte/zx279133/f7005mv3.config` | 手动 `workflow_dispatch`、`repository_dispatch`、每天北京时间 06:00 |
| `.github/workflows/g7615v1-zwrt.yml` | G7615 V1 | `configs/zte/zx279133/g7615v1.config` | 手动 `workflow_dispatch`、`repository_dispatch`、每天北京时间 06:30（与 F7005MV3 错峰） |
| `.github/workflows/g301-zwrt.yml` | G301 | `configs/zte/zx279133/g301.config` | 手动 `workflow_dispatch`、`repository_dispatch`、每天北京时间 07:00（与 F7005MV3 / G7615V1 错峰） |

> G7615 V1 使用**上游 `zte_g7615` 默认模板**（3 行 seed，其余由 `make defconfig` 按上游默认补全），`DEVICE_PACKAGES` 自带 WiFi：`kmod-mt7915e`、`kmod-mt7916-firmware`、`wpad-openssl`、`zte-wlan-caldata`（原生 `mac80211/mt76` + WOE 0-CPU 硬件卸载），工作流额外强制装配 **zmesh 套件**：`luci-app-zmesh`、`zmeshd`、`zmesh-ctl`、`zmeshd-ir`、`zmesh-agent`、`zmesh-backhaul`（上游 `next` 已把旧的 `zte-meshd` / `luci-app-zte-mesh` 改名为 `zmesh` 系列，之前 G7615V1 工作流校验旧包名导致“缺少 CONFIG_PACKAGE_zte-meshd”编译失败，已修正）。
>
> G301 使用本仓库 `diy/zte/zx279133/g301/` 下的板级文件（`zx279132-zte-g301.dts` + `zte_g301.mk`，1 GiB 内存布局），`diy-part1.sh` 在 feeds update 前把它们拷进 `target/linux/zte/`，配置为 `configs/zte/zx279133/g301.config`（syzygy 公共模板 + 与 G7615V1 相同的定制：Argon/OAF/SQM/CPU+NPU 调频/zmesh）；`zte_g301.mk` 的 `DEVICE_PACKAGES` 自带 WiFi + zmesh + 调频包。
>
> G7615 V1 / G301 构建时**不写入** `files/etc/config/network` 与 `files/etc/config/pon`，沿用上游 `board.d/02_network` 与 `zte-pon-tools` 默认配置，避免带入 F7005MV3 的 VLAN 63 / PPPoE 账号 / MAC。三个工作流的工具链、dl、ccache 缓存键互相独立，Releases 清理规则也按机型前缀隔离。

## 已做的定制

| 项目 | 说明 |
|---|---|
| 源码 | `fxfall/ZWRT`，分支 `next` |
| 配置 | `configs/zte/zx279133/f7005mv3.config`（由桌面 `.config` 精简生成）；`configs/zte/zx279133/g7615v1.config`（上游 `zte_g7615` 默认模板 seed + 相同定制） |
| WiFi（G7615 V1 / G301） | 原生 `mac80211/mt76` + WOE 0-CPU 卸载（`kmod-mt7915e` / `kmod-mt7916-firmware` / `wpad-openssl` / `zte-wlan-caldata`）；workflow 强制校验这些包已启用 |
| Mesh（G7615 V1 / G301） | **zmesh 套件**：`luci-app-zmesh` + `zmeshd` + `zmesh-ctl` + `zmeshd-ir` + `zmesh-agent` + `zmesh-backhaul`（LuCI 入口：ZMesh）；`luci-app-zmesh` 依赖自动拉入 `zmeshd`/`zmesh-ctl`/`zmeshd-ir`，workflow 强制校验 |
| G301 机型支持 | 上游 `fxfall/ZWRT next` 尚未收录 G301：板级文件放在 `diy/zte/zx279133/g301/`（`zx279132-zte-g301.dts`：1 GiB DDR、EL3 patch `bef80000`、WOE 预留、MT7916 双 PCIe；`zte_g301.mk`：syzygy `prod-single-104` 模板 + WiFi/zmesh/调频包），由 `diy-part1.sh` 拷入源码树 |
| 主题 | Argon **v3.2.0**（最新 release）+ `luci-app-argon-config` 主题设置 |
| 主题默认值 | 登录页样式 `centered`、在线壁纸来源 `bing` |
| WireGuard | 全部取消勾选（`kmod-wireguard` / `luci-proto-wireguard` / `wireguard-tools` 等） |
| erspan0 | **源码级关闭**：`diy-part1.sh` 把 `target/linux/zte/zx279133/config-*` 里的 `CONFIG_NET_IPGRE` / `CONFIG_NET_IPGRE_DEMUX` / `CONFIG_IPV6_GRE` 置为 `not set`，不编译 `ip_gre`/`ip6_gre`，不再出现 `erspan0`；不使用任何开机脚本 |
| CPU 性能调节（**所有机型**） | 启用 `cpufreq` 与 `luci-app-cpufreq`（系统 → CPU Freq 可调频）；F7005MV3 / G7615 V1 / G301 的 workflow 均强制 enable + 校验 |
| NPU/CCI/NPPT 频率调节（**所有机型**） | 启用 `luci-app-zte-oc`（系统 → NPU / CCI Frequency，`package/zte/luci-app-zte-oc`，ZX279133 与 ZX279132 通用，默认关闭，带 20s 确认回滚保护）；三个 workflow 均强制 enable + 校验 |
| 包签名校验 | 关闭：`files/etc/apk/config` 写入 `allow-untrusted`；`files/etc/opkg.conf` 写入 `option check_signature 0` |
| apk 源 | `files/etc/apk/repositories.d/distfeeds.list` 每条源**直接指向 `packages.adb`**（写成目录会被 apk 再拼 `<arch>/APKINDEX.tar.gz` → 404）；不存在的 `targets/zte/zx279133` 源已注释 |
| files/ | 仓库根目录 `files/` 在构建时合并进 `openwrt/files/`，**随固件编译** |
| OAF 用户列表 | `package/luci-app-oaf-lite`（C 采样器 `/usr/bin/oaf-lite`）+ `files/` 叠加层（LuCI 前端、oaf.db、574 规则特征库、oaf_live 快通道）；`backend npu`（mac-snap 计数），`diy-part2.sh` 在编译前把包复制进源码 |
| 主页在线主机 | **整体移除（前端+后端）**：`files/etc/uci-defaults/98-remove-online-hosts` 首启删除 `40_dhcp.js` / `clienttraffic.js` / `luci.client-limits`（rpcd ubus） / `zte-client-limits` / `client-limits` init 脚本；同时删除采集器 OUI 库 `oui.js`（OAF 图标库保留） |
| UPnP | **移除**：构建配置不选 `luci-app-upnp` / `miniupnpd-nftables` / `luci-i18n-upnp-zh-cn`（workflow 强制校验），`files/etc/uci-defaults/97-remove-upnp` 兜底清理残留 |
| SQM(NPU) | **默认打开**：`files/etc/uci-defaults/99-sqm-enable` 首启 `sqm-npu.wan.enabled=1` 并启用服务 |
| 工具链缓存 | `actions/cache` + Release(`toolchain-cache`) 双级缓存；另有 dl / ccache 缓存 |
| 发布 | 编译成功后固件上传到本仓库 Releases |

## 目录结构

```
.github/workflows/f7005mv3-zwrt.yml        # F7005MV3 编译工作流
.github/workflows/g7615v1-zwrt.yml         # G7615 V1 编译工作流（带 WiFi + zmesh）
.github/workflows/g301-zwrt.yml            # G301 编译工作流（带 WiFi + zmesh）
configs/zte/zx279133/f7005mv3.config       # F7005MV3 编译配置
configs/zte/zx279133/g7615v1.config        # G7615 V1 编译配置（上游 zte_g7615 默认模板 seed）
configs/zte/zx279133/g301.config           # G301 编译配置（syzygy 模板 + 定制 seed）
diy/zte/zx279133/diy-part1.sh              # feeds update 前（三机型共用；含 G301 板级文件注入）
diy/zte/zx279133/diy-part2.sh              # feeds update 后 / install 前（Argon，三机型共用）
diy/zte/zx279133/g301/                     # G301 板级定义（DTS + zte_g301.mk）
  zx279132-zte-g301.dts
  zte_g301.mk
files/                                     # 直接编译进固件
  etc/apk/repositories.d/distfeeds.list    # apk 源（必须 packages.adb 结尾）
  etc/apk/config                           # allow-untrusted（关闭签名校验）
  etc/opkg.conf                            # option check_signature 0（旧 opkg 固件）
  etc/config/{network,firewall,pon,oaf-lite}
  etc/shadow
  etc/fwxd/                                # OAF 特征库（574 规则）
  etc/sqm-npu/oaf.db                       # 应用识别库
  etc/uci-defaults/99-oaf-lite             # LuCI 缓存清理 + zh-cn lmo 安装
  etc/uci-defaults/98-remove-online-hosts  # 主页在线主机（前端+后端）移除
  etc/uci-defaults/97-remove-upnp          # UPnP 残留清理
  etc/uci-defaults/99-sqm-enable           # SQM 默认打开
  usr/lib/lua/luci/...                     # OAF 用户列表 LuCI 前端
  www/luci-static/resources/{oaf,oaf_status,oui}  # OAF 图标库/页面资源
package/luci-app-oaf-lite/                 # C 采样器包（diy-part2 复制进源码）
```

## 安全提醒

`files/` 中包含 PPPoE 账号密码与 `/etc/shadow` 的 root 密码哈希。本仓库按**私有仓库**创建；如需改为公开，请先移除这些敏感文件。另：请勿在聊天中明文发送 GitHub Token，一旦发送请立即吊销并重新生成。
> 注：G7615 V1 构建会自动排除 `files/etc/config/network` 与 `files/etc/config/pon`，不会把上述 PPPoE 账号带进 G7615 固件。
