#!/usr/bin/env bash
# Automatically bumps the grimoire-bin ebuild in a Gentoo overlay

# --- CONFIGURATION ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OVERLAY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CATEGORY="games-util"
PN="grimoire-bin"
PKG_DIR="${OVERLAY_DIR}/${CATEGORY}/${PN}"
REPO="Slush97/grimoire"

export DISTDIR="${HOME}/.cache/distfiles"
mkdir -p "${DISTDIR}"
# ---------------------

set -e

# Ensure required tools are installed
for tool in curl jq ebuild git; do
    if ! command -v "$tool" &> /dev/null; then
        echo "Error: Required tool '$tool' is not installed."
        exit 1
    fi
done

echo "Checking for latest release of ${REPO}..."

# 1. Fetch the latest release tag from GitHub API
LATEST_TAG=$(curl -s "https://api.github.com/repos/${REPO}/releases/latest" | jq -r '.tag_name')

if [[ -z "$LATEST_TAG" || "$LATEST_TAG" == "null" ]]; then
    echo "Error: Failed to fetch the latest tag from GitHub."
    exit 1
fi

# 2. Convert GitHub tag to Gentoo version format (e.g., v1.36.0 -> 1.36.0)
EBUILD_VER="${LATEST_TAG#v}"
EBUILD_NAME="${PN}-${EBUILD_VER}.ebuild"
EBUILD_PATH="${PKG_DIR}/${EBUILD_NAME}"

# 3. Check if the ebuild already exists
if [[ -f "$EBUILD_PATH" ]]; then
    echo "Package ${CATEGORY}/${PN} is already up to date at version ${EBUILD_VER}."
    exit 0
fi

echo "New version found: ${LATEST_TAG}. Creating ebuild ${EBUILD_NAME}..."

# Ensure directory exists
mkdir -p "${PKG_DIR}"
cd "${PKG_DIR}"

# 4. Generate the new ebuild file
cat << 'EOF' > "${EBUILD_NAME}"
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
EOF

# 5. Generate Manifest
echo "Generating Manifest..."
ebuild "${EBUILD_NAME}" manifest

# 6. Commit to Git
echo "Staging changes..."
git add "${EBUILD_NAME}" Manifest

# Only commit if there are changes staged
if ! git diff --cached --quiet; then
    echo "Committing to repository..."
    git commit -m "${CATEGORY}/${PN}: bump to ${EBUILD_VER}"

    if git rev-parse --is-inside-work-tree &>/dev/null; then
        echo "Pushing to remote..."
        if ! git push; then
            echo "Warning: git push failed. You may need to push manually."
        fi
    fi
else
    echo "No changes to commit."
fi

echo "Successfully processed ${CATEGORY}/${PN}-${EBUILD_VER}!"
