# ImmortalWrt for Xiaomi Mi Router AX3000T

[![Build Firmware](https://github.com/Misakkl/AX3000T-ImmortalWrt/actions/workflows/build-firmware.yml/badge.svg)](https://github.com/Misakkl/AX3000T-ImmortalWrt/actions/workflows/build-firmware.yml)
[![Build U-Boot](https://github.com/Misakkl/AX3000T-ImmortalWrt/actions/workflows/build-uboot.yml/badge.svg)](https://github.com/Misakkl/AX3000T-ImmortalWrt/actions/workflows/build-uboot.yml)

为 **Xiaomi Mi Router AX3000T** 定制的 ImmortalWrt 25.12 固件编译仓库，每周自动检查上游更新。

- 固件源码：官方 [immortalwrt/immortalwrt](https://github.com/immortalwrt/immortalwrt) `openwrt-25.12`
- 默认主题：[anothaDev/luci-theme-vantage](https://github.com/anothaDev/luci-theme-vantage)
- 默认 LAN 地址：**10.10.14.1**

---

## 硬件参数

| 项目 | 参数 |
| --- | --- |
| SoC | MediaTek MT7981B (Filogic 820) |
| 内存 | 256MB DDR3 |
| 闪存 | 128MB SPI-NAND |
| 无线 | MT7976C (Wi-Fi 6, AX3000) |
| 网口 | 1× 1G WAN + 3× 1G LAN |
| 分区布局 | OpenWrt U-Boot layout（ubootmod，UBI 112MB） |
| 编译目标 | `mediatek / filogic` |

---

## 默认地址

刷完固件后：

| 用途 | 地址 |
| --- | --- |
| LuCI 管理界面 | **http://10.10.14.1** |
| SSH | `ssh root@10.10.14.1` |
| DHCP 池 | `10.10.14.100` ~ `10.10.14.249` |

出厂默认是 `192.168.1.1`，本固件用官方 Kconfig 机制改成 `10.10.14.1`：

```
CONFIG_IMAGEOPT=y
CONFIG_PREINITOPT=y
CONFIG_TARGET_DEFAULT_LAN_IP_FROM_PREINIT=y
CONFIG_TARGET_PREINIT_IP="10.10.14.1"
CONFIG_TARGET_PREINIT_BROADCAST="10.10.14.255"
```

工作方式：启用 `TARGET_DEFAULT_LAN_IP_FROM_PREINIT` 后，
`package/base-files/Makefile` 会生成 `/etc/board.d/99-lan-ip`，
首次启动时把 `10.10.14.1` 直接写进 `board.json`，`config_generate` 照着生成
`/etc/config/network`——**一生成就是对的，不是刷完再改**。

`files/etc/uci-defaults/99-set-default-lan-ip` 作为兜底：万一 board.d 机制失效，
它会在首次启动时再检查一次，且只在自己是出厂默认值时才改。

---

## 自动编译

两个触发方式：

| 触发 | 说明 |
| --- | --- |
| **定时** | 每周六 02:00（北京时间）自动检查上游，有更新才编译 |
| **手动** | Actions → Run workflow |

变更检测逻辑：解析上游分支最新 commit，与历史 Release 正文里记录的
`源码 commit` 比对，没变化就跳过，不浪费编译额度。

需要强制重编时，勾选 `force` 输入即可。

---

## 编译产物

```
immortalwrt-mediatek-filogic-YYYYMMDD-xiaomi_mi-router-ax3000t-ubootmod-squashfs-sysupgrade.itb
```

另附 `sha256sums`，刷机前建议核对。

---

## 刷机

### 1. 刷 U-Boot（只需一次）

本仓库同时编译 MTK DHCP U-Boot，产物在 Release 里，文件名形如：

```
bl2-mt7981_ax3000t_2025_md5-xxxxxxxx.bin
fip-mt7981_ax3000t_2025-Yuzhii-dhcpd-fixed-parts_md5-xxxxxxxx.bin
```

**前置条件**：设备上必须已有 ImmortalWrt/OpenWrt 系统（原厂固件没有 ssh/mtd）。

1. 先解锁 SSH（小米原厂需走官方流程）
2. 刷一个 ImmortalWrt 固件（本仓库产物即可，先不扩容）
3. 通过 SSH 写入 U-Boot：

```bash
scp bl2-*.bin fip-*.bin root@10.10.14.1:/tmp/
ssh root@10.10.14.1
cat /proc/mtd                    # 确认分区名
insmod mtd-rw i_want_a_brick=1   # 解锁分区写入
mtd write /tmp/bl2-*.bin BL2
mtd write /tmp/fip-*.bin FIP
mtd verify /tmp/bl2-*.bin BL2
mtd verify /tmp/fip-*.bin FIP
reboot
```

> ⚠️ **`bl2` 和 `fip` 是两个独立文件，fip 里不含 bl2，必须都刷。**
> 只刷 fip 会因 BL2 版本不匹配而无法启动。

### 2. 进 U-Boot Web

1. 断电，网线接 **LAN 口**
2. 按住 reset 不放，再插电源
3. 白灯闪几下转红灯时松手
4. 电脑设静态 IP `192.168.1.2/24`
5. 浏览器打开 `http://192.168.1.1`

### 3. 刷固件

在 U-Boot Web 上传 `*squashfs-sysupgrade.itb`，等待约 2 分钟自动重启。
完成后进 **http://10.10.14.1**。

> ⚠️ 刷 U-Boot 风险高，刷坏后普通方法救不回来。建议先备好 USB-TTL 串口线，
> 用 [MTK UARTBOOT](https://github.com/981213/mtk_uartboot) 做 ramboot 兜底。
> 刷之前务必在 Web UI 备份 BL2 和 FIP 分区。


---

## 默认配置说明

- 主题：**Vantage**（含中文语言包）
- 包管理器：**apk**（ImmortalWrt 25.12 默认，非 opkg）
- Web 服务器：`uhttpd` + `uhttpd-mod-ubus`
- 无线：`wpad-openssl`
- 共 **387** 个软件包

### 核心内置

| 类别 | 包 |
| --- | --- |
| 代理分流 | `luci-app-openclash`（含 kmod-tun / kmod-nft-tproxy / kmod-inet-diag / ruby / ruby-yaml / dnsmasq-full） |
| 网络加速 | `luci-app-sqm` + `kmod-tcp-bbr` |
| 端口映射 | `luci-app-upnp` + `miniupnpd-nftables` |
| 流量统计 | `luci-app-wifihistory`、`luci-app-nlbwmon` |
| 应用过滤 | `luci-app-appfilter` + `appfilter` + `kmod-oaf` |
| 文件管理 | `luci-app-filemanager`、`luci-app-commands`、`luci-app-ttyd` |
| 运维 | `luci-app-watchcat`、`luci-app-advanced-reboot`、`zram-swap` |
| 温度监控 | `luci-app-statistics`、`collectd-mod-thermal`、`lm-sensors` |

> OpenClash 首次使用前请先看 [OpenClash 断网排查](https://github.com/Misakkl/TR3000-256M-V1-ImmortalWrt/blob/main/OPENCLASH-断网排查.md)，
> 默认 DNS 用的是被墙的 DoH，在国内会表现为「一开就没网」。

---

## 软件源

ImmortalWrt 25.12 使用 **apk**，源配置在：

```
/etc/apk/repositories.d/distfeeds.list     # 官方源
/etc/apk/repositories.d/customfeeds.list   # 自定义源
/etc/apk/keys/                             # 签名公钥
```

常用操作：

```sh
apk update
apk add <包名>
apk del <包名>
apk search <关键词>
```

---

## 目录结构

```
.
├── .github/workflows/
│   ├── build-firmware.yml    # 固件编译
│   └── build-uboot.yml       # DHCP U-Boot 编译
├── config/
│   └── 256m.config           # 固件配置
├── files/                    # 自定义 overlay
│   └── etc/uci-defaults/
│       └── 99-set-default-lan-ip
├── diy-part1.sh              # feeds update 前执行
├── diy-part2.sh              # defconfig 前执行
├── feeds.conf.default
└── package/                  # 本地私有包（可选）
```

---

## 致谢

- [ImmortalWrt](https://github.com/immortalwrt/immortalwrt)
- [anothaDev/luci-theme-vantage](https://github.com/anothaDev/luci-theme-vantage)
- [weekdaycare/bl-mt798x-dhcpd](https://github.com/weekdaycare/bl-mt798x-dhcpd) — DHCP U-Boot
- [P3TERX/Actions-OpenWrt](https://github.com/P3TERX/Actions-OpenWrt) — CI 模板来源

## License

[MIT](LICENSE)
