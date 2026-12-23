#!/bin/bash
# nmcli wrapper for the connection types Quickshell.Networking can't set up itself.
#
#   wifi-connect.sh psk    <ifname> <ssid>                    (password on stdin)
#   wifi-connect.sh open   <ifname> <ssid>
#   wifi-connect.sh eap    <ifname> <ssid> <peap|ttls> <identity> (password on stdin)
#   wifi-connect.sh hidden <ifname> <ssid>                    (password on stdin, empty = open)
#   wifi-connect.sh rescan <ifname>
#
# Secrets come in on stdin to stay out of argv; a failure prints one readable line to stderr.

set -uo pipefail

mode=${1:?Usage: wifi-connect.sh <psk|open|eap|hidden|rescan> <ifname> [ssid] ...}
iface=${2:?missing interface}
ssid=${3:-}

wait_secs=30

read_secret() {
	IFS= read -r secret || true
	printf '%s' "$secret"
}

# UUIDs of every saved Wi-Fi profile whose SSID is exactly $1.
profiles_for() {
	local uuid type
	while IFS=: read -r uuid type; do
		[[ $type == 802-11-wireless ]] || continue
		[[ $(nmcli --get-values 802-11-wireless.ssid connection show uuid "$uuid" 2>/dev/null) == "$1" ]] && echo "$uuid"
	done < <(nmcli -t -f UUID,TYPE connection show)
}

delete_profiles() {
	local uuid
	for uuid in $(profiles_for "$1"); do
		nmcli connection delete uuid "$uuid" >/dev/null 2>&1
	done
}

# Runs nmcli, turning its "Error: ..." output into one short line on failure.
run() {
	local out
	if out=$(nmcli --wait "$wait_secs" "$@" 2>&1); then
		return 0
	fi
	local msg
	msg=$(grep -m1 -i 'error' <<<"$out" || head -n1 <<<"$out")
	msg=${msg#Error: }
	case ${msg,,} in
		*secrets* | *802.1x*supplicant* | *password*) msg="Wrong password" ;;
		*"no network with ssid"*) msg="Network not found -- try refreshing" ;;
		*timeout* | *"timed out"*) msg="Timed out connecting" ;;
		*"ip configuration"*) msg="Connected but got no IP address" ;;
	esac
	echo "${msg:-Connection failed}" >&2
	return 1
}

if [[ $mode != rescan && -z $ssid ]]; then
	[[ $mode == hidden ]] && echo "Enter the network name" >&2 || echo "missing SSID" >&2
	exit 2
fi

case $mode in
	rescan)
		# NM refuses a rescan while one is running; that isn't an error to the user.
		nmcli device wifi rescan ifname "$iface" >/dev/null 2>&1
		exit 0
		;;

	open)
		run device wifi connect "$ssid" ifname "$iface"
		;;

	psk)
		password=$(read_secret)
		[[ -n $password ]] || {
			echo "Enter a password" >&2
			exit 2
		}

		# Fixed in place, so the profile's other settings survive.
		uuid=$(profiles_for "$ssid" | head -n1)
		if [[ -n $uuid ]]; then
			case $(nmcli --get-values 802-11-wireless-security.key-mgmt connection show uuid "$uuid" 2>/dev/null) in
				wpa-psk | sae) field=psk ;;
				none) field=wep-key0 ;;
				*) field="" ;;
			esac
			if [[ -n $field ]] &&
				nmcli connection modify uuid "$uuid" "802-11-wireless-security.$field" "$password" >/dev/null 2>&1; then
				run connection up uuid "$uuid" ifname "$iface"
				exit
			fi
			# Profile of some other shape (or modify failed) -- start over.
			delete_profiles "$ssid"
		fi
		run device wifi connect "$ssid" password "$password" ifname "$iface"
		;;

	eap)
		method=${4:?missing EAP method}
		identity=${5:-}
		password=$(read_secret)
		[[ -n $identity ]] || {
			echo "Enter a username" >&2
			exit 2
		}
		[[ -n $password ]] || {
			echo "Enter a password" >&2
			exit 2
		}
		case $method in
			peap) phase2=mschapv2 ;;
			ttls) phase2=pap ;;
			*)
				echo "Unknown EAP method: $method" >&2
				exit 2
				;;
		esac

		delete_profiles "$ssid"
		if ! out=$(nmcli connection add type wifi ifname "$iface" con-name "$ssid" ssid "$ssid" \
			wifi-sec.key-mgmt wpa-eap \
			802-1x.eap "$method" \
			802-1x.phase2-auth "$phase2" \
			802-1x.identity "$identity" \
			802-1x.password "$password" 2>&1); then
			msg=$(head -n1 <<<"$out")
			echo "${msg#Error: }" >&2
			exit 1
		fi
		uuid=$(profiles_for "$ssid" | head -n1)
		run connection up uuid "$uuid" ifname "$iface"
		;;

	hidden)
		password=$(read_secret)
		delete_profiles "$ssid"
		if [[ -n $password ]]; then
			run device wifi connect "$ssid" password "$password" hidden yes ifname "$iface"
		else
			run device wifi connect "$ssid" hidden yes ifname "$iface"
		fi
		;;

	*)
		echo "Unknown mode: $mode" >&2
		exit 2
		;;
esac
