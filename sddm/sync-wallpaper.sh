#!/usr/bin/env bash
# Give the installed SDDM theme the desktop's current wallpaper and accent.
#
#   sudo ./sync-wallpaper.sh              # use whatever hypr/wallpaper.conf says
#   sudo ./sync-wallpaper.sh <image>      # use that image
#
# Needs root. Edits only the installed copy, so re-running install.sh resets it.
set -euo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
DOTS="$(cd "$REPO/.." && pwd)"
# Overridable, to test on a copy of the theme.
DST="${DST:-/usr/share/sddm/themes/sddm-astronaut-theme}"
CONF="$DST/Themes/main.conf"

[ -w "$DST" ] || [ "$(id -u)" -eq 0 ] || {
	echo "run with sudo" >&2
	exit 1
}
[ -f "$CONF" ] || {
	echo "theme not installed; run sddm/install.sh first" >&2
	exit 1
}

wall="${1:-$(grep -oP '^\s*WALLPAPER=\K.*' "$DOTS/hypr/wallpaper.conf" | head -1)}"
[ -f "$wall" ] || {
	echo "not a file: $wall" >&2
	exit 1
}

# Always a still: video and gif backgrounds crash sddm-greeter-qt6 on this NVIDIA driver at boot.
case "${wall,,}" in
	*.mp4 | *.mkv | *.webm | *.mov | *.avi | *.m4v | *.gif)
		command -v ffmpeg >/dev/null || {
			echo "ffmpeg needed to extract a frame from $wall" >&2
			exit 1
		}
		tmp="$(mktemp --suffix=.png)"
		trap 'rm -f "$tmp"' EXIT
		ffmpeg -y -loglevel error -ss 3 -i "$wall" -frames:v 1 "$tmp" </dev/null >/dev/null 2>&1 ||
			ffmpeg -y -loglevel error -i "$wall" -frames:v 1 "$tmp" </dev/null >/dev/null 2>&1 ||
			{
				echo "ffmpeg could not read a frame from $(basename "$wall")" >&2
				exit 1
			}
		src="$tmp"
		;;
	*)
		src="$wall"
		;;
esac
ext="${src##*.}"
if ! cmp -s "$src" "$DST/Backgrounds/current.$ext"; then
	install -m 644 "$src" "$DST/Backgrounds/current.$ext"
fi
# Stale copies with another extension; pixel_sakura.gif is the theme's own fallback.
find "$DST/Backgrounds" -maxdepth 1 -type f \
	! -name "current.$ext" ! -name 'pixel_sakura.gif' ! -name '.gitignore' -delete

# By property name, so a reordered Colors.qml can't hand over the wrong colour.
qml_color() { # qml_color <property>
	sed -n "s/.*property color $1: \"\(#[0-9a-fA-F]*\)\".*/\1/p" \
		"$DOTS/quickshell/Colors.qml" | head -1
}
accent=$(qml_color accent)
accent_dim=$(qml_color accentDim)

# Desktop base: the fixed palette every other config gets via matugen.
base() { # base <name>
	jq -er ".base.$1" "$DOTS/matugen/base.json"
}

set_key() { # set_key <Key> <value>
	sed -i "s|^$1=.*|$1=\"$2\"|" "$CONF"
}

set_key Background "Backgrounds/current.$ext"
set_key HeaderTextColor "$accent"
set_key DateTextColor "$accent"
set_key UserIconColor "$accent"
set_key PasswordIconColor "$accent"
set_key SystemButtonsIconsColor "$accent"
set_key SessionButtonTextColor "$accent"
set_key VirtualKeyboardButtonTextColor "$accent"
set_key HighlightBorderColor "$accent"
set_key HighlightBackgroundColor "${accent_dim:-$accent}"
set_key LoginButtonBackgroundColor "${accent_dim:-$accent}"
set_key FormBackgroundColor "$(base bg)"
set_key BackgroundColor "$(base bg)"
set_key DimBackgroundColor "$(base bg)"
set_key LoginFieldBackgroundColor "$(base bg_alt)"
set_key PasswordFieldBackgroundColor "$(base bg_alt)"
set_key LoginFieldTextColor "$(base fg)"
set_key PasswordFieldTextColor "$(base fg)"
set_key PlaceholderTextColor "$(base dim)"
set_key TimeTextColor "$(base fg)"
set_key WarningColor "$(base red)"
set_key Font "MesloLGS NF"
set_key RoundCorners "12"

echo "sddm theme now uses $(basename "$wall") with accent $accent"
