# SPDX-License-Identifier: GPL-2.0-only
#
# ZTE ZXHN G301 (enterprise G7615 V1 sibling, ZX279132 quad-core Cortex-A53):
#  - 1 GiB DDR (EL3 patch=bef80000, 32 MiB WOE offload @ 0x93000000)
#  - 256 MiB SPI-NAND (SkyHigh S35ML02G300, 128 KiB erase / 2 KiB page) on the
#    canonical Syzygy prod-single-104 layout: 13 MiB RO factory calibration
#    region (u-boot/others/parameter tags/wlan/wlan_ext) + 12 MiB 64-bit FIT
#    kernel @ 0x00d00000 + 1 MiB bootmeta + 104 MiB rootfs UBI + 125 MiB
#    rootfs_data UBI + 1 MiB RO bbt_reserved.
#  - MediaTek MT7916 DBDC Wi-Fi 6 on PCIe0/PCIe1 with WOE hardware offload
#    (caldata in the "wlan" partition); zmesh suite (zmeshd/zmesh-ctl + LuCI +
#    zmesh-agent/zmesh-backhaul) for Wi-Fi mesh; CPU (cpufreq) + NPU/CCI/NPPT
#    (luci-app-zte-oc) runtime frequency control.
#  - 4x RJ45: 1x 2.5GbE RTL8221B (C45 @ MDIO0 PHY 1 -> XMAC1/XPCS1/Uni-SerDes
#    Lane 1) + 3x 1GbE internal GE PHYs 0xb..0xd, same G7615 V1 wiring.
#  - XG-PON / 10G-EPON / GPON combo BOSA on &i2c0 (GN28L95), txp-gpios gpio2.2,
#    opsd-gpios gpio2.1.
#  - Dual USB 3.0 xHCI.

define Device/zte_g301
  $(Device/zte-zx279132-onu-syzygy)
  DEVICE_VENDOR := ZTE
  DEVICE_MODEL := ZXHN G301
  DEVICE_DTS := zx279132-zte-g301
  DEVICE_PACKAGES += \
	kmod-mt7915e \
	kmod-mt7916-firmware \
	wpad-openssl \
	zte-wlan-caldata \
	luci-app-cpufreq \
	luci-app-zte-oc \
	luci-app-zmesh \
	zmesh-agent \
	zmesh-backhaul \
	$(ZTE_WIFI_MESH_PACKAGES)
  SUPPORTED_DEVICES := zte,g301 zte,zxhn-g301
endef
TARGET_DEVICES += zte_g301
