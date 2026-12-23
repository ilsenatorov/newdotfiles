#!/bin/sh
# Install the pixel_sakura variant of sddm-astronaut-theme from this repo.
# Needs root; everything it touches lives outside $HOME, so link.sh can't do this.
set -e

REPO="$(cd "$(dirname "$0")" && pwd)"
NAME=sddm-astronaut-theme
DST=/usr/share/sddm/themes/$NAME

[ "$(id -u)" -eq 0 ] || {
	echo "run with sudo" >&2
	exit 1
}

# Main.qml's Qt modules don't come with plain sddm.
if command -v pacman >/dev/null 2>&1; then
	pacman -S --needed --noconfirm sddm qt6-svg qt6-virtualkeyboard qt6-multimedia qt6-declarative noto-fonts
fi

# cp -R wouldn't remove leftovers of an earlier install.
rm -rf "$DST"
install -d "$DST"
cp -R "$REPO/theme/." "$DST/"

# The greeter's user can't read a 0700 home, so the image is copied into $DST.
if ! "$REPO/sync-wallpaper.sh" ${WALLPAPER:+"$WALLPAPER"}; then
	echo "WARNING: wallpaper sync failed; using a still of pixel_sakura.gif" >&2
	"$REPO/sync-wallpaper.sh" "$DST/Backgrounds/pixel_sakura.gif" ||
		sed -i 's|^Background=.*|Background=""|' "$DST/Themes/main.conf"
fi

# The font is found by family name, so it must be a system font (noto-fonts, above).
fc-cache -f >/dev/null

install -m 644 "$REPO/etc/sddm.conf" /etc/sddm.conf
install -d /etc/sddm.conf.d
install -m 644 "$REPO/etc/sddm.conf.d/virtualkbd.conf" /etc/sddm.conf.d/

CONF="$(getent passwd "${SUDO_USER:-root}" | cut -d: -f6)/.config/dotfiles/local.conf"
LAYOUT=$(sed -nE 's/^KB_LAYOUT=//; T; s/[[:space:]]+#.*$//; p' "$CONF" 2>/dev/null | tail -1)
localectl --no-convert set-x11-keymap "${LAYOUT:-us,ru}" "" "" grp:shifts_toggle

echo "installed. preview with: sddm-greeter-qt6 --test-mode --theme $DST"
