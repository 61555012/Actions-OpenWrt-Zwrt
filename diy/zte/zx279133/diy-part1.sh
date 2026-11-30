#!/bin/bash
# DIY part 1: 在 feeds update 之前执行
# ZWRT 自带 feeds.conf.default 已覆盖 packages/luci/routing/telephony，
# 无需额外 feed。保留占位，方便以后追加 src-git。
set -e

echo "==== [diy-part1] ZWRT / zx279133: 无需额外 feed ===="
