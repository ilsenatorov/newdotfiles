#!/usr/bin/env bash
# Keep files matched between machines with Syncthing over Tailscale, through the
# always-on homeserver as the hub. Clients only ever link to the hub.
#
#   sync-setup.sh <peer-name> <peer-id> <peer-ip>   link a peer, share the folders; safe to re-run
#   sync-setup.sh --check                           refresh ignores and git's environment.d file, count conflict files,
#                                                   move stuck deleted-elsewhere folders to ~/sync-orphans
#   sync-setup.sh --status                          synced | syncing N | unsent N (receive-only folder) | paused | offline | off (exit 0 = safe to power off)
#   sync-setup.sh --info                            JSON: per-folder items/bytes still to send and receive
#   sync-setup.sh --pause | --resume                pause / resume syncing with the hub
#   sync-setup.sh --wait [secs]                     rescan, then wait until synced (default 120 s)
#
# `syncthing device-id` prints a machine's id. Ignore patterns go in <folder>/.stignore-shared
# (every machine) or <folder>/.stignore-local (this one).
# Undo: systemctl --user disable --now syncthing sync-check.timer
set -euo pipefail
export LC_ALL=C # the same ignore lists on every machine, whatever the locale

big_mb=100 # files over this stay on the machine that made them, unless git tracks them
# ponytail: inspected by the find below, not by Syncthing, which can't filter by size.
# A new big file can sync before the next --check run (every 15 min) lists it.

# Regenerated per machine, and each machine's copies wouldn't work on the others.
skip_dirs=(.venv venv node_modules __pycache__ .next .ruff_cache .mypy_cache .pytest_cache
	.snakemake .zmk .qmk wandb .wrangler)
# Stay on the machine that made them, whatever their size. No (?d): Syncthing must never delete them.
# The first match wins, so exceptions that git tracks come first.
local_only=('!tests/snapshots/*.pt' '*.pt' '*.pth' '*.ckpt' '*.safetensors' nosync)
# SYNC_FOLDERS: "id:path id:path", to try this on a scratch folder first.
read -ra folders <<<"${SYNC_FOLDERS:-projects:$HOME/Projects documents:$HOME/Documents pictures:$HOME/Pictures videos:$HOME/Videos claude-projects:$HOME/.claude/projects}"
state="${XDG_STATE_HOME:-$HOME/.local/state}/sync-check"
orphan_dir=${SYNC_ORPHANS:-$HOME/sync-orphans} # motd.sh reads this path too

prune=()
for d in "${skip_dirs[@]}"; do prune+=(-name "$d" -o); done
prune+=(-name .git)

# Syncthing can't delete a folder that holds ignored files; move it aside so nothing is lost. (?d) would delete them.
orphans() {
	local entry id path dir dst
	key=$(syncthing cli config gui apikey get 2>/dev/null) || return 0
	for entry in "${folders[@]}"; do
		id=${entry%%:*} path=${entry#*:}
		# sorted, so a parent goes first and takes its children with it
		while IFS= read -r dir; do
			[ -d "$path/$dir" ] || continue
			# Only when the hub really has it deleted, not on a stale error.
			[ "$(api "db/file?folder=$id&file=$(jq -rn --arg d "$dir" '$d|@uri')" |
				jq -r '.global.deleted')" = true ] || continue
			dst=$orphan_dir/$id/$dir
			[ -e "$dst" ] && dst+=.$(date +%Y%m%d-%H%M%S)
			mkdir -p "${dst%/*}"
			mv -- "$path/$dir" "$dst"
			echo "deleted elsewhere but held ignored files: moved $path/$dir to $dst"
		done < <(api "folder/errors?folder=$id" 2>/dev/null |
			jq -r '.errors[]? | select(.error | contains("contains ignored files")) | .path' | sort)
	done
}

# Only on change: Syncthing rescans the folder when its ignores change.
update() { if cmp -s "$1" "$2"; then rm -f "$1"; else mv "$1" "$2"; fi; }

ignores() {
	local path=$1 d tmp
	tmp=$(mktemp)
	touch "$path/.stignore-local"
	{
		echo '// Written by sync-setup.sh. Machine-only patterns go in .stignore-local.'
		echo '#include .stignore-big'
		echo '#include .stignore-local'
		echo '!/.stignore-shared'
		echo '.stignore-*'
		for d in "${skip_dirs[@]}"; do echo "(?d)$d"; done
		printf '%s\n' "${local_only[@]}"
		# Git's short-lived locks. Not plain *.lock: uv.lock and friends must sync.
		echo '(?d).git/*.lock'
		echo '(?d).git/**/*.lock'
		echo '(?d)**/.git/*.lock'
		echo '(?d)**/.git/**/*.lock'
		# Obsidian per-device UI state (would conflict between devices); kb vault's trash.
		echo '(?d).obsidian/workspace*.json'
		echo '(?d)**/.obsidian/workspace*.json'
		echo '(?d)/kb/.trash'
		echo '/.Trash-*'
		# Not touched into existence like -local: an empty new file could overwrite the synced one.
		if [ -e "$path/.stignore-shared" ]; then echo '#include .stignore-shared'; fi
	} >"$tmp"
	update "$tmp" "$path/.stignore"
}

# A background git status would rewrite a synced .git/index and conflict with the other machine's commit.
git_env() {
	local dir="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d" tmp
	mkdir -p "$dir"
	tmp=$(mktemp)
	echo 'GIT_OPTIONAL_LOCKS=0' >"$tmp"
	update "$tmp" "$dir/30-git-sync.conf"
}

check() {
	local entry path file rel top tmp conflicts=0
	git_env
	orphans # first, so the moved big files drop out of .stignore-big below
	for entry in "${folders[@]}"; do
		path=${entry#*:}
		[ -d "$path" ] || continue
		ignores "$path"
		tmp=$(mktemp)
		while IFS= read -r -d '' file; do
			# Skipping a file git tracks would show it as deleted on the other machines.
			top=$(git -C "${file%/*}" rev-parse --show-toplevel 2>/dev/null) &&
				git -C "$top" ls-files --error-unmatch -- "$file" >/dev/null 2>&1 && continue
			rel=${file#"$path"}
			printf '%s\n' "$rel" | sed -E 's/[][*?{}\\!]/\\&/g' >>"$tmp"
		done < <(find "$path" -xdev \( "${prune[@]}" \) -prune -o -type f -size +"$big_mb"M -print0)
		sort -o "$tmp" "$tmp"
		update "$tmp" "$path/.stignore-big"
		# Conflicts inside .git are the ones that matter, so this one looks there too.
		conflicts=$((conflicts + $(find "$path" -xdev -name '*.sync-conflict-*' -not -path '*/node_modules/*' -not -path '*/.stversions/*' | wc -l)))
	done
	mkdir -p "$state"
	echo "$conflicts" >"$state/conflicts"
}

api() { curl -fsS --max-time 5 -H "X-API-Key: $key" "http://127.0.0.1:8384/rest/$1" "${@:2}"; }

# Exit 0 only when it's safe (or chosen) to turn this machine off.
status() {
	if ! systemctl --user -q is-active syncthing.service 2>/dev/null ||
		! key=$(syncthing cli config gui apikey get 2>/dev/null); then
		echo off
		return 0
	fi
	local self peer id need=0 unsent=0 conns
	self=$(syncthing device-id)
	conns=$(api system/connections) || {
		echo off
		return 0
	}
	# Clients link only to the hub, so every other device is the hub.
	for peer in $(syncthing cli config devices list); do
		[ "$peer" = "$self" ] && continue
		[ "$(syncthing cli config devices "$peer" paused get)" = true ] && {
			echo paused
			return 0 # deliberate: the user chose not to sync, so don't hold up shutdown
		}
		[ "$(jq -r --arg p "$peer" '.connections[$p].connected' <<<"$conns")" = true ] || {
			echo offline
			return 1
		}
		# What the hub still lacks from us. needItems, not completion: 87 items rounds to 100.0%.
		need=$((need + $(api "db/completion?device=$peer" | jq '.needItems + .needDeletes')))
	done
	# What we still lack from the hub, i.e. on arrival.
	need=$((need + $(api db/completion | jq '.needItems + .needDeletes')))
	if ((need > 0)); then
		echo "syncing $need"
		return 1
	fi
	# Syncthing leaves a receive-only folder's local changes out of needItems.
	for id in $(syncthing cli config folders list); do
		unsent=$((unsent + $(api "db/status?folder=$id" | jq '.receiveOnlyTotalItems')))
	done
	if ((unsent > 0)); then
		echo "unsent $unsent"
		return 1
	fi
	echo synced
}

# up = still to send to the hub, down = still to receive.
info() {
	local self peer id out='[]' up down
	key=$(syncthing cli config gui apikey get 2>/dev/null) || {
		echo '[]'
		return 0
	}
	self=$(syncthing device-id)
	peer=$(syncthing cli config devices list | grep -vx "$self" | head -1 || true)
	for id in $(syncthing cli config folders list); do
		down=$(api "db/status?folder=$id" 2>/dev/null) || continue
		up='{"needItems":0,"needBytes":0}'
		[ -n "$peer" ] && up=$(api "db/completion?folder=$id&device=$peer" 2>/dev/null || echo "$up")
		out=$(jq -c --arg id "$id" --argjson d "$down" --argjson u "$up" \
			'. + [{id: $id, state: $d.state, downItems: ($d.needFiles + $d.needDeletes), downBytes: $d.needBytes,
			       upItems: ($u.needItems + $u.needDeletes + $d.receiveOnlyTotalItems),
			       upBytes: ($u.needBytes + $d.receiveOnlyChangedBytes)}]' <<<"$out")
	done
	echo "$out"
}

setpaused() {
	local self peer
	self=$(syncthing device-id)
	for peer in $(syncthing cli config devices list); do
		[ "$peer" = "$self" ] || syncthing cli config devices "$peer" paused set "$1"
	done
}

case "${1:-}" in
	--info)
		info
		exit
		;;
	--pause)
		setpaused true
		exit
		;;
	--resume)
		setpaused false
		exit
		;;
	--check)
		check
		exit
		;;
	--status)
		status
		exit
		;;
	--wait)
		deadline=$((SECONDS + ${2:-120}))
		# A just-saved file still reads as synced, so rescan first; mid-sync that would queue for minutes.
		if [ "$(status)" = synced ]; then
			key=$(syncthing cli config gui apikey get)
			api db/scan -X POST --max-time 30 >/dev/null || true
		fi
		until line=$(status); do
			# Waiting never clears unsent.
			((SECONDS < deadline)) && [[ $line != unsent* ]] || {
				echo "$line" >&2
				exit 1
			}
			sleep 2
		done
		echo "$line"
		exit
		;;
esac

if [ $# -ne 3 ]; then
	sed -n '5,11p' "$0" >&2
	exit 1
fi
peer_name=$1 peer_id=$2 peer_ip=$3

for tool in syncthing git curl; do
	command -v "$tool" >/dev/null || {
		echo "$tool is not installed" >&2
		exit 1
	}
done

# Ignores first, so nothing big or disposable can start syncing before they exist.
for entry in "${folders[@]}"; do mkdir -p "${entry#*:}"; done
check

# Without linger a user service only runs while that user is logged in.
[ "$(loginctl show-user "$USER" -p Linger --value)" = yes ] || sudo loginctl enable-linger "$USER"
systemctl --user enable --now syncthing.service
for _ in {1..30}; do
	syncthing cli config gui apikey get >/dev/null 2>&1 && break
	sleep 1
done

cfg=(syncthing cli config)
# Tailscale only: no relays, no discovery servers, nothing reported home.
for opt in global-ann-enabled local-ann-enabled relays-enabled natenabled; do
	"${cfg[@]}" options "$opt" set false
done
"${cfg[@]}" options uraccepted set -- -1
key=$("${cfg[@]}" gui apikey get)
curl -fsS -o /dev/null -X PATCH -H "X-API-Key: $key" -d '{"crashReportingEnabled":false}' \
	http://127.0.0.1:8384/rest/config/options

"${cfg[@]}" devices list | grep -x "$peer_id" >/dev/null ||
	"${cfg[@]}" devices add --device-id "$peer_id" --name "$peer_name" --addresses "tcp://$peer_ip:22000"
for entry in "${folders[@]}"; do
	id=${entry%%:*} path=${entry#*:}
	"${cfg[@]}" folders list | grep -x "$id" >/dev/null ||
		"${cfg[@]}" folders add --id "$id" --label "$id" --path "$path"
	# The watcher misses edits in a folder that was deleted and recreated, as git does in .git/objects.
	"${cfg[@]}" folders "$id" rescan-intervals set 120
	# SYNC_FOLDER_TYPE: sendonly or receiveonly for a one-way first sync. Set before sharing.
	"${cfg[@]}" folders "$id" type set "${SYNC_FOLDER_TYPE:-sendreceive}"
	"${cfg[@]}" folders "$id" devices list | grep -x "$peer_id" >/dev/null ||
		"${cfg[@]}" folders "$id" devices add --device-id "$peer_id"
done

units="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
mkdir -p "$units"
cat >"$units/sync-check.service" <<-'UNIT'
	[Unit]
	Description=Refresh Syncthing ignores and count conflict files

	[Service]
	Type=oneshot
	ExecStart=%h/dotfiles/sync-setup.sh --check
UNIT
cat >"$units/sync-check.timer" <<-'UNIT'
	[Unit]
	Description=Run sync-check every 15 minutes

	[Timer]
	OnCalendar=*:0/15
	Persistent=true

	[Install]
	WantedBy=timers.target
UNIT
systemctl --user daemon-reload
systemctl --user enable --now sync-check.timer

echo "Linked to $peer_name. This machine's id, for the other side:"
syncthing device-id
