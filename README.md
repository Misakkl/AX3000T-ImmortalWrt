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

> ⚠️ **刷机有风险。** 全程不要断电，刷 U-Boot 前务必先备份分区。
> 建议备一根 USB-TTL 串口线（CH340/CP2102），刷坏时可拆机救回。

---

### 第 0 步：解锁 SSH（原厂固件必做）

小米原厂固件不开放 SSH，必须先解锁。**AX3000T 的解锁依赖固件漏洞，
新固件已修复，所以要先降级。**

> 参考资料：
> [小米AX3000T刷入OpenWrt](https://evergarden.top/posts/46bd59d5.html)、
> [AX3000T 开启 SSH](https://blog.mikus.ink/posts/%E5%B0%8F%E7%B1%B3ax3000t)
> —— 均为第三方笔记，步骤以实机为准。

#### 0.1 降级到 1.0.47

用小米官方「路由器修复工具」刷入 `1.0.47` 版本固件：

1. 下载小米路由器修复工具和 1.0.47 固件
2. 关闭 Windows 防火墙（**否则收不到刷机请求**）
3. 修复工具选好固件 → 按提示操作：
   - 断开路由器电源
   - 网线连接电脑和路由器 **LAN 口**
   - 用卡针顶住 **reset** 不放
   - 插上电源，等约 8 秒指示灯**快速闪烁**时松开 reset
   - 工具自动开始恢复
4. 恢复完成后重新上电，进后台确认版本已降级

#### 0.2 用 stok 漏洞开启 SSH

登录后台（`http://192.168.31.1`），从浏览器地址栏取出 `;stok=` 后面那串值。

把下面命令里的 `<STOK>` 替换成实际值，逐条执行。
**成功时返回 `{"code":0}`**，其它值说明 stok 或 IP 填错了。

```bash
# 1) 打开 SSH 开关
curl -X POST "http://192.168.31.1/cgi-bin/luci/;stok=<STOK>/api/misystem/arn_switch" \
  -d "open=1&model=1&level=%0Anvram%20set%20ssh_en%3D1%0A"

# 2) 提交 nvram
curl -X POST "http://192.168.31.1/cgi-bin/luci/;stok=<STOK>/api/misystem/arn_switch" \
  -d "open=1&model=1&level=%0Anvram%20commit%0A"

# 3) 把 dropbear 的 channel 改成 debug（让 SSH 无视未初始化状态）
curl -X POST "http://192.168.31.1/cgi-bin/luci/;stok=<STOK>/api/misystem/arn_switch" \
  -d "open=1&model=1&level=%0Ased%20-i%20's%2Fchannel%3D.*%2Fchannel%3D%22debug%22%2Fg'%20%2Fetc%2Finit.d%2Fdropbear%0A"

# 4) 启动 dropbear
curl -X POST "http://192.168.31.1/cgi-bin/luci/;stok=<STOK>/api/misystem/arn_switch" \
  -d "open=1&model=1&level=%0A%2Fetc%2Finit.d%2Fdropbear%20start%0A"

# 5) 清空 root 密码
curl -X POST "http://192.168.31.1/cgi-bin/luci/;stok=<STOK>/api/misystem/arn_switch" \
  -d "open=1&model=1&level=%0Apasswd%20-d%20root%0A"
```

> ⚠️ **这样开启的 SSH 是临时的，重启就失效。** 所以接着要先把固件刷好，
> 在 OpenWrt 里再固化。

#### 0.3 登录

```bash
ssh root@192.168.31.1      # 密码为空，直接回车
```

---

### 第 1 步：备份分区（非常重要）

```bash
# 先看分区表
cat /proc/mtd

# 备份关键分区到 /tmp
mkdir -p /tmp/bak
for p in BL2 FIP u-boot-env Factory bdinfo; do
    n=$(echo $p | tr 'A-Z' 'a-z')
    dd if=/dev/mtdblock$(grep ""$p"" /proc/mtd | sed 's/mtd\([0-9]*\).*/\1/') \
       of=/tmp/bak/$n.bin bs=128k 2>/dev/null
done
sha256sum /tmp/bak/*.bin
```

**立刻下载到电脑**（`/tmp` 重启就没了）：

```bash
scp root@192.168.31.1:/tmp/bak/*.bin ./
```

> `Factory` 分区含**无线校准数据**，丢了这个分区 WiFi 就废了，务必保存。

---

### 第 1.5 步：先获得一个带 mtd 的系统

刷 U-Boot 需要 **`mtd` 命令**和**可写的 bootloader 分区**，
小米原厂固件两者都不具备。所以中间必须有一个 OpenWrt 类系统。

> 为什么不能直接刷本仓库固件？
> 本仓库固件是 **ubootmod 布局**，需要先把 U-Boot 换掉才能装。
> 这是先有鸡还是先有蛋的问题，所以中间要垫一个固件。

两条路，按你的现状选：

#### 路径 A：机器上已经是 OpenWrt/ImmortalWrt/Kwrt（最省事）

比如已经刷过 Kwrt 或别的 OpenWrt 衍生版，直接：

```bash
# 装 mtd-rw（提供 insmod mtd-rw）
opkg install kmod-mtd-rw      # apk 系统则 apk add kmod-mtd-rw
insmod mtd-rw i_want_a_brick=1
```

然后直接跳到 **第 2 步**。

#### 路径 B：机器还是小米原厂固件

解锁 SSH 后先刷一个 **stock 布局**的 OpenWrt 固件（不改分区）：

1. 在官方 OpenWrt 下载页，找 AX3000T 的 **stock 布局** sysupgrade 镜像
   （文件名里通常是 `xiaomi_mi-router-ax3000t`，**不带** `ubootmod`）
2. 解锁 SSH 后 `sysupgrade` 刷入：

```bash
# 把镜像传到路由器
scp openwrt-*-xiaomi_mi-router-ax3000t-squashfs-sysupgrade.bin root@192.168.31.1:/tmp/
ssh root@192.168.31.1
sysupgrade -n /tmp/openwrt-*-xiaomi_mi-router-ax3000t-squashfs-sysupgrade.bin
```

3. 重启后系统地址会变（OpenWrt 官方默认 `192.168.1.1`，本仓库 `10.10.14.1`），
   按实际登录，再装 `mtd-rw`，进入第 2 步

> ⚠️ **这一步刷的必须是 stock 布局**，不能是本仓库的 ubootmod 固件——
> ubootmod 固件在旧 U-Boot 下装不上。

---

### 第 2 步：刷 U-Boot

本仓库的 U-Boot 在 Release 里，两个文件：

```
bl2-mt7981_ax3000t_an8855_2025_md5-xxxxxxxx.bin
fip-mt7981_ax3000t_an8855_2025-Yuzhii-dhcpd-fixed-parts_md5-xxxxxxxx.bin
```

> **本仓库按 AN8855 交换机（新批次硬件）编译**，产物文件名带 `an8855`。
> 如果你的机器是早期 MT7531 批次，把 `build-uboot.yml` 里的
> `BOARD=ax3000t_an8855` 改成 `BOARD=ax3000t` 重新编译即可。
> 两个变体的分区表完全一致（都是 `112m(ubi)`），只差交换机驱动，
> 刷错不会变砖，但网口会异常。

```bash
scp bl2-*.bin fip-*.bin root@192.168.31.1:/tmp/
ssh root@192.168.31.1

# 解锁分区写入
insmod mtd-rw i_want_a_brick=1

# 两个分区都要写
mtd write /tmp/bl2-*.bin BL2
mtd write /tmp/fip-*.bin FIP

# 校验
mtd verify /tmp/bl2-*.bin BL2
mtd verify /tmp/fip-*.bin FIP
reboot
```

> ⚠️ **`bl2` 和 `fip` 是两个独立文件，fip 里不含 bl2，必须都刷。**
> 只刷 fip 会因 BL2 版本不匹配而无法启动。

---

### 第 3 步：进 U-Boot Web 恢复界面

1. 断电，网线接路由器 **LAN 口**
2. 按住 **reset** 不放，再插电源
3. 白灯闪几下后转**红灯**时松手
4. 电脑网卡设静态 IP `192.168.1.2/24`
5. 浏览器打开 **http://192.168.1.1**

> U-Boot 的 `192.168.1.1` 是 bootloader 自带地址，与固件的 `10.10.14.1` 无关。

---

### 第 4 步：刷固件

在 U-Boot Web 里上传本仓库的 `*squashfs-sysupgrade.itb`，等待约 2 分钟自动重启。

完成后访问 **http://10.10.14.1**，首次登录无密码。

> 进系统后建议立刻 `passwd` 设置 root 密码。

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
