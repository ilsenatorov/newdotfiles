#!/usr/bin/env bash
# "key value" lines for the dashboard footer; the update count comes last because it can take 10 s.
set -uo pipefail
dots=$(dirname "$(readlink -f "$0")")/../..
updates="${XDG_CACHE_HOME:-$HOME/.cache}/motd/updates"

fresh() { [ -n "$(find "$updates" -newer /var/log/pacman.log -mmin -360 2>/dev/null)" ]; }

echo "kernel $(uname -r | cut -d- -f1)"
{
	pacman -Q hyprland quickshell syncthing
	pacman -Q nvidia-utils || pacman -Q mesa
} 2>/dev/null | sed -E 's/ [0-9]+:/ /; s/-[^-]*$//; s/^nvidia-utils/nvidia/'
command -v claude >/dev/null && echo "claude $(claude --version | cut -d' ' -f1)"
echo "packages $(pacman -Qq | wc -l)"

fresh || "$dots/motd.sh" --refresh-updates
if fresh; then echo "updates $(<"$updates")"; else echo "updates ?"; fi
