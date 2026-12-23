#!/usr/bin/env bash
# Set the wallpaper and regenerate the accent colour from it.
#
#   set-wallpaper.sh <file>          -> use that image directly
#   set-wallpaper.sh --set <rel>     -> path relative to ~/Pictures/Wallpapers
#   set-wallpaper.sh --list          -> print the wallpapers, one per line
#   set-wallpaper.sh --palette <rel> -> print a thumbnail path + its palette
set -euo pipefail

DOTS="${HOME}/dotfiles"
WALLDIR="${HOME}/Pictures/Wallpapers"
STATE="${DOTS}/hypr/wallpaper.conf"
CACHE="${XDG_CACHE_HOME:-${HOME}/.cache}"
PALDIR="${CACHE}/wallpaper-palettes"
SCHEME="scheme-vibrant"
# Tie-break for images with several candidate colours; without a TTY matugen can't ask.
PREFER="saturation"

die() {
	notify-send -u critical "Wallpaper" "$1" 2>/dev/null || true
	echo "$1" >&2
	exit 1
}

# Hashed path: wallpapers in different folders can share a name.
cache_key() { printf '%s' "$1" | sha1sum | cut -d' ' -f1; }

# Line 1 is the thumbnail, then one hex per line in the order quickshell/panels/Wallpaper.qml draws them.
palette_keys=(primary tertiary rainbow_red rainbow_orange rainbow_green rainbow_cyan rainbow_blue rainbow_purple)

print_palette() {
	local wall="$1" cache json filter
	cache="${PALDIR}/$(cache_key "$wall")"
	if [ -s "$cache" ] && [ ! "$wall" -nt "$cache" ]; then
		cat "$cache"
		return 0
	fi
	json=$(matugen -c "${DOTS}/matugen/config.toml" --dry-run -q -j hex \
		image "$wall" -t "$SCHEME" --prefer "$PREFER" 2>/dev/null) || return 1
	# matugen's JSON says .dark.color where its templates say .dark.hex.
	filter=$(printf '.colors.%s.dark.color, ' "${palette_keys[@]}")
	mkdir -p "$PALDIR"
	{
		printf '%s\n' "$wall"
		printf '%s' "$json" | jq -er "${filter%, }"
	} >"${cache}.tmp" || {
		rm -f "${cache}.tmp"
		return 1
	}
	# Renamed into place, so a killed run can't leave half a palette in the cache.
	mv -f "${cache}.tmp" "$cache"
	cat "$cache"
}

# Relative paths, not basenames: subfolders can share a filename.
list_wallpapers() {
	[ -d "$WALLDIR" ] || die "No wallpaper directory at $WALLDIR"
	local files=()
	mapfile -t files < <(find "$WALLDIR" -type f \
		\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) |
		sort)
	[ "${#files[@]}" -gt 0 ] || die "No wallpapers in $WALLDIR"
	printf '%s\n' "${files[@]#"${WALLDIR}"/}"
}

case "${1:-}" in
	--list)
		list_wallpapers
		exit 0
		;;
	--palette)
		[ -n "${2:-}" ] || die "--palette needs a path relative to $WALLDIR"
		print_palette "${WALLDIR}/${2}" || exit 1
		exit 0
		;;
	--set)
		[ -n "${2:-}" ] || die "--set needs a path relative to $WALLDIR"
		wall="${WALLDIR}/${2}"
		;;
	"")
		die "Usage: set-wallpaper.sh <file> | --set <rel> | --list | --palette <rel>"
		;;
	*)
		wall=$(realpath -s -- "$1")
		;;
esac

[ -f "$wall" ] || die "Not a file: $wall"

# ---- 1. colours ----------------------------------------------------------
matugen -c "${DOTS}/matugen/config.toml" image "$wall" \
	-t "$SCHEME" --prefer "$PREFER" >/dev/null ||
	die "matugen failed on $(basename "$wall")"

# ---- 2. wallpaper --------------------------------------------------------
cat >"$STATE" <<STATEFILE
# Written by hypr/scripts/set-wallpaper.sh -- edit that, not this.
# Read by hypr/scripts/wallpaper-daemon.sh (hyprpaper) and sddm/sync-wallpaper.sh.
WALLPAPER=${wall}
STATEFILE

"${DOTS}/hypr/scripts/wallpaper-daemon.sh" "$wall" || echo "wallpaper daemon failed to start (non-fatal)" >&2

# ---- 3. tell everything to re-read its colours ---------------------------
# starship's TOML has no include, so its config is rebuilt.
"${DOTS}/starship/build.sh" || echo "starship rebuild failed (non-fatal)" >&2

hyprctl reload >/dev/null 2>&1 || true
# Quickshell watches Colors.qml itself; kitty reloads on SIGUSR1.
pkill -USR1 -x kitty || true

# ---- 4. login screen -----------------------------------------------------
# Only with passwordless sudo: a wallpaper change must not block on a password prompt.
if [ -f /usr/share/sddm/themes/sddm-astronaut-theme/Themes/main.conf ]; then
	if sudo -n true 2>/dev/null; then
		sudo -n "${DOTS}/sddm/sync-wallpaper.sh" "$wall" >/dev/null 2>&1 ||
			echo "sddm sync failed (non-fatal)" >&2
	else
		echo "sddm not synced: needs 'sudo ${DOTS}/sddm/sync-wallpaper.sh'" >&2
	fi
fi

accent=$(grep -oE '#[0-9a-fA-F]{6}' "${DOTS}/quickshell/Colors.qml" | head -1)
# no notification daemon (install.sh, outside a session) is not a failure
notify-send "Wallpaper set" "$(basename "$wall")\nAccent ${accent}" || true
