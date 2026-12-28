# Dotfiles

## Installation

Arch or Manjaro, with a Wayland-capable GPU. One command does everything:

```sh
git clone https://github.com/ilsenatorov/newdotfiles ~/dotfiles
cd ~/dotfiles
./install.sh          # add --sddm to also theme the login screen
```

The repo **must** live at `~/dotfiles` -- link.sh, the scripts and the configs
themselves (`ranger -r`, matugen output paths) all hardcode
it, and the installer refuses to run from anywhere else.

`install.sh` is idempotent; re-run it after every `git pull`. It:

1. installs the repo packages (see below) and, through whichever AUR helper is
   present (`yay`/`paru`/`trizen`/`pacaur`), the optional `adw-gtk3`;
1. runs `link.sh`, which symlinks every top-level directory into `~/.config`;
   anything real in the way is moved to `<name>.bak-<timestamp>`, never deleted;
1. symlinks `~/.zshrc` (link.sh only walks directories, so it skips this one);
1. installs oh-my-zsh and clones `zsh-autosuggestions` / `zsh-syntax-highlighting`
   into `$ZSH_CUSTOM/plugins` -- `.zshrc` loads them as oh-my-zsh plugins, so the
   packaged `/usr/share` copies are not on the right path;
1. writes `~/.config/environment.d/10-locale.conf` (under UWSM only what the
   systemd user manager exports reaches apps started as scopes);
1. detects the GPU via `lspci` and writes `~/.config/environment.d/20-va.conf`
   (`LIBVA_DRIVER_NAME`) -- skipped if that file already exists, so a hand edit sticks;
1. writes `~/.config/dotfiles/{local.conf,local.lua}` and `~/.zshrc.local`
   from hardware probes, and seeds the generated `colors.*` theme files from
   `matugen/defaults/` -- see **Per-machine config** below. Also skipped if
   already present, unless `--reconfigure` is passed. On a first install (or
   `--reconfigure`) it then runs `./configure.sh`'s pickers;
1. symlinks the pi agent's shared config into `~/.pi/agent` (`pi/` in this
   repo) and `pi install`s every package listed in `pi/settings.json` -- see
   **The pi coding agent** below;
1. does the same for Claude Code: symlinks `claude/` into `~/.claude` and
   installs the plugins `claude/settings.json` enables -- see **Claude Code** below;
1. enables `hyprpolkitagent.service` as a user unit;
1. sets the wallpaper and derives the accent with matugen, if one is found.

Flags: `--no-packages` (links and theme only), `--no-aur`, `--minimal` (skips
ranger's preview tools), `--server` (no desktop, see **Headless server** below),
`--sddm` (installs the greeter theme, needs sudo),
`--reconfigure` (redo hardware detection: backs up and rewrites `local.conf`,
`local.lua` and `~/.zshrc.local`, then runs `./configure.sh`).

### Headless server

```sh
./install.sh --server
```

installs only the terminal setup: zsh with oh-my-zsh and starship, the CLI tools,
and the `git`, `nvim`, `ranger` and `starship` configs, plus the Claude Code
config (`~/.claude` links and plugins). It skips the desktop packages and links,
`local.conf`/`local.lua`, `environment.d`, the wallpaper and the pi config. It
can't be combined with `--sddm`.

Pass `--server` on every re-run: plain `./install.sh` installs the whole desktop.
`make doctor` checks the desktop package list, so on a server it reports those
packages and files as missing.

SSH logins print a status board (`motd.sh`, or run `motd` any time): uptime, load,
memory, disks, enabled services, containers, tailnet peers, pending updates and
recent logins, with anything wrong listed at the top. Services are discovered
from what's `systemctl enable`d, system units and user units under
`default.target`, so there's nothing to configure.

`./motd-alert.sh --setup` makes those same checks push to your phone through
[ntfy](https://ntfy.sh), every 5 minutes, including while nobody is logged in. It
is opt-in per machine, and creates a random topic in `~/.config/dotfiles/ntfy-url`
(outside the repo: the topic name is the only thing protecting it). Subscribe to
that topic in the ntfy app, then check it with `./motd-alert.sh --test`. A problem
has to show up on two checks in a row before it alerts, and you get one message
when it starts and one when it clears. Turn it off with
`systemctl --user disable --now motd-alert.timer`.

`./taildrop-setup.sh` makes files sent with Taildrop land in `~/Downloads` on their
own, renaming any that clash with an existing file. It is opt-in per machine, works
on the desktop too, and makes you the tailscale operator so the user service can
read the inbox. Turn it off with
`systemctl --user disable --now taildrop-receive.service`.

`./sync-setup.sh <peer-name> <peer-id> <peer-ip>` keeps `~/Projects`, `~/Documents`,
`~/Pictures`, `~/Videos` and `~/.claude/projects` matched between machines with
Syncthing over Tailscale, with the homeserver as the hub. Run it on both sides;
`syncthing device-id` prints a machine's id. Environments, build output, model files
(`*.pt`, `*.pth`, `*.ckpt`, `*.safetensors`), anything in a folder named `nosync` and any
file over 100 MB that git doesn't track stay on the machine that made them, so those
files are not copied anywhere. The size rule runs every 15 minutes, so a new big file of
another type can sync first: put it in `nosync`. Add your own patterns to
`<folder>/.stignore-shared`, which syncs to every machine, or `<folder>/.stignore-local`
for this machine only. After a `git pull`, new rules apply within 15 minutes.

`.git` syncs too, so use one machine at a time. Changes reach the homeserver seconds
after you save. The bar's house icon is dim when everything is copied, yellow while
anything is still to copy, with the size left to download (`↓ 1.2 GB`), red
`sync offline` when the homeserver can't be reached, and red `unsent N` when a receive-only folder holds changes it will never send.
Sleep, restart and shutdown in the power menu wait for it (up to 2 minutes), then ask
before going ahead anyway. Closing the lid skips that wait, so check the bar first.
On the next machine, `./sync-setup.sh --wait` returns once it has caught up.
If two machines commit while apart, nothing is lost: the losing commit shows up as a
`main.sync-conflict-*` branch to merge, `motd.sh` reports the conflict files, and you
delete them once merged. If `git status` shows a change you didn't make right after
switching machines, `git reset` refreshes the index. `GIT_OPTIONAL_LOCKS=0` (in `.zshrc`, and in
`~/.config/environment.d/30-git-sync.conf` for apps) stops a background `git status` from
rewriting a synced index. Apps see it after the next login.
Turn it off with `systemctl --user disable --now syncthing sync-check.timer`.

`./backup.sh --setup <repo> [hourly|daily]` installs encrypted restic backups to the USB
drive on the homeserver: `/mnt/backup/restic` on the server, and
`sftp:<user>@<server>:/mnt/backup/restic` everywhere else. Each machine needs
`~/.config/dotfiles/restic-pass` and `backup-paths` first, and all of them must use the same
password. Without it the backup can't be read, so keep a copy on paper. `motd.sh` reports
a backup over 26 hours old, which is also how you'd hear about a missing drive. Synced
folders are backed up hourly by the server, so the other machines only need their
unsynced paths (`~/.ssh`, `~/.gnupg`, `~/.password-store`) in `backup-paths`, daily; a
run skips itself when the server is unreachable. `./backup.sh --browse` mounts every
snapshot at `~/Backups` like Time Machine (`hosts/homeserver/latest/home/ilya/...`), and
Ctrl-C unmounts it. Or restore with `restic -r <repo> restore <id> --target <dir>`.
The drive is in the same building as the server, so a fire or theft takes both.

### After it finishes

* **Wallpaper**: not in git (too large). Drop an image into
  `~/Pictures/Wallpapers` and press `SUPER+T` then `w`, or run
  `hypr/scripts/set-wallpaper.sh <file>`. Until then the theme files seeded
  from `matugen/defaults/` keep the desktop themed.
* Log out and pick **"Hyprland (uwsm-managed)"** in the greeter. Every autostart
  in `hypr/hyprland.lua` goes through `uwsm app --`, so the session wants UWSM.
* Hardware video decode is auto-detected into `~/.config/environment.d/20-va.conf`
  (`LIBVA_DRIVER_NAME`); it is per-machine and
  not in git, so edit that file directly if the detection guesses wrong (e.g. an
  NVIDIA box with `nvidia-vaapi-driver` installed can set
  `LIBVA_DRIVER_NAME=nvidia`).
* Run `./configure.sh` (or `make configure`) any time to change this machine's
  settings with pickers: UI scale and per-monitor scale, keyboard layouts, bar
  modules, services and autostarts. It rewrites only the keys you change in
  `local.conf`, after backing it up; monitor scale is applied live.

### The pi coding agent

`~/.pi/agent` mixes two kinds of state. The three files worth sharing live in
this repo under `pi/` and are **symlinked** there by `install.sh` -- pi reads
`AGENTS.md` and rewrites `settings.json`/`models.json` in place (package
installs, `/settings`, Ctrl+S in `/model`), so the home-directory copy is only
a pointer into the repo:

| `~/.pi/agent/...` | Source / contents |
|---|---|
| `AGENTS.md` | `pi/AGENTS.md` -- global instructions for every session |
| `settings.json` | `pi/settings.json` -- theme, default provider/model, package list |
| `models.json` | `pi/models.json` -- custom providers / model overrides |
| `auth.json` | machine-local -- API keys, never in git |
| `models-store.json` | machine-local -- model registry cache |
| `npm/`, `sessions/` | machine-local -- installed extensions, session history |

The machine-local rows are left alone, same contract as `local.conf`. And
because the symlinks point back into the repo, anything pi saves (a model
override, a new package) shows up as a dirty `pi/*` file in `git status` --
commit it to push that change to every machine.

`install.sh` runs `pi install` for every package in `pi/settings.json`, so a
fresh box gets the same extensions -- but it does not install pi itself. If
`pi` isn't in PATH the installer just warns: grab the binary with the official
installer and re-run.

### Claude Code

Same contract as pi. `install.sh` symlinks these into `~/.claude`; everything
else there (credentials, sessions, `projects/` memory, plugin caches) is
machine-local and left alone:

| `~/.claude/...` | Source / contents |
|---|---|
| `CLAUDE.md` | `claude/CLAUDE.md` -- global instructions |
| `settings.json` | `claude/settings.json` -- model, theme, enabled plugins, marketplaces |
| `skills/<name>` | `claude/skills/<name>` -- linked one by one, including the 3D printing set (`cad-render`, `slicer-estimate`) |

Plugins in `enabledPlugins` are `claude plugin install`ed (marketplaces from
`extraKnownMarketplaces` first). The `kitty-images` mod (draws images Claude
reads inline in kitty) lives in `claude/plugins/` and loads straight from the
repo through `CLAUDE_CODE_PLUGIN_DIRS` in the settings' `env` block -- edit it
in place and a running session hot-reloads it. Changes made with `/config`
land in the repo file; commit them to share.

## Per-machine config

This repo is symlinked wholesale into `~/.config` (`link.sh`), so anything
written there syncs to every machine that clones it. Git holds **how the
system is supposed to work**; a handful of files outside the repo hold **what
this particular box is**:

| File | Read by | Holds |
|---|---|---|
| `~/.config/dotfiles/local.conf` | shell scripts, `quickshell/Local.qml`, `hypr/hyprland.lua` | UI scale, keyboard layout, which bar modules and services run, autostarts, poll intervals, wallpaper |
| `~/.config/dotfiles/local.lua` | `hypr/hyprland.lua` | monitor rules, workspace pinning |
| `~/.zshrc.local` | `.zshrc` (sourced at the end) | `$CLAUDE_OBSIDIAN_VAULT`, the NVIDIA VS Code workaround, anything else true only on this box |
| `~/.config/git/config.local` | `git/config` (included at the end) | `[user] name`/`email`, anything else true only on this box |

All four are **generated once by `install.sh` from hardware probes and never
overwritten after that** -- the same contract `20-va.conf` already used for
GPU video decode. Edit them freely; re-run with `--reconfigure` to redo
detection (the old files are backed up, never discarded), or run
`./configure.sh` to change `local.conf` with pickers. A missing file or key
means the default below. `install.sh` writes only the keys its probes change
and leaves the rest as comments, so a default changed in the repo still
reaches every machine.

Per-monitor scale is not a file key: `./configure.sh` (or `hyprctl`) applies it
live, and `hypr/scripts/monitor-layout.py` remembers it with the rest of the
display layout for that set of connected displays.

**Rule of thumb: if a value would be wrong copied onto another PC, it belongs
in `local.conf` or `local.lua`, not in a tracked config.**

### `local.conf` keys

```sh
# UI scale -- multiplies every size in the shell (Theme.qml and the panels).
# Per-monitor pixel density is Hyprland's monitor scale, not this.
UI_SCALE=1.0
FONT=             # blank = MesloLGS NF

# Bar modules, comma-separated per section. A name left out is dropped
# entirely; an empty value hides that pill. Bar.qml's registry has the full
# list: workspaces, clock, battery, media, network, bluetooth, audio,
# notifications, status, language.
BAR_LEFT=workspaces,clock,battery
BAR_CENTER=media
BAR_RIGHT=network,bluetooth,audio,notifications,status,language

# Expensive pollers. 0 disables the poller outright, not just the widget.
SVC_WEATHER=1
WEATHER_LAT=52.52          # weather is off until both are set
WEATHER_LON=13.41
HOMESERVER=user@host       # ssh login; blank hides the homeserver from bar and dashboard
SVC_CLAUDE_USAGE=1
SVC_GPU=1
SYSMON_INTERVAL_FAST=2000
SYSMON_INTERVAL_SLOW=10000

# Read by hypr/hyprland.lua.
KB_LAYOUT=us,ru            # graphite is applied to the TOTEM and ErgoDox only (hypr/hyprland.lua)
AUTOSTART_HYPRIDLE=0       # takes effect at the next login
AUTOSTART_WALLPAPER=1      # 0 on a machine without hyprpaper

# Seeds hypr/wallpaper.conf on first run.
WALLPAPER=
```

### `local.lua` shape

```lua
return {
    monitors = {
        { output = "DP-1", mode = "preferred", position = "auto", scale = 1 },
        { output = "",     mode = "preferred", position = "auto", scale = 1 }, -- catch-all
    },
    -- { first_workspace, last_workspace, monitor }
    workspaces = {
        { 1, 5,  "eDP-1" },
        { 6, 10, "desc:Dell Inc. DELL P2422H F4JL9D3" },
    },
    gaps_out = 8,   -- keep matching Theme.barMarginSide if UI_SCALE changes it
}
```

Any key (or the whole file) can be omitted; `hypr/hyprland.lua` falls back to
its generic defaults (`eDP-1` + catch-all monitor; workspaces 1-10 split across
the connected screens in reading order, re-split on every hotplug). Without
`workspaces` here, the displays panel (SUPER+T, m, then w) can reassign them
by key or by dragging their letters, remembered per set of connected displays;
r there goes back to the default split.

Requires **Hyprland 0.56+** -- the config is `hypr/hyprland.lua`, not
`hyprland.conf`, and Lua configs are a recent feature. Tested on 0.56.2.

## Used packages

The authoritative list is the `PKGS_*` / `AUR_*` arrays in `install.sh`; this is
the why behind them.

* __hyprland__ as the compositor/WM, with __hyprpaper__ for the wallpaper (stills only)
* __kitty__ as the terminal emulator -- its native graphics protocol lets
  __ranger__ preview images inline with no overlay process
* __ranger__ as the file manager in terminal
* __quickshell__ for the bar, notifications, the network/bluetooth/audio/
  calendar panels (`quickshell/`; bar clicks or SUPER+T), the SUPER+G
  dashboard, and every menu -- the clipboard picker (SUPER+V), plus
  the SUPER+T menu: one card that opens network, bluetooth, audio, media,
  notifications, quick settings, displays, wallpaper, ask, resize, reload and
  power by letter, launches your most-used apps with 1-9 and 0, and searches apps,
  settings and actions with `d` (workspaces live on SUPER+B..J, so those keys
  went there). Replaces waybar, mako,
  networkmanager_dmenu, rofi-bluetooth, pavucontrol and rofi
* __matugen__ for wallpaper-derived accent colours
* __sddm__ as the display manager, with the pixel_sakura astronaut theme (see `sddm/`)
* __zsh__ with __oh-my-zsh__, __zoxide__ (replaces the `z` plugin), and
  __fzf__ (`Ctrl-R`/`Ctrl-T`/`Alt-C`, themed to the desktop palette)
* __starship__ as the zsh prompt (`starship/`), gruvbox-rainbow preset on a
  matugen palette -- replaces powerlevel10k
* __neovim__ (`nvim/`), a compact lazy.nvim setup (treesitter, LSP via mason,
  cmp, telescope, gitsigns) with its own accent from matugen, same as every
  other app
* __eza__/__bat__/__fd__/__ripgrep__ -- `.zshrc` aliases `ls`/`cat` to
  eza/bat (each guarded so a machine missing one still works); fd and rg
  back fzf, telescope and the shell, but `grep` stays grep
* __git-delta__ + __lazygit__ (`git/config`) -- delta as the diff pager,
  lazygit for the TUI
* __shellcheck__/__shfmt__/__luacheck__/__gitleaks__ to run `check.sh` (dropped by `--minimal`)

## Theming

The wallpaper is machine state, not configuration: `hypr/wallpaper.conf` holds
the current path and is **not tracked in git** (see `.gitignore`), same as
every generated `colors.*` file below -- a wallpaper picked on one PC no
longer produces a diff, let alone a merge conflict, on another.
`hypr/scripts/wallpaper-daemon.sh` (hyprpaper; video wallpapers were dropped,
they made the desktop sluggish with an external monitor) starts the daemon at
session login and after every change.

One accent colour is derived from the wallpaper by **matugen** and pushed into
quickshell, hyprland, hyprlock, kitty, starship, GTK and neovim. Change
wallpaper and
accent together with `SUPER+T` then `w` (or `hypr/scripts/set-wallpaper.sh`), which takes
JPEG/PNG/WebP. `SUPER+T` then `w` is a carousel: arrow keys step through the wallpapers and
each one is shown with the palette it would generate, asked of matugen itself
(`set-wallpaper.sh --palette`, cached under `~/.cache/wallpaper-palettes`), so
the swatches are the real scheme rather than a guess at it. Never edit the generated `colors.*` files, edit `matugen/templates/`
instead. Each config imports its generated file first and may override anything
below the import -- except starship, which is built rather than imported (see
below). A committed snapshot in `matugen/defaults/` seeds all of them on a
fresh clone, before `set-wallpaper.sh` ever runs, so the desktop always comes
up themed.

Backgrounds, foregrounds and the fixed ANSI/semantic colours are written down
exactly once, in `matugen/base.json`, and never move with the wallpaper -- only
the accent does. matugen imports that file (`import_json_files`), so every
template emits `{{base.<name>}}` next to the accent and no config carries a
literal hex of its own. The two consumers outside matugen read it directly:
`.zshrc` (fzf colours, parsed with zsh builtins) and `sddm/sync-wallpaper.sh`
(via `jq`). Change a base colour there, then re-run `set-wallpaper.sh`.

* The shell prompt is the one config that is **built** rather than imported,
  because starship's TOML has no include directive.
  `starship/starship.base.toml` is the hand-written prompt,
  `starship/colors.toml` is the matugen-generated `[palettes.dots]` table, and
  `starship/build.sh` concatenates the two into `starship/starship.toml` --
  which `.zshrc` points `STARSHIP_CONFIG` at, since it is not starship's
  default path. `set-wallpaper.sh` runs the build for you; run it by hand after
  editing the base. starship re-reads its config every prompt, so open shells
  recolour themselves. The layout is starship's gruvbox-rainbow preset with its
  gruvbox_dark palette replaced by matugen. That preset needs six visibly
  different segments, which a Material scheme cannot give: every role derives
  from one source hue, so primary/secondary/tertiary land within a few degrees
  of each other and the chain collapses into a flat band. The four coloured
  slots therefore come from `[config.custom_colors]` in `matugen/config.toml`
  with `blend = true` -- fixed seed hues harmonized toward the wallpaper, so the
  chain stays a real rainbow while still belonging to the palette. It replaces
  powerlevel10k; the instant prompt and the git segment's clean/dirty background
  swap have no starship equivalent.
* GTK3/GTK4 are configured in `gtk-3.0/` and `gtk-4.0/`; libadwaita and the GTK
  portal only read gsettings, which `hypr/scripts/gsettings-theme.sh` sets at
  session start.
* The SDDM greeter follows the desktop wallpaper via `sudo sddm/sync-wallpaper.sh`
  (called automatically from `set-wallpaper.sh` when passwordless sudo is
  available, and from `sddm/install.sh`).
* `nvim/colors.lua` is matugen-generated, imported by `nvim/init.lua`; unlike
  kitty and quickshell it does not hot-reload, so a window opened before
  `SUPER+T` then `w` keeps its old accent until reopened.

Optional packages that the configs pick up automatically if installed:
`adw-gtk3` (better GTK3 match for modern apps), `bibata-cursor-theme` (falls
back to Adwaita). `papirus-icon-theme` and `ttf-meslo-nerd` are required.

## Development

```sh
make configure # ./configure.sh -- per-machine settings pickers
make check     # shellcheck, shfmt, luac, luacheck, qmllint, gitleaks, private addresses (see check.sh)
make doctor    # missing packages, dangling ~/.config links, per-machine files
make link      # ./link.sh
make unlink    # ./link.sh --unlink -- back out, restoring any .bak-* found
```

`check.sh` skips (rather than fails) any tool that isn't installed, so it
still runs after `--minimal`. `.github/workflows/ci.yml` runs the same
`check.sh`, plus a smoke test that installs into a scratch `$HOME` in an
Arch container and asserts the links, per-machine files and matugen defaults
all land correctly -- including that a second run is a true no-op.
