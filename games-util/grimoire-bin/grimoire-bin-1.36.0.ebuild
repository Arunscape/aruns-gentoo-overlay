# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit optfeature unpacker xdg

MY_PN="${PN/-bin}"

DESCRIPTION="Mod manager and companion tool for Deadlock"
HOMEPAGE="https://grimoiremods.com https://github.com/Slush97/grimoire"
SRC_URI="https://github.com/Slush97/${MY_PN}/releases/download/v${PV}/${MY_PN}_${PV}_amd64.deb"

S="${WORKDIR}"

LICENSE="MIT"
SLOT="0"
KEYWORDS="-* ~amd64"
RESTRICT="bindist mirror strip"

RDEPEND="
	>=app-accessibility/at-spi2-core-2.46.0:2
	app-crypt/libsecret
	dev-libs/expat
	dev-libs/glib:2
	dev-libs/nspr
	dev-libs/nss
	media-libs/alsa-lib
	media-libs/mesa[gbm(+)]
	net-print/cups
	sys-apps/dbus
	sys-apps/util-linux
	virtual/udev
	x11-libs/cairo
	x11-libs/gdk-pixbuf:2
	x11-libs/gtk+:3
	x11-libs/libX11
	x11-libs/libXScrnSaver
	x11-libs/libXcomposite
	x11-libs/libXdamage
	x11-libs/libXext
	x11-libs/libXfixes
	x11-libs/libXrandr
	x11-libs/libXtst
	x11-libs/libdrm
	x11-libs/libnotify
	x11-libs/libxcb
	x11-libs/libxkbcommon
	x11-libs/pango
	x11-misc/xdg-utils
"

QA_PREBUILT="
	opt/Grimoire/chrome-sandbox
	opt/Grimoire/chrome_crashpad_handler
	opt/Grimoire/grimoire
	opt/Grimoire/libffmpeg.so
	opt/Grimoire/libvk_swiftshader.so
	opt/Grimoire/libvulkan.so.1
	opt/Grimoire/resources/vpkmerge/vpkmerge-linux-x86_64
	opt/Grimoire/resources/app.asar.unpacked/node_modules/7zip-bin/linux/x64/7za
	opt/Grimoire/resources/app.asar.unpacked/node_modules/better-sqlite3/build/Release/*.node
"

src_prepare() {
	default

	# Remove non-x64 7zip-bin binaries to avoid foreign-arch QA warnings
	rm -rf opt/Grimoire/resources/app.asar.unpacked/node_modules/7zip-bin/mac \
		opt/Grimoire/resources/app.asar.unpacked/node_modules/7zip-bin/linux/{arm,arm64,ia32} || die

	# Use the /usr/bin symlink in the desktop entry
	sed -e "s|^Exec=/opt/Grimoire/${MY_PN}|Exec=${MY_PN}|" \
		-i usr/share/applications/${MY_PN}.desktop || die
}

src_install() {
	if [[ -f usr/share/doc/${MY_PN}/changelog.gz ]]; then
		gunzip usr/share/doc/${MY_PN}/changelog.gz || die
		dodoc usr/share/doc/${MY_PN}/changelog
	fi
	rm -rf usr/share/doc || die

	insinto /
	doins -r opt
	insinto /usr/share
	doins -r usr/share/applications usr/share/icons

	fperms +x \
		/opt/Grimoire/${MY_PN} \
		/opt/Grimoire/chrome_crashpad_handler \
		/opt/Grimoire/libffmpeg.so \
		/opt/Grimoire/libvk_swiftshader.so \
		/opt/Grimoire/libvulkan.so.1 \
		/opt/Grimoire/resources/vpkmerge/vpkmerge-linux-x86_64 \
		/opt/Grimoire/resources/app.asar.unpacked/node_modules/7zip-bin/linux/x64/7za \
		/opt/Grimoire/resources/app.asar.unpacked/node_modules/7zip-bin/7x.sh \
		/opt/Grimoire/resources/app.asar.unpacked/node_modules/better-sqlite3/build/Release/better_sqlite3.node \
		/opt/Grimoire/resources/app.asar.unpacked/node_modules/better-sqlite3/build/Release/test_extension.node

	fperms 4755 /opt/Grimoire/chrome-sandbox

	dosym -r /opt/Grimoire/${MY_PN} /usr/bin/${MY_PN}
}

pkg_postinst() {
	xdg_pkg_postinst
	optfeature "system tray icon support" dev-libs/libayatana-appindicator
	optfeature "GameMode support" games-util/gamemode
}
