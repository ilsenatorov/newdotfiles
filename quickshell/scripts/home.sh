#!/usr/bin/env bash
# Homeserver, tailnet and this machine's backup as one JSON line, for services/Home.qml.
#   home.sh [user@server]
set -uo pipefail
dots=$(dirname "$(readlink -f "$0")")/../..

server=null
if [ -n "${1:-}" ]; then
	# Sent over stdin so the server needs no matching checkout; one shared connection, not a login per poll.
	# shellcheck disable=SC2016 # expanded on the server
	out=$(timeout 15 ssh -o BatchMode=yes -o ConnectTimeout=5 -o ServerAliveInterval=5 -o ServerAliveCountMax=2 \
		-o ControlMaster=auto -o ControlPersist=10m -o ControlPath="${XDG_RUNTIME_DIR:-/tmp}/qs-home-%C" \
		"$1" 'bash -c "$(cat)" motd --json' <"$dots/motd.sh" 2>/dev/null) &&
		server=$(jq -ce 'select(.host)' <<<"$out") || server=null
fi

tailnet=null
if command -v tailscale >/dev/null; then
	tailnet=$(timeout 5 tailscale status --json 2>/dev/null | jq -c '{
		up: (.BackendState == "Running"),
		peers: [.Peer // {} | .[] | {name: (.DNSName | split(".")[0]), online: .Online,
			link: (if .CurAddr != "" then "direct" elif .Active then "relay" else "idle" end),
			seen: (.LastSeen | sub("\\.[0-9]+"; "") | fromdateiso8601? // 0)}] | sort_by((.online | not), -.seen)}')
	[ -n "$tailnet" ] || tailnet='{"up":false,"peers":[]}'
fi

backup=null
if [ -s "$HOME/.config/dotfiles/backup-repo" ]; then
	read -r last 2>/dev/null <"$HOME/.local/state/backup/last-success" || last=0
	case $(systemctl --user is-active backup.service 2>/dev/null) in active | activating) running=true ;; *) running=false ;; esac
	backup="{\"last\":$last,\"running\":$running}"
fi

jq -cn --argjson server "$server" --argjson tailnet "$tailnet" --argjson backup "$backup" '$ARGS.named'
