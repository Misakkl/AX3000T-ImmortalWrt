#!/bin/bash
#
# diy-part1.sh —— 在更新 feeds 之前执行
# 参考 P3TERX/Actions-OpenWrt 的约定
#
# 作用：把本仓库需要用到的第三方 LuCI 包放进源码树的 package/ 目录，
#       这样 make defconfig 时才能看到并选中它们。
#

set -e

echo "=============================================="
echo " DIY part 1: 添加第三方主题 / 应用"
echo "=============================================="

# ------------------------------------------------------------------
# 1) LuCI 主题 Vantage（本仓库的默认主题）
#    https://github.com/anothaDev/luci-theme-vantage
#    仓库里同时带主题本体和配套 app / aps / traffic 三个插件
# ------------------------------------------------------------------
if [ ! -d "package/luci-theme-vantage" ]; then
	git clone --depth 1 https://github.com/anothaDev/luci-theme-vantage /tmp/vantage-src
	mkdir -p package
	cp -r /tmp/vantage-src/luci-theme-vantage package/
	cp -r /tmp/vantage-src/luci-app-vantage package/
	# 下面两个是可选附加组件，需要时取消注释
	# cp -r /tmp/vantage-src/luci-app-vantage-aps package/
	cp -r /tmp/vantage-src/luci-app-vantage-traffic package/
	rm -rf /tmp/vantage-src
fi

# ------------------------------------------------------------------
# 1.1) LuCI 应用：NFC WiFi 同步（作者 Misakkl）
#      https://github.com/Misakkl/luci-app-nfc-wifi
#      把当前 WiFi 的 SSID/密码写入 AX3000T 板载 FM11NT082C NFC 标签
#
#      硬件前提（已核实）：
#        - AX3000T DTS 有 &i2c0 + nfc@57 (compatible = "nt082c")
#        - 内核 CONFIG_I2C / I2C_CHARDEV / I2C_MT65XX 均为内置
#      软件依赖：i2c-tools（提供 i2ctransfer），已写进 config
#
#      钉 commit 保证可复现，升级时改 NFC_COMMIT 即可
# ------------------------------------------------------------------
NFC_COMMIT="def9241"
if [ ! -d "package/luci-app-nfc-wifi" ]; then
	mkdir -p package
	git clone https://github.com/Misakkl/luci-app-nfc-wifi /tmp/nfc-src
	cd /tmp/nfc-src && git checkout "$NFC_COMMIT" && cd - >/dev/null
	# 包目录只需 Makefile + htdocs + root，其余文档不进编译
	cp -r /tmp/nfc-src/. package/luci-app-nfc-wifi/
	rm -rf package/luci-app-nfc-wifi/.git
	rm -rf /tmp/nfc-src
	# 防御：确保脚本可执行（若仓库权限位再次被改坏，这里兜住）
	P=package/luci-app-nfc-wifi/root
	chmod 0755 "$P/etc/init.d/nfc-wifi-sync" "$P/usr/sbin/nfc-wifi-sync" 2>/dev/null || true
	chmod 0755 "$P/etc/uci-defaults/90-nfc-wifi" "$P/etc/hotplug.d/iface/99-nfc-wifi" 2>/dev/null || true
	echo "已加入 luci-app-nfc-wifi @ $NFC_COMMIT"
fi

# ------------------------------------------------------------------
# 2) 本仓库自带的本地包（目前为空占位，放自己的 ipk/源码目录用）
# ------------------------------------------------------------------
if [ -d "$GITHUB_WORKSPACE/package/local" ]; then
	mkdir -p package
	cp -r "$GITHUB_WORKSPACE/package/local" package/
fi

# ------------------------------------------------------------------
# 3) 自定义 overlay 文件（TOPDIR/files）
#    构建时 include/image.mk:423 会把 $(TOPDIR)/files 覆盖进 rootfs，
#    但 TOPDIR 是上游源码树，不是本仓库，所以要手动拷过去。
#    目前只有一个文件：etc/uci-defaults/99-set-default-lan-ip
#    —— 把默认 LAN 地址从 192.168.1.1 改成 10.10.14.1
# ------------------------------------------------------------------
if [ -d "$GITHUB_WORKSPACE/files" ]; then
	mkdir -p files
	cp -a "$GITHUB_WORKSPACE/files/." files/

	# 强制转换为 LF：CRLF 的 shell 脚本在 OpenWrt 上会报 not found，
	# 而 boot 时的 uci-defaults 失败是静默的，刷完只会发现地址没变。
	find files -type f -exec sed -i 's/\r$//' {} + 2>/dev/null || true

	# 保证 uci-defaults 脚本可执行（Windows 上 checkout 会丢权限位）
	find files/etc/uci-defaults -type f -exec chmod 0755 {} + 2>/dev/null || true

	echo "已安装自定义文件:"
	find files -type f -exec ls -l {} \;

	# 再校一遍：不能有 CRLF，必须可执行
	if grep -rIl $'\r' files/ >/dev/null 2>&1; then
		echo "ERROR: files/ 仍含 CRLF，停止编译" >&2
		exit 1
	fi
	test -x files/etc/uci-defaults/99-set-default-lan-ip \
		|| { echo "ERROR: 99-set-default-lan-ip 不可执行" >&2; exit 1; }
fi

# ------------------------------------------------------------------
# 4) 其它可选软件源（默认关闭，需要再打开）
# ------------------------------------------------------------------
# sed -i 's/^#\(.*helloworld\)/\1/' feeds.conf.default
# echo 'src-git passwall https://github.com/xiaorouji/openwrt-passwall' >>feeds.conf.default

echo "DIY part 1 完成。"
