#!/bin/sh
# Symlink every top-level config dir in this repo into ~/.config.
# Anything real in the way is moved to <name>.bak-<timestamp>, never deleted.
#
#   ./link.sh            link every dir (see below), prune dangling links
#   ./link.sh --server   same, but only the dirs a headless box can use
#   ./link.sh --unlink   remove every symlink this repo owns, restoring the
#                        newest .bak-* for each if one exists

# Not ~/.config configs: sddm goes to /usr/share, claude/ is linked by install.sh.
skip="sddm claude"

# Empty means every dir; --server narrows it to the terminal configs.
only=""
[ "$1" = "--server" ] && only="git nvim ranger starship"

# Restores the newest backup of $1, so --unlink never leaves a machine without a config.
restore_backup() {
	target="$1"
	# Globs expand sorted and the stamps sort by time, so the last match is the newest.
	newest=""
	for b in "${target}".bak-*; do
		[ -e "$b" ] && newest="$b"
	done
	if [ -n "$newest" ]; then
		echo "RESTORE $(basename "$target") <- $(basename "$newest")"
		mv "$newest" "$target"
	fi
}

# Every link into this repo, whether made by this script or by install.sh.
owned_links() {
	for dst in "$HOME"/.config/* "$HOME/.zshrc" "$HOME"/.claude/* "$HOME"/.claude/skills/* "$HOME"/.pi/agent/*; do
		case "$(readlink "$dst")" in
			"$HOME"/dotfiles/*) echo "$dst" ;;
		esac
	done
}

if [ "$1" = "--unlink" ]; then
	owned_links | while IFS= read -r dst; do
		echo "UNLINK  ${dst#"$HOME"/}"
		rm "$dst"
		restore_backup "$dst"
	done
	exit 0
fi

# `for i in */` below must walk the repo, not whatever dir install.sh was run from.
cd "$(dirname "$0")" || exit 1

stamp=$(date +%Y%m%d-%H%M%S)

# a freshly-provisioned user has no ~/.config yet; ln -s below would fail
mkdir -p "$HOME/.config"

for i in */; do
	bas=$(basename "$i")

	case " $skip " in
		*" $bas "*)
			echo "SKIP    $bas"
			continue
			;;
	esac
	if [ -n "$only" ]; then
		case " $only " in
			*" $bas "*) ;;
			*)
				echo "SKIP    $bas"
				continue
				;;
		esac
	fi
	src="$HOME/dotfiles/$bas"
	dst="$HOME/.config/$bas"

	# already pointing where we want it
	if [ "$(readlink "$dst")" = "$src" ]; then
		echo "OK      $bas"
		continue
	fi

	# something real is in the way -- keep it
	if [ -e "$dst" ] || [ -L "$dst" ]; then
		echo "BACKUP  $bas -> $bas.bak-$stamp"
		mv "$dst" "$dst.bak-$stamp"
	fi

	echo "LINK    $bas"
	ln -s "$src" "$dst"
done

# Prune links whose target has left the repo.
owned_links | while IFS= read -r dst; do
	[ -e "$dst" ] && continue
	echo "PRUNE   ${dst#"$HOME"/} (dangling -> $(readlink "$dst"))"
	rm "$dst"
done
