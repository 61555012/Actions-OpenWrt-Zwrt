#!/usr/bin/env python3
"""从 ZWRT zte/zx279133 目标的默认包列表里移除指定包。

为什么需要这个脚本：
  target.mk 的 DEFAULT_PACKAGES 和 image/pon-onus.mk 的 ZTE_ONU_COMMON_PACKAGES
  会被 OpenWrt 转成 CONFIG_DEFAULT_xxx=y，进而 `select` 出 CONFIG_PACKAGE_xxx=y。
  这类 "被 select" 的符号，在 .config 里写 "# xxx is not set" 会被 make defconfig
  重新打开，所以必须在源码的默认包列表里删掉。

用法（在 openwrt 源码根目录执行）：
  python3 patch-defaults.py
"""
import re
from pathlib import Path

TARGET_MK = Path('target/linux/zte/zx279133/target.mk')
PON_ONUS_MK = Path('target/linux/zte/image/pon-onus.mk')

# 从 SoC 级 DEFAULT_PACKAGES 移除：GRE / WireGuard / CPU 调频
REMOVE_TARGET_DEFAULT = {
    'kmod-gre', 'kmod-gre6', 'gre',
    'luci-proto-gre',
    'kmod-wireguard', 'wireguard-tools', 'luci-proto-wireguard',
    'cpufreq', 'luci-app-cpufreq', 'luci-i18n-cpufreq-zh-cn',
}

# 从机型公共包列表移除：design 主题（保留 bootstrap 作为兜底）
REMOVE_ONU_COMMON = {'luci-theme-design'}


def patch(path: Path, var: str, remove: set) -> int:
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


def main() -> int:
    total = 0
    total += patch(TARGET_MK, 'DEFAULT_PACKAGES', REMOVE_TARGET_DEFAULT)
    total += patch(PON_ONUS_MK, 'ZTE_ONU_COMMON_PACKAGES', REMOVE_ONU_COMMON)
    if total == 0:
        print('    [提示] 没有可移除的包（可能源码已变更），请检查上面的路径')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
