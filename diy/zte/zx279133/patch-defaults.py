#!/usr/bin/env python3
"""源码级移除 ZWRT zte/zx279133 目标强制选中的 GRE / WireGuard / cpufreq / design。

为什么需要这个脚本：
  OpenWrt 里被 `select` 的符号，在 .config 写 "# xxx is not set" 会被 make defconfig
  重新打开；而 kmod-gre / kmod-wireguard 这类模块包一旦被选中，构建系统还会强行把内核
  CONFIG_NET_IPGRE / CONFIG_WIREGUARD 打开（模块包自己的 KCONFIG 会覆盖 target 的
  config-*）。这就是 erspan0 一直清不掉的原因。所以必须改源码：

  1. target/linux/zte/zx279133/target.mk        DEFAULT_PACKAGES
  2. target/linux/zte/image/pon-onus.mk         ZTE_ONU_COMMON_PACKAGES
  3. target/linux/zte/image/Config.in           ZTE_ZX279133_PLATFORM_COMMON 的 select
  4. package/kernel/linux/modules/zte.mk        kmod-zte-fnoffload 的 DEPENDS

用法（在 openwrt 源码根目录执行）：
  python3 patch-defaults.py
"""
import re
from pathlib import Path

TARGET_MK = Path('target/linux/zte/zx279133/target.mk')
PON_ONUS_MK = Path('target/linux/zte/image/pon-onus.mk')
IMAGE_CONFIG_IN = Path('target/linux/zte/image/Config.in')
ZTE_MODULES_MK = Path('package/kernel/linux/modules/zte.mk')

# 1) SoC 级 DEFAULT_PACKAGES 移除：GRE / WireGuard / CPU 调频
REMOVE_TARGET_DEFAULT = {
    'kmod-gre', 'kmod-gre6', 'gre', 'luci-proto-gre',
    'kmod-wireguard', 'wireguard-tools', 'luci-proto-wireguard',
    'cpufreq', 'luci-app-cpufreq', 'luci-i18n-cpufreq-zh-cn',
}

# 2) 机型公共包列表移除：design 主题（保留 bootstrap 作为兜底）
REMOVE_ONU_COMMON = {'luci-theme-design'}

# 3) Config.in 里 PLATFORM_COMMON 的 select 行
SELECT_REMOVE = re.compile(
    r'^\s*select\s+PACKAGE_'
    r'(kmod-gre|kmod-gre6|gre|kmod-wireguard|wireguard-tools|'
    r'luci-proto-gre|luci-proto-wireguard)'
    r'(\s+if\s+.*)?\s*$'
)

# 4) zte.mk 里 fnoffload 的 DEPENDS token
DEPENDS_TOKENS_REMOVE = {
    '+kmod-gre', '+IPV6:kmod-gre6', '+kmod-wireguard',
    '+kmod-gre6', '+PACKAGE_kmod-gre', '+PACKAGE_kmod-wireguard',
}


def patch_make_var(path: Path, var: str, remove: set) -> int:
    """按 token 重写 Makefile 变量块，去掉 remove 里的包名。"""
    if not path.is_file():
        print(f'    [警告] 未找到 {path}')
        return 0

    lines = path.read_text(encoding='utf-8').splitlines()
    head_re = re.compile(r'^(\s*%s\s*[:+]?=)\s*(.*)$' % re.escape(var))
    out, removed, i = [], 0, 0

    while i < len(lines):
        m = head_re.match(lines[i])
        if not m:
            out.append(lines[i])
            i += 1
            continue

        head, rest = m.group(1), m.group(2)
        tokens = rest.replace('\\', ' ').split()
        cont = lines[i].rstrip().endswith('\\')
        i += 1
        while cont and i < len(lines):
            tokens += lines[i].replace('\\', ' ').split()
            cont = lines[i].rstrip().endswith('\\')
            i += 1

        kept = [t for t in tokens if t not in remove]
        removed += len(tokens) - len(kept)
        if not kept:
            continue

        out.append(head + ' \\')
        for n, token in enumerate(kept):
            out.append('\t' + token + (' \\' if n < len(kept) - 1 else ''))

    path.write_text('\n'.join(out) + '\n', encoding='utf-8')
    print(f'    {path}: {var} 移除 {removed} 项')
    return removed


def patch_select_lines(path: Path) -> int:
    """删掉 Config.in 里 select PACKAGE_xxx 的行。"""
    if not path.is_file():
        print(f'    [警告] 未找到 {path}')
        return 0
    lines = path.read_text(encoding='utf-8').splitlines(True)
    kept, removed = [], 0
    for line in lines:
        if SELECT_REMOVE.match(line.rstrip('\n')):
            removed += 1
            print(f'      - {line.strip()}')
            continue
        kept.append(line)
    path.write_text(''.join(kept), encoding='utf-8')
    print(f'    {path}: select 移除 {removed} 行')
    return removed


def strip_depends_tokens(path: Path) -> int:
    """删掉 DEPENDS（含 \\ 续行）里指定的 token。"""
    if not path.is_file():
        print(f'    [警告] 未找到 {path}')
        return 0
    out, removed, in_depends = [], 0, False
    for line in path.read_text(encoding='utf-8').splitlines():
        if 'DEPENDS' in line:
            in_depends = True
        if not in_depends:
            out.append(line)
            continue

        body = line.rstrip()
        trailing = ''
        if body.endswith('\\'):
            body = body[:-1].rstrip()
            trailing = ' \\'
        indent = re.match(r'^\s*', body).group(0)
        tokens = body.strip().split()
        kept = [t for t in tokens if t not in DEPENDS_TOKENS_REMOVE]
        removed += len(tokens) - len(kept)
        in_depends = bool(trailing)
        # 续行被删空时整行丢弃，避免出现只有反斜杠的空行
        if kept:
            out.append(indent + ' '.join(kept) + trailing)
        elif not trailing:
            out.append('')  # 保留原行位置
    path.write_text('\n'.join(out) + '\n', encoding='utf-8')
    print(f'    {path}: DEPENDS 移除 {removed} 个 token')
    return removed


def main() -> int:
    total = 0
    total += patch_make_var(TARGET_MK, 'DEFAULT_PACKAGES', REMOVE_TARGET_DEFAULT)
    total += patch_make_var(PON_ONUS_MK, 'ZTE_ONU_COMMON_PACKAGES', REMOVE_ONU_COMMON)
    total += patch_select_lines(IMAGE_CONFIG_IN)
    total += strip_depends_tokens(ZTE_MODULES_MK)
    if total == 0:
        print('    [提示] 没有可移除项（可能已打过补丁或源码路径变更）')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
