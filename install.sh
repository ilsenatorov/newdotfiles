#!/usr/bin/env bash
# Full setup for this dotfiles repo on Arch / Manjaro.
#
#   ./install.sh                 packages + links + shell + theme
#   ./install.sh --no-packages   only links, shell and theme (no pacman/AUR)
#   ./install.sh --no-aur        skip the AUR step (optional extras only)
#   ./install.sh --sddm          also install the SDDM theme (needs sudo)
#   ./install.sh --minimal       core desktop only: no ranger previews, no extras
#   ./install.sh --server        headless box: shell, nvim, git and ranger only,
#                                 no desktop (pass it on every re-run too)
#   ./install.sh --reconfigure   redo hardware detection: back up and rewrite
#                                 ~/.config/dotfiles/{local.conf,local.lua} and
#                                 ~/.zshrc.local from fresh probes, then run
#                                 ./configure.sh's pickers
#   ./install.sh --list-packages print every package this script would install,
#                                 one per line, and exit (used by `make doctor`)
#
# Everything here is idempotent: re-running it is the supported way to pick up
# new packages after a `git pull`. It never deletes a config -- link.sh moves
# anything real out of the way to <name>.bak-<timestamp>, and this script does
# the same for --reconfigure.
set -euo pipefail

DOTS="${HOME}/dotfiles"
NO_PACKAGES=0
NO_AUR=0
WITH_SDDM=0
MINIMAL=0
SERVER=0
RECONFIGURE=0
LIST_PACKAGES=0

for arg in "$@"; do
	case "$arg" in
		--no-packages) NO_PACKAGES=1 ;;
		--no-aur) NO_AUR=1 ;;
		--sddm) WITH_SDDM=1 ;;
		--minimal) MINIMAL=1 ;;
		--server) SERVER=1 ;;
		--reconfigure) RECONFIGURE=1 ;;
		--list-packages) LIST_PACKAGES=1 ;;
		-h | --help)
			sed -n '2,16p' "$0" | sed 's/^# \?//'
			exit 0
			;;
		*)
			echo "unknown option: $arg" >&2
			exit 1
			;;
	esac
done

stamp="$(date +%Y%m%d-%H%M%S)"
# The GPUs, probed once: 20-va.conf, ~/.zshrc.local and local.conf all key off it.
gpus="$(lspci -mm 2>/dev/null | grep -Ei 'VGA compatible controller|3D controller' || true)"
has_nvidia=0
grep -qi nvidia <<<"$gpus" && has_nvidia=1
# Write $2 to file $1 unless it already exists, UNLESS --reconfigure was
# passed, in which case the existing file (if any) is backed up first. Used
# for every per-machine file this script generates: local.conf, local.lua,
# ~/.zshrc.local. Mirrors 20-va.conf's "detect once, never overwrite" contract.
write_local() {
	dst="$1"
	content="$2"
	if [ -f "$dst" ]; then
		if [ "$RECONFIGURE" -eq 1 ]; then
			bak="${dst}.bak-${stamp}"
			echo "BACKUP  $(basename "$dst") -> $(basename "$bak")"
			cp "$dst" "$bak"
		else
			echo "OK      $(basename "$dst")"
			return 0
		fi
	fi
	printf '%s' "$content" >"$dst"
	echo "WROTE   $dst"
}

# Symlink $2 -> $1, moving anything real at $2 aside to $2.bak-<stamp> first.
# Already-correct links are left alone. link.sh does the same for ~/.config.
link_file() {
	if [ "$(readlink "$2" 2>/dev/null)" = "$1" ]; then
		echo "OK      ${2#"$HOME"/}"
		return 0
	fi
	if [ -e "$2" ] || [ -L "$2" ]; then
		echo "BACKUP  ${2#"$HOME"/} -> $(basename "$2").bak-${stamp}"
		mv "$2" "$2.bak-${stamp}"
	fi
	echo "LINK    ${2#"$HOME"/}"
	ln -s "$1" "$2"
}

say() { printf '\n\033[1;36m==>\033[0m %s\n' "$1"; }
warn() { printf '\033[1;33mWARN\033[0m %s\n' "$1" >&2; }
die() {
	printf '\033[1;31mERROR\033[0m %s\n' "$1" >&2
	exit 1
}

# Fresh clone: seed the generated theme files from their committed snapshot so
# the desktop is themed before the wallpaper step (or SUPER+T, w) ever runs
# matugen. Never overwrites a file that already exists -- those are this
# machine's actual last-set theme, not stale defaults.
seed_theme_defaults() {
	say "generated theme defaults"
	while IFS= read -r -d '' src; do
		rel="${src#"${DOTS}/matugen/defaults/"}"
		dst="${DOTS}/${rel}"
		if [ -f "$dst" ]; then
			echo "OK      $rel"
		else
			mkdir -p "$(dirname "$dst")"
			cp "$src" "$dst"
			echo "SEEDED  $rel"
		fi
	done < <(find "${DOTS}/matugen/defaults" -type f -print0)
}

# ---------------------------------------------------------------- sanity ----
[ "$(id -u)" -ne 0 ] || die "run as your normal user, not root (it sudos where needed)"

# link.sh and every script in here hardcode ~/dotfiles, and so do the configs
# themselves (ranger -r, matugen output paths). A clone
# somewhere else does not work without editing all of them.
repo="$(cd "$(dirname "$0")" && pwd)"
[ "$repo" = "$DOTS" ] || die "this repo must live at ${DOTS} (found: ${repo})"

command -v pacman >/dev/null || die "this installer is Arch/Manjaro only (no pacman)"

if [ "$SERVER" -eq 1 ]; then
	[ "$WITH_SDDM" -eq 0 ] || die "--sddm is a desktop option; it can't be combined with --server"
	# The only AUR package is GTK polish.
	NO_AUR=1
fi

# ------------------------------------------------------------- packages ----
# Repo packages. Split so --minimal can drop the tail groups.
PKGS_DESKTOP=(
	# compositor + session
	hyprland uwsm hyprlock hypridle hyprsunset hyprshot hyprpolkitagent hyprpaper
	xdg-desktop-portal-hyprland xdg-desktop-portal-gtk polkit
	# bar, notifications, menus, dashboard -- all quickshell now
	# (see quickshell/); rofi is gone, its last six menus were ported
	quickshell
	# terminal, shell, prompt, files
	kitty zsh starship ranger
	# theming
	matugen
	# clipboard + screenshots + screen recording
	cliphist wl-clipboard wl-clip-persist grim slurp swappy wf-recorder
	# media / hardware keys -- pavucontrol dropped, the quickshell Audio
	# panel (SUPER+T, a) replaces its default-sink slider
	mpv playerctl brightnessctl libpulse
	pipewire pipewire-pulse wireplumber
	# network + bluetooth -- network-manager-applet dropped, the bar's
	# network module + Network panel (SUPER+T, n) replace it
	# blueman: its applet (XDG autostart, started by uwsm) is the Bluetooth
	# agent that answers PIN/passkey prompts for the Bluetooth panel
	networkmanager bluez bluez-utils blueman
	# used by the scripts -- qrencode is the Network panel's Wi-Fi share QR,
	# gum draws configure.sh's pickers
	git jq curl ffmpeg imagemagick libnotify fzf qrencode gum
	# fallback if hyprsunset is ever missing
	wlsunset
)
PKGS_FONTS=(
	ttf-meslo-nerd ttf-nerd-fonts-symbols-mono
	noto-fonts noto-fonts-emoji papirus-icon-theme bibata-cursor-theme
)
# ranger's scope.sh previews -- everything it shells out to. Image previews
# themselves need no package here: kitty decodes them itself (see ranger/rc.conf).
PKGS_RANGER=(
	w3m highlight ffmpegthumbnailer mediainfo perl-image-exiftool
	atool 7zip unrar odt2txt transmission-cli elinks lynx
	# plocate: ranger's `l` (fzf_locate in ranger/commands.py)
	plocate
)
PKGS_SDDM=(sddm qt6-svg qt6-virtualkeyboard qt6-multimedia qt6-declarative)
# Terminal/dev tooling that .zshrc, git/config and nvim/ assume is present.
# The linters (shellcheck, shfmt, luacheck) are only needed to run check.sh;
# dropped by --minimal along with the ranger preview tools.
# tree-sitter-cli: nvim-treesitter (main branch) builds parsers with it.
# syncthing, restic: sync-setup.sh and backups across machines; jq for its --status,
# fuse3 for backup.sh --browse.
PKGS_CLI=(neovim tree-sitter-cli eza bat fd zoxide ripgrep git-delta lazygit syncthing restic jq fuse3)
PKGS_LINT=(shellcheck shfmt luacheck)
# --server: what the linked configs need on a box with no desktop.
# npm and unzip: mason installs pyright/bashls and lua_ls with them.
# kitty-terminfo: plain ssh from kitty, without the terminal package itself.
PKGS_SERVER=(
	"${PKGS_CLI[@]}"
	git zsh starship fzf ranger highlight atool 7zip mediainfo
	kitty-terminfo npm unzip
)

# AUR. adw-gtk3 is optional polish the GTK config picks up on its own if present.
AUR_OPTIONAL=(adw-gtk3)

if [ "$LIST_PACKAGES" -eq 1 ]; then
	if [ "$SERVER" -eq 1 ]; then
		printf '%s\n' "${PKGS_SERVER[@]}"
		exit 0
	fi
	printf '%s\n' \
		"${PKGS_DESKTOP[@]}" "${PKGS_FONTS[@]}" "${PKGS_CLI[@]}" \
		"${PKGS_RANGER[@]}" "${PKGS_LINT[@]}" "${PKGS_SDDM[@]}" \
		"${AUR_OPTIONAL[@]}"
	exit 0
fi

if [ "$NO_PACKAGES" -eq 0 ]; then
	pkgs=("${PKGS_DESKTOP[@]}" "${PKGS_FONTS[@]}" "${PKGS_CLI[@]}")
	[ "$MINIMAL" -eq 1 ] || pkgs+=("${PKGS_RANGER[@]}" "${PKGS_LINT[@]}")
	[ "$WITH_SDDM" -eq 0 ] || pkgs+=("${PKGS_SDDM[@]}")
	[ "$SERVER" -eq 0 ] || pkgs=("${PKGS_SERVER[@]}")

	say "installing ${#pkgs[@]} repo packages"
	sudo pacman -S --needed --noconfirm "${pkgs[@]}"

	if [ "$NO_AUR" -eq 0 ]; then
		helper=""
		for h in yay paru trizen pacaur; do
			command -v "$h" >/dev/null && {
				helper="$h"
				break
			}
		done
		if [ -n "$helper" ]; then
			say "installing AUR packages with $helper"
			"$helper" -S --needed --noconfirm "${AUR_OPTIONAL[@]}" ||
				warn "AUR install failed (optional: ${AUR_OPTIONAL[*]})"
		else
			warn "no AUR helper found (yay/paru/trizen/pacaur); skipping optional ${AUR_OPTIONAL[*]}"
		fi
	fi
fi

# ---------------------------------------------------------------- links ----
say "linking configs into ~/.config"
if [ "$SERVER" -eq 1 ]; then
	"${DOTS}/link.sh" --server
else
	"${DOTS}/link.sh"
fi

# .zshrc sits at the repo root, so link.sh (which only walks directories) does
# not touch it.
link_file "${DOTS}/.zshrc" "${HOME}/.zshrc"

# git/ is symlinked to ~/.config/git by link.sh above, but git only reads
# $XDG_CONFIG_HOME/git/config as a FALLBACK below ~/.gitconfig -- an existing
# ~/.gitconfig would silently shadow the repo's config forever. Move it aside
# once, same as the .zshrc step above.
gitconfig_bak=""
if [ -e "${HOME}/.gitconfig" ] || [ -L "${HOME}/.gitconfig" ]; then
	gitconfig_bak="${HOME}/.gitconfig.bak-${stamp}"
	echo "BACKUP  .gitconfig -> $(basename "$gitconfig_bak")"
	mv "${HOME}/.gitconfig" "$gitconfig_bak"
fi

# ~/.config/git/config.local: per-machine git identity, included from the end
# of git/config. Seeded from the ~/.gitconfig just backed up (if any), so
# name/email survive the move; never overwritten after that except with
# --reconfigure -- same contract as local.conf/local.lua/~/.zshrc.local.
say "per-machine git identity (~/.config/git/config.local)"
git_name=""
git_email=""
if [ -n "$gitconfig_bak" ] && [ -f "$gitconfig_bak" ]; then
	git_name=$(git config -f "$gitconfig_bak" user.name 2>/dev/null || true)
	git_email=$(git config -f "$gitconfig_bak" user.email 2>/dev/null || true)
elif [ -f "${HOME}/.config/git/config.local" ]; then
	# Later runs (--reconfigure): ~/.gitconfig is long gone, keep the current identity.
	git_name=$(git config -f "${HOME}/.config/git/config.local" user.name 2>/dev/null || true)
	git_email=$(git config -f "${HOME}/.config/git/config.local" user.email 2>/dev/null || true)
fi
git_local_content="# Per-machine git identity, included from the end of ~/.config/git/config.
# Generated once by install.sh, never overwritten after that -- hand-edit freely.
[user]
	name = ${git_name:-CHANGE ME}
	email = ${git_email:-change-me@example.com}
"
write_local "${HOME}/.config/git/config.local" "$git_local_content"

# ------------------------------------------------------------------ zsh ----
# .zshrc sources oh-my-zsh and lists zsh-autosuggestions / zsh-syntax-highlighting
# as oh-my-zsh plugins, which means they have to be clones under $ZSH_CUSTOM --
# the /usr/share copies from the repo packages are not on oh-my-zsh's plugin path.
say "oh-my-zsh and plugins"
if [ ! -d "${HOME}/.oh-my-zsh" ]; then
	# warn rather than die: a CI smoke-test container may have no network
	# egress or a $HOME oh-my-zsh can't write to; the rest of the install
	# (links, theme, per-machine config) is still worth completing.
	# Fetched first: `sh -c "$(curl ...)"` runs an empty script (exit 0) when offline.
	if ! omz=$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh) ||
		! RUNZSH=no KEEP_ZSHRC=yes sh -c "$omz"; then
		warn "oh-my-zsh install failed (no network? re-run install.sh once it's reachable)"
	fi
else
	echo "OK      oh-my-zsh"
fi

ZSH_CUSTOM="${HOME}/.oh-my-zsh/custom"
clone_plugin() {
	dst="${ZSH_CUSTOM}/plugins/$1"
	if [ -d "$dst" ]; then echo "OK      $1"; else
		echo "CLONE   $1"
		git clone --depth 1 "$2" "$dst"
	fi
}
if [ -d "${HOME}/.oh-my-zsh" ]; then
	clone_plugin zsh-autosuggestions https://github.com/zsh-users/zsh-autosuggestions
	clone_plugin zsh-syntax-highlighting https://github.com/zsh-users/zsh-syntax-highlighting
else
	warn "no ~/.oh-my-zsh; skipping zsh-autosuggestions/zsh-syntax-highlighting clone"
fi

# ~/.zshrc.local: per-machine env/aliases that .zshrc's last line sources.
# Prefilled from an NVIDIA probe (the Wayland/VS Code workaround only applies
# there); never overwritten after that except with --reconfigure.
say "per-machine shell tail (~/.zshrc.local)"
zshrc_local_content="# Per-machine zsh tail, sourced from the end of ~/dotfiles/.zshrc. Generated
# once by install.sh, never overwritten after that -- hand-edit freely.
"
if [ "$SERVER" -eq 0 ]; then
	zshrc_local_content="${zshrc_local_content}
export CLAUDE_OBSIDIAN_VAULT=\"\$HOME/Documents/MyKnowledgeVault\"
"
fi
if [ "$has_nvidia" -eq 1 ]; then
	zshrc_local_content="${zshrc_local_content}
# VS Code: native Wayland backend segfaults on this NVIDIA setup; force XWayland
alias code=\"code --ozone-platform=x11\"
"
fi
zshrc_local_content="${zshrc_local_content}
[ -r \"\$HOME/.local/bin/env\" ] && . \"\$HOME/.local/bin/env\"
"
write_local "${HOME}/.zshrc.local" "$zshrc_local_content"

if [ "${SHELL##*/}" != "zsh" ]; then
	say "making zsh the login shell"
	chsh -s /usr/bin/zsh || warn "chsh failed; run 'chsh -s /usr/bin/zsh' yourself"
fi

# -------------------------------------------------------------- claude -----
# Same contract as pi: ~/.claude is mostly machine state (credentials,
# sessions, projects/, plugin caches), left alone. claude/ holds what is worth
# sharing and is symlinked in: CLAUDE.md, settings.json (Claude Code rewrites
# it in place, so /config changes show up dirty in git).
# settings.json's env block points CLAUDE_CODE_PLUGIN_DIRS at
# claude/plugins/kitty-images, so that mod loads straight from the repo.
say "claude code config (~/.claude)"
mkdir -p "${HOME}/.claude"
for f in CLAUDE.md settings.json; do
	link_file "${DOTS}/claude/$f" "${HOME}/.claude/$f"
done
# skills one by one: ~/.claude/skills also holds synced and hand-installed ones
mkdir -p "${HOME}/.claude/skills"
for s in "${DOTS}"/claude/skills/*/; do
	link_file "${s%/}" "${HOME}/.claude/skills/$(basename "$s")"
done

# enabledPlugins only names plugins; install them (and their marketplaces) so
# a fresh box has the same set. Both commands are idempotent.
if command -v claude >/dev/null && command -v jq >/dev/null; then
	while IFS=$'\t' read -r name repo; do
		claude plugin marketplace add "$repo" >/dev/null 2>&1 ||
			warn "claude marketplace add failed for $name ($repo)"
	done < <(jq -r '.extraKnownMarketplaces // {} | to_entries[] | [.key, .value.source.repo] | @tsv' "${DOTS}/claude/settings.json")
	while IFS= read -r plugin; do
		if claude plugin install "$plugin" >/dev/null 2>&1; then
			echo "OK      claude plugin $plugin"
		else
			warn "claude plugin install failed for $plugin (no network? re-run install.sh once it's reachable)"
		fi
	done < <(jq -r '.enabledPlugins // {} | to_entries[] | select(.value) | .key' "${DOTS}/claude/settings.json")
	# Local mods need no install, but one that fails validation (e.g. a lost
	# .claude-plugin/plugin.json) is silently not loaded -- say so here.
	for mod in "${DOTS}"/claude/plugins/*/; do
		if claude plugin validate "$mod" >/dev/null 2>&1; then
			echo "OK      claude mod $(basename "$mod")"
		else
			warn "claude mod $(basename "$mod") fails validation: claude plugin validate $mod"
		fi
	done
else
	warn "claude or jq not found; claude/ config linked but plugins not installed"
fi

# ------------------------------------------------------------- server ------
# A headless box stops here: everything below configures the desktop session or
# the pi agent; claude, above, runs on both. nvim and starship still need their
# seeded colours.
if [ "$SERVER" -eq 1 ]; then
	seed_theme_defaults
	"${DOTS}/starship/build.sh" || warn "starship build failed"
	say "done"
	cat <<EOF
Next:
  * log in again to get zsh
  * after a git pull:       ./install.sh --server   (idempotent)
EOF
	exit 0
fi

# -------------------------------------------------------- session env ------
# Under UWSM only what the systemd user manager exports reaches apps started as
# scopes, so locale lives here rather than in hyprland.lua.
say "session environment"
mkdir -p "${HOME}/.config/environment.d"
if [ ! -f "${HOME}/.config/environment.d/10-locale.conf" ]; then
	cat >"${HOME}/.config/environment.d/10-locale.conf" <<'EOF'
# Force English UI messages for the whole systemd user session
LANG=en_US.UTF-8
LANGUAGE=en_US:en
LC_MESSAGES=en_US.UTF-8
EOF
	echo "WROTE   ~/.config/environment.d/10-locale.conf"
else
	echo "OK      ~/.config/environment.d/10-locale.conf"
fi

# GPU video decode is genuinely per-machine (this repo runs on both an
# NVIDIA-only desktop and an Intel/NVIDIA Optimus laptop), so it cannot live in
# a git-tracked config -- ~/.config/hypr is a symlink into this repo (see
# link.sh), so anything written there would sync verbatim to every machine.
# 20-va.conf lives in ~/.config/environment.d instead, is never overwritten
# once present (hand-edit it freely), and is read both by the systemd user
# environment (LIBVA_DRIVER_NAME, for VAAPI apps in general).
if [ ! -f "${HOME}/.config/environment.d/20-va.conf" ]; then
	if echo "$gpus" | grep -qi intel; then
		# Intel iGPU present: on a laptop (Optimus or not) it is what actually
		# drives the display, so VAAPI via iHD is correct even with an NVIDIA
		# dGPU alongside it for offload -- and forcing LIBVA_DRIVER_NAME=iHD
		# keeps VAAPI off that dGPU entirely.
		driver=iHD
	elif echo "$gpus" | grep -qi nvidia; then
		# NVIDIA and no Intel: NVIDIA's bundled nvidia_drv_video.so VAAPI shim
		# SIGFPEs on vaInitialize, so LIBVA_DRIVER_NAME is deliberately left
		# unset -- there's no known-good VAAPI driver here to steer apps to
		# (nvidia-vaapi-driver would need to be installed separately).
		driver=""
	elif echo "$gpus" | grep -Eqi 'amd|ati|radeon'; then
		driver=radeonsi
	else
		driver=""
	fi

	{
		echo "# GPU video decode, detected at install time from:"
		echo "#   ${gpus:-<lspci found no VGA/3D controller>}"
		echo "# Not re-generated once this file exists -- edit freely, or delete"
		echo "# and re-run install.sh to redetect."
		[ -n "$driver" ] && echo "LIBVA_DRIVER_NAME=${driver}"
	} >"${HOME}/.config/environment.d/20-va.conf"
	echo "WROTE   ~/.config/environment.d/20-va.conf${driver:+ (driver=${driver})}"
else
	echo "OK      ~/.config/environment.d/20-va.conf"
fi

# ------------------------------------------------------- local config ----
# Everything that would be WRONG if copied verbatim to another PC: UI scale,
# which bar modules run, which pollers are worth their cost, monitor rules,
# workspace pinning, keyboard layout. ~/.config/dotfiles/ is not a directory
# link.sh manages, so it can never become a symlink into this repo -- same
# reasoning as 20-va.conf above, generalised. local.conf (flat KEY=value) is
# read by shell scripts and quickshell/Local.qml; local.lua (a Lua table) is
# read by hypr/hyprland.lua for the knobs that are structured and
# Hyprland-only. Prefilled from cheap hardware probes below; edit either
# freely afterwards, or redo detection with --reconfigure.
say "per-machine desktop config (~/.config/dotfiles)"
mkdir -p "${HOME}/.config/dotfiles"

mem_kb=$(awk '/MemTotal/ { print $2 }' /proc/meminfo 2>/dev/null || echo 0)
ncores=$(nproc 2>/dev/null || echo 1)
weak=0
# ~4GB / 2 cores is this repo's own "small" box -- see hypr/hyprland.lua and
# quickshell/Theme.qml comments for what UI_SCALE actually changes.
[ "$mem_kb" -lt 6000000 ] 2>/dev/null && weak=1
[ "$ncores" -le 2 ] 2>/dev/null && weak=1

# Only what the probes change is written as a live key; everything else stays
# a comment, so the defaults in quickshell/Local.qml (and later changes to
# them) keep applying -- a written-out default would freeze it on this box.
probed=""
[ "$has_nvidia" -eq 1 ] || probed+="SVC_GPU=0"$'\n'
if [ "$weak" -eq 1 ]; then
	probed+="UI_SCALE=0.8
SVC_WEATHER=0
SVC_CLAUDE_USAGE=0
SYSMON_INTERVAL_FAST=4000
SYSMON_INTERVAL_SLOW=20000
"
fi

local_conf_content="# Per-machine overrides -- read by quickshell/Local.qml, hypr/hyprland.lua
# and shell scripts. Easiest changed with ./configure.sh. Generated once by
# install.sh from hardware probes (mem=${mem_kb}kB cores=${ncores}
# nvidia=${has_nvidia}); never overwritten after that except with
# --reconfigure. An absent key means the default shown in the comment.

# --- probed on this machine ----------------------------------------------
${probed:-# (nothing -- every default fits)
}
# --- defaults (uncomment to override) ---------------------------------------
# UI_SCALE=1.0                 # every size in the shell
# FONT=                        # blank = MesloLGS NF
# BAR_LEFT=workspaces,clock,battery
# BAR_CENTER=media             # empty value = that pill hidden
# BAR_RIGHT=network,bluetooth,audio,notifications,status,language
# SVC_WEATHER=1                # 0 stops the poller, not just the widget
# WEATHER_LAT=                 # weather is off until both are set; 2 decimals is plenty
# WEATHER_LON=
# HOMESERVER=                  # user@host for the bar's house icon and the dashboard
# SVC_CLAUDE_USAGE=1
# SVC_GPU=1
# SYSMON_INTERVAL_FAST=2000
# SYSMON_INTERVAL_SLOW=10000
# KB_LAYOUT=us,ru             # graphite is applied to the TOTEM and ErgoDox only
# AUTOSTART_HYPRIDLE=0         # next login
# AUTOSTART_WALLPAPER=1
# WALLPAPER=                   # seeds hypr/wallpaper.conf on first run
"
first_configure=0
[ -f "${HOME}/.config/dotfiles/local.conf" ] || first_configure=1
write_local "${HOME}/.config/dotfiles/local.conf" "$local_conf_content"

# Detected outputs, offered as commented-out examples -- hyprctl usually isn't
# running yet during a fresh install (no session up), so this falls back to
# the DRM connector list. jq (a PKGS_DESKTOP package) is required for the
# hyprctl path -- monitors -j nests other "name" keys (workspaces, etc.) that
# a plain grep would also match.
if command -v hyprctl >/dev/null && command -v jq >/dev/null &&
	outs=$(hyprctl monitors -j 2>/dev/null) && [ -n "$outs" ]; then
	conns=$(echo "$outs" | jq -r '.[].name' 2>/dev/null)
else
	conns=$(for f in /sys/class/drm/*/status; do
		[ "$(cat "$f" 2>/dev/null)" = "connected" ] || continue
		basename "$(dirname "$f")" | sed 's#^card[0-9]*-##'
	done 2>/dev/null)
fi

local_lua_content="-- Per-machine overrides for hypr/hyprland.lua -- monitor rules and workspace
-- pinning. See local.conf (sibling file, ./configure.sh) for everything else.
-- Generated once by install.sh; never overwritten after that except with
-- --reconfigure. Both blocks below are commented out, so hyprland.lua's
-- generic defaults (eDP-1 + catch-all monitor, workspaces 1-10 split across screens left to right) stand
-- until you fill one in.
--
-- Detected outputs at install time:$(for c in $conns; do printf '\n--   %s' "$c"; done)

return {
    monitors = {
        -- { output = \"DP-1\", mode = \"preferred\", position = \"auto\", scale = 1 },
        -- { output = \"\",     mode = \"preferred\", position = \"auto\", scale = 1 }, -- catch-all
    },

    -- { first_workspace, last_workspace, monitor }. monitor can be a
    -- connector (\"DP-1\") or, more stable across replugs, \"desc:<hyprctl
    -- monitors description>\".
    -- workspaces = {
    --     { 1, 5,  \"eDP-1\" },
    --     { 6, 10, \"desc:Dell Inc. DELL P2422H F4JL9D3\" },
    -- },

    -- gaps_out = 8,  -- keep matching Theme.barMarginSide if UI_SCALE changes it
}
"
write_local "${HOME}/.config/dotfiles/local.lua" "$local_lua_content"

# The probes above only guess; let a human pick on a first install or a
# --reconfigure. configure.sh itself no-ops without a terminal or gum.
if [ "$first_configure" -eq 1 ] || [ "$RECONFIGURE" -eq 1 ]; then
	say "per-machine settings (./configure.sh -- rerun any time)"
	"${DOTS}/configure.sh" || warn "configure.sh failed; rerun it later"
fi

seed_theme_defaults

# ------------------------------------------------------------------ pi -----
# The pi coding agent's user dir (~/.pi/agent) also holds auth.json,
# models-store.json, npm/ (installed packages) and sessions/ -- all machine
# state, left alone. The three files worth sharing live in this repo under
# pi/: AGENTS.md (global instructions), settings.json (settings + package
# list, see docs/packages.md) and models.json (custom providers / model
# overrides, see docs/models.md). All are symlinked, not copied: pi reads
# AGENTS.md, and rewrites settings.json/models.json in place (package
# installs, /settings, /model Ctrl+S), so a machine that changed something
# shows those files dirty until you commit -- that writes back to the repo
# by design.
say "pi agent config (~/.pi/agent)"
mkdir -p "${HOME}/.pi/agent"
for f in AGENTS.md settings.json models.json; do
	link_file "${DOTS}/pi/$f" "${HOME}/.pi/agent/$f"
done

# Packages listed in settings.json are not auto-installed for the user scope
# (that startup auto-install is project-scoped only), so make sure this
# machine has them. pi install is idempotent.
if command -v pi >/dev/null; then
	if command -v jq >/dev/null; then
		while IFS= read -r pkg; do
			[ -z "$pkg" ] && continue
			if pi install "$pkg" >/dev/null 2>&1; then
				echo "OK      pi package $pkg"
			else
				warn "pi install failed for $pkg (no network? re-run install.sh once it's reachable)"
			fi
		done < <(jq -r '.packages[]?' "${DOTS}/pi/settings.json" 2>/dev/null)
	else
		warn "jq not installed; not verifying pi packages (missing ones show up on first pi run)"
	fi
else
	warn "pi not found in PATH; pi/ config linked but packages not installed"
fi

# ---------------------------------------------------------- user units ----
# hyprpolkitagent ships its own user unit (WantedBy=graphical-session.target);
# hyprland.lua deliberately does not exec it.
if [ -n "$(systemctl --user list-unit-files --no-legend hyprpolkitagent.service 2>/dev/null)" ]; then
	say "enabling hyprpolkitagent user unit"
	systemctl --user enable hyprpolkitagent.service >/dev/null 2>&1 ||
		warn "could not enable hyprpolkitagent.service"
fi

# ---------------------------------------------------------- wallpaper ----
# The wallpaper itself is not in git (too large), and neither is
# hypr/wallpaper.conf any more (it's machine state, see .gitignore) -- but the
# generated colors.* files were just seeded from matugen/defaults/ above, so
# the desktop comes up themed either way.
say "wallpaper and accent colour"
wall=""
[ -f "${DOTS}/hypr/wallpaper.conf" ] &&
	wall=$(sed -n 's/^WALLPAPER=//p' "${DOTS}/hypr/wallpaper.conf" | tail -1)
[ -z "$wall" ] && [ -f "${HOME}/.config/dotfiles/local.conf" ] &&
	wall=$(sed -nE 's/^WALLPAPER=//; T; s/[[:space:]]+#.*$//; p' "${HOME}/.config/dotfiles/local.conf" | tail -1)

if [ -n "$wall" ] && [ -f "$wall" ]; then
	echo "OK      $wall"
	# WALLPAPER= in local.conf seeds the wallpaper on a machine that has none yet.
	[ -f "${DOTS}/hypr/wallpaper.conf" ] ||
		"${DOTS}/hypr/scripts/set-wallpaper.sh" "$wall" ||
		warn "set-wallpaper.sh failed; run it by hand after login (SUPER+T, w)"
elif [ -d "${HOME}/Pictures/Wallpapers" ] &&
	found=$(find "${HOME}/Pictures/Wallpapers" -type f \
		\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) | sort | head -1) &&
	[ -n "$found" ]; then
	echo "PICK    $found"
	"${DOTS}/hypr/scripts/set-wallpaper.sh" "$found" ||
		warn "set-wallpaper.sh failed; run it by hand after login (SUPER+T, w)"
else
	warn "no wallpaper found. Put an image in ~/Pictures/Wallpapers and"
	warn "run: ~/dotfiles/hypr/scripts/set-wallpaper.sh <file>   (or SUPER+T, w)"
	warn "The committed colors.* files are used until then."
fi

# starship.toml is built, not imported -- rebuild in case only the base changed.
"${DOTS}/starship/build.sh" || warn "starship build failed"

# --------------------------------------------------------------- sddm ----
if [ "$WITH_SDDM" -eq 1 ]; then
	say "installing the SDDM astronaut theme (needs root)"
	sudo "${DOTS}/sddm/install.sh"
	sudo systemctl enable sddm.service || warn "could not enable sddm.service"
fi

# --------------------------------------------------------------- done ----
say "done"
cat <<EOF
Next:
  * log out and pick "Hyprland (uwsm-managed)" in the display manager
  * SUPER+T menu (d search, w wallpaper+accent, p power), SUPER+V clipboard
  * SDDM theme (optional):  ./install.sh --sddm
  * after a git pull:       ./install.sh   (idempotent)
EOF
