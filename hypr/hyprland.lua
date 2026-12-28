local function cursor_theme()
    for _, name in ipairs({ "Bibata-Modern-Ice", "Bibata-Modern-Classic" }) do
        for _, dir in ipairs({ "/usr/share/icons/", os.getenv("HOME") .. "/.local/share/icons/",
                               os.getenv("HOME") .. "/.icons/" }) do
            local f = io.open(dir .. name .. "/index.theme", "r")
            if f then f:close(); return name end
        end
    end
    return "Adwaita"
end

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XCURSOR_THEME", cursor_theme())


local ok, local_cfg = pcall(dofile, os.getenv("HOME") .. "/.config/dotfiles/local.lua")
local M = (ok and type(local_cfg) == "table") and local_cfg or {}

-- The flat KEY=value sibling (configure.sh): keyboard layout and autostarts.
local C = {}
do
    local f = io.open(os.getenv("HOME") .. "/.config/dotfiles/local.conf", "r")
    if f then
        for line in f:lines() do
            local k, v = line:match("^%s*([%w_]+)%s*=(.*)$")
            -- "KEY=val   # note": the template's own lines carry trailing comments.
            if k then C[k] = v:gsub("%s+#.*$", ""):match("^%s*(.-)%s*$") end
        end
        f:close()
    end
end
local function conf_bool(key, default)
    local v = C[key]
    if v == nil or v == "" then return default end
    return v ~= "0" and v:lower() ~= "false"
end

local monitors = M.monitors and #M.monitors > 0 and M.monitors or {
    { output = "eDP-1", mode = "preferred", position = "auto", scale = 1 },
    -- Fallback for any other output (desktops, or external monitors on a laptop).
    { output = "",      mode = "preferred", position = "auto", scale = 1 },
}
for _, m in ipairs(monitors) do
    hl.monitor(m)
end
-- On reload keep live screens in place until --restore runs; `auto` would move them. Mirrors still jump.
if monitors ~= M.monitors then
    for _, m in ipairs(hl.get_monitors({ all = true })) do
        if not m.enabled then
            hl.monitor({ output = m.name, disabled = true })
        elseif not m.is_mirror and m.width > 0 then
            hl.monitor({ output = m.name, position = m.x .. "x" .. m.y, scale = m.scale, transform = m.transform,
                         mode = string.format("%dx%d@%.5f", m.width, m.height, m.refresh_rate) })
        end
    end
end

local function restore_monitor_layout()
    hl.exec_cmd("python3 " .. os.getenv("HOME") .. "/dotfiles/hypr/scripts/monitor-layout.py --restore")
end
for _, event in ipairs({ "hyprland.start", "config.reloaded", "monitor.added", "monitor.removed" }) do
    hl.on(event, restore_monitor_layout)
end

-- Over the committed defaults, so an older generated file still yields every key.
local colors = dofile(os.getenv("HOME") .. "/dotfiles/matugen/defaults/hypr/colors.lua")
local gen_ok, generated = pcall(dofile, os.getenv("HOME") .. "/dotfiles/hypr/colors.lua")
if gen_ok and type(generated) == "table" then
    for k, v in pairs(generated) do colors[k] = v end
end

local terminal    = "kitty"
local dotfiles    = os.getenv("HOME") .. "/dotfiles"


local kb_layout = (C.KB_LAYOUT ~= "" and C.KB_LAYOUT) or "us,ru"

-- Physical keys (as xkb keycodes), so binds work the same on every layout.
local GRAPHITE = {
    B = 24, L = 25, D = 26, W = 27, Z = 28, semicolon = 29, F = 30, O = 31, U = 32, J = 33,
    N = 38, R = 39, T = 40, S = 41, G = 42, Y = 43, H = 44, A = 45, E = 46, I = 47,
    X = 52, M = 53, C = 54, V = 55, Q = 56,
}
local function pos(k) return "code:" .. GRAPHITE[k] end

local function app(cmd)
    hl.exec_cmd("uwsm app -- " .. cmd)
end

hl.on("hyprland.start", function()
    -- GTK4 and the portal read gsettings, not gtk-4.0/settings.ini.
    hl.exec_cmd(dotfiles .. "/hypr/scripts/gsettings-theme.sh")

    app("qs -d -n")
    if conf_bool("AUTOSTART_WALLPAPER", true) then
        hl.exec_cmd(dotfiles .. "/hypr/scripts/wallpaper-daemon.sh")
    end
    if conf_bool("AUTOSTART_HYPRIDLE", false) then
        app("hypridle")
    end
    hl.exec_cmd("sh -c 'command -v hyprsunset >/dev/null "
        .. "&& exec uwsm app -- hyprsunset -t 3000 "
        .. "|| exec uwsm app -- wlsunset -T 3001 -t 3000'")

    hl.exec_cmd("sh -c 'command -v cliphist >/dev/null && { "
        .. "uwsm app -- wl-paste --type text --watch cliphist store & "
        .. "uwsm app -- wl-paste --type image --watch cliphist store & }'")
    hl.exec_cmd("sh -c 'command -v wl-clip-persist >/dev/null "
        .. "&& exec uwsm app -- wl-clip-persist --clipboard regular'")
end)



for _, ns in ipairs({ "bar", "notifications", "dashboard", "ask", "menu", "panel", "osd", "keymap" }) do
    hl.layer_rule({
        match        = { namespace = "quickshell-" .. ns },
        -- keymap stays unblurred so what you type underneath stays readable.
        blur         = ns ~= "keymap",
        ignore_alpha = 0.2,
        -- quickshell/ui/Reveal.qml animates these surfaces itself.
        no_anim      = ns ~= "bar" and ns ~= "notifications" or nil,
    })
end

hl.config({
    general = {
        gaps_in  = 5,
        gaps_out = M.gaps_out or 8,
        border_size = 2,
        col = {
            active_border   = {
                colors = { "rgba(" .. colors.accent .. "ff)",
                           "rgba(" .. colors.accent_dim .. "ff)" },
                angle  = 45,
            },
            inactive_border = "rgba(" .. colors.border .. "ff)",
        },

        resize_on_border = false,
        allow_tearing    = false,

        layout = "dwindle",
    },

    decoration = {
        rounding = 12,
        active_opacity   = 1.0,
        inactive_opacity = 0.8,
        shadow = {
            enabled       = true,
            range         = 20,
            render_power  = 3,
            offset        = "0 4",
            color         = "rgba(" .. colors.shadow .. "AA)",
            color_inactive = "rgba(" .. colors.shadow .. "66)",
        },

        blur = {
            enabled = true,
        },
    },

    animations = {
        enabled = true,
    },

    group = {
        col = {
            border_active   = "rgba(" .. colors.accent .. "ff)",
            border_inactive = "rgba(" .. colors.border .. "ff)",
        },
        groupbar = {
            font_family = "MesloLGS NF",
            font_size   = 11,
            height           = 20,
            indicator_height = 3,
            rounding         = 12,
            gradient_rounding = 12,
            gaps_in          = 2,
            gaps_out         = 2,
            text_color       = "rgba(" .. colors.fg .. "ff)",
            col = {
                active   = "rgba(" .. colors.accent .. "ff)",
                inactive = "rgba(" .. colors.bg .. "ff)",
            },
        },
    },

    dwindle = {
        preserve_split = true,
    },

    render = {
        -- Auto HDR re-modesets the Acer on every fullscreen enter and exit, blanking it.
        cm_auto_hdr = 0,
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        disable_splash_rendering = true,
    },
})

-- Default curves and animations
hl.curve("easeOutQuint",   { type = "bezier", points = { {0.23, 1},    {0.32, 1}    } })
hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1}    } })
hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}       } })
hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1}    } })
hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}     } })
hl.curve("easy",           { type = "spring", mass = 1, stiffness = 238.1191, dampening = 24.21279333 })

hl.animation({ leaf = "global",     enabled = true, speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",     enabled = true, speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",    enabled = true, speed = 4.79, spring = "easy" })
hl.animation({ leaf = "windowsIn",  enabled = true, speed = 4.1,  spring = "easy",         style = "popin 87%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.49, bezier = "linear",       style = "popin 87%" })
hl.animation({ leaf = "fade",       enabled = true, speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",     enabled = true, speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })


hl.config({
    input = {
        kb_layout  = kb_layout,
        kb_options = "grp:shifts_toggle",

        follow_mouse = 1,
        sensitivity  = 0,

        touchpad = {
            natural_scroll = false,
        },
    },
})

-- graphite (xkb/symbols/graphite) only on the TOTEM and the ErgoDox EZ, when connected.
for _, name in ipairs({
    "totem", "totem-keyboard",
    "zsa-technology-labs-ergodox-ez", "zsa-technology-labs-ergodox-ez-keyboard",
}) do
    hl.device({
        name       = name,
        kb_layout  = "graphite,us,ru",
        kb_options = "grp:shifts_toggle",
    })
end

-- Trackball. sensitivity: -1.0 (slowest) .. 1.0 (fastest).
hl.device({
    name        = "full-speed-mouse-full-speed-mouse",
    sensitivity = -0.5,
})

hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})


local mainMod = "SUPER"

---- Launchers and terminal -------------------------------------------------
hl.bind(mainMod .. " + Return",  hl.dsp.exec_cmd(terminal),   { description = "Terminal" })
hl.bind(mainMod .. " + End",     hl.dsp.exec_cmd(terminal),   { description = "Terminal" })
hl.bind(mainMod .. " + " .. pos("M"), hl.dsp.window.close(),     { description = "Close window" })

hl.bind(mainMod .. " + " .. pos("T"), hl.dsp.exec_cmd("qs ipc call menu toggle hub"), {
	description = "Menu (d search apps, 1-9/0 recent, letters open pages)",
})
hl.bind(mainMod .. " + SHIFT + " .. pos("R"), hl.dsp.exec_cmd("qs ipc call menu toggle power"), {
	description = "Power menu",
})
hl.bind(mainMod .. " + " .. pos("G"), hl.dsp.exec_cmd("qs ipc call dashboard toggle"), {
	description = "Toggle system info overlay",
})
hl.bind(mainMod .. " + " .. pos("A"), hl.dsp.exec_cmd("qs ipc call keymap toggle"), {
	description = "Toggle keyboard layout cheat sheet",
})
hl.bind(mainMod .. " + SHIFT + " .. pos("A"), hl.dsp.exec_cmd("qs ipc call keymap shape"), {
	description = "Cheat sheet: switch between normal and TOTEM shape",
})
-- Also on the SUPER+T hub (c); the Lua API has no reload dispatcher.
hl.bind(mainMod .. " + " .. pos("C"), hl.dsp.exec_cmd("hyprctl reload"), {
	description = "Reload Hyprland config",
})

---- Focus and movement -----------------------------------------------------
for _, dir in ipairs({ "left", "down", "up", "right" }) do
    hl.bind(mainMod .. " + " .. dir, hl.dsp.focus({ direction = dir }), { description = "Focus " .. dir })
    hl.bind(mainMod .. " + SHIFT + " .. dir, hl.dsp.window.move({ direction = dir }),
        { description = "Move window " .. dir })
end

---- Layout -----------------------------------------------------------------
hl.bind(mainMod .. " + " .. pos("S"), hl.dsp.window.fullscreen(),                { description = "Fullscreen" })
hl.bind(mainMod .. " + " .. pos("H"), hl.dsp.layout("togglesplit"), { description = "Toggle split direction" })
hl.bind(mainMod .. " + " .. pos("N"), hl.dsp.group.prev(), { description = "Previous in group" })
hl.bind(mainMod .. " + " .. pos("R"), hl.dsp.group.toggle(), { description = "Toggle group" })
local function merge_into(dir)
	return function()
		local a = hl.get_active_window()
		if not a or a.floating then return end

		-- Walk to the neighbour, note it, come straight back.
		hl.dispatch(hl.dsp.focus({ direction = dir }))
		local b = hl.get_active_window()
		hl.dispatch(hl.dsp.focus({ window = a }))

		-- Bounced off the edge of the layout: nothing in that direction.
		if not b or b.address == a.address then return end
		if b.floating then return end
		-- movefocus crosses monitors, but a group can't span two.
		if tostring(b.monitor) ~= tostring(a.monitor) then return end
		-- Focus moved within our own group (binds:movefocus_cycles_groupfirst).
		if a.group and b.group and tostring(a.group) == tostring(b.group) then return end

		-- togglegroup acts on the focused window, so hand the neighbour focus for that one call.
		if not b.group then
			hl.dispatch(hl.dsp.focus({ window = b }))
			hl.dispatch(hl.dsp.group.toggle())
			b = hl.get_active_window()
			hl.dispatch(hl.dsp.focus({ window = a }))
			if not (b and b.group) then return end
		end

		-- group:add doesn't move a window out of its old group.
		if a.group then
			hl.dispatch(hl.dsp.window.move({ out_of_group = true }))
			a = hl.get_active_window()
			if not a then return end
		end

		b.group:add(a)
		hl.dispatch(hl.dsp.focus({ window = a }))
	end
end

for _, dir in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(mainMod .. " + CTRL + " .. dir, merge_into(dir),
        { description = "Merge window into group (" .. dir .. ")" })
end
hl.bind(mainMod .. " + SHIFT + " .. pos("N"),    hl.dsp.window.move({ out_of_group = true }), {
	description = "Move out of group",
})

---- Workspaces -------------------------------------------------------------
-- Keep in sync with wsKeys in quickshell/Theme.qml.
local wsKeys = { "B", "L", "D", "W", "Z", "semicolon", "F", "O", "U", "J" }
for i, key in ipairs(wsKeys) do
    local ws = i
    hl.bind(mainMod .. " + " .. pos(key),            hl.dsp.focus({ workspace = ws }),
        { description = "Workspace " .. ws })
    hl.bind(mainMod .. " + CTRL + " .. pos(key),     hl.dsp.window.move({ workspace = ws, silent = true }),
        { description = "Send window to workspace " .. ws .. " (stay)" })
    hl.bind(mainMod .. " + SHIFT + " .. pos(key),    hl.dsp.window.move({ workspace = ws }),
        { description = "Move window to workspace " .. ws })
end

hl.bind(mainMod .. " + " .. pos("Q"),         hl.dsp.focus({ workspace = "previous" }),
    { description = "Back and forth" })
hl.bind(mainMod .. " + SHIFT + " .. pos("Q"), hl.dsp.window.move({ workspace = "previous" }),
    { description = "Move window to previous workspace" })

hl.bind(mainMod .. " + Tab",         hl.dsp.focus({ workspace = "e+1" }), { description = "Next workspace" })
hl.bind(mainMod .. " + SHIFT + Tab", hl.dsp.focus({ workspace = "e-1" }), { description = "Previous workspace" })

hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), { description = "Next workspace" })
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }), { description = "Previous workspace" })

hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true, description = "Drag window" })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Resize window" })

---- Session ----------------------------------------------------------------
hl.bind("Escape", hl.dsp.exec_cmd("qs ipc call notifications dismiss"), {
    non_consuming = true,
    submap_universal = true,
    description = "Dismiss notifications",
})

---- Resize submap ----------------------------------------------------------
-- Entered from the SUPER+T menu (r).
hl.define_submap("resize", function()
    hl.bind("left",  hl.dsp.window.resize({ x = -10, y = 0, relative = true }),
        { repeating = true, description = "Narrower" })
    hl.bind("right", hl.dsp.window.resize({ x = 10, y = 0, relative = true }),
        { repeating = true, description = "Wider" })
    hl.bind("up",    hl.dsp.window.resize({ x = 0, y = -10, relative = true }),
        { repeating = true, description = "Shorter" })
    hl.bind("down",  hl.dsp.window.resize({ x = 0, y = 10, relative = true }),
        { repeating = true, description = "Taller" })

    hl.bind("Return", hl.dsp.submap("reset"), { description = "Leave resize mode" })
    hl.bind("Escape", hl.dsp.submap("reset"), { description = "Leave resize mode" })
end)

---- Media and hardware keys ------------------------------------------------
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("pactl set-sink-volume @DEFAULT_SINK@ +2%"),
	{ locked = true, repeating = true, description = "Volume up" })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("pactl set-sink-volume @DEFAULT_SINK@ -2%"),
	{ locked = true, repeating = true, description = "Volume down" })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("pactl set-sink-mute @DEFAULT_SINK@ toggle"),
	{ locked = true, description = "Mute" })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("pactl set-source-mute @DEFAULT_SOURCE@ toggle"),
	{ locked = true, description = "Mute microphone" })

hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true, description = "Play / pause" })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"),       { locked = true, description = "Next track" })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"),   { locked = true, description = "Previous track" })

-- Through quickshell: sysfs sends no event on a backlight change, so brightnessctl alone shows no OSD.
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("qs ipc call brightness up"),
	{ locked = true, repeating = true, description = "Brightness up" })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("qs ipc call brightness down"),
	{ locked = true, repeating = true, description = "Brightness down" })

hl.bind(mainMod .. " + " .. pos("V"), hl.dsp.exec_cmd("qs ipc call menu toggle clipboard"),
    { description = "Clipboard history" })

local shot = dotfiles .. "/hypr/scripts/screenshot.sh "
hl.bind("Print",                    hl.dsp.exec_cmd(shot .. "full"),   { description = "Screenshot: whole screen" })
hl.bind("SHIFT + Print",            hl.dsp.exec_cmd(shot .. "region"), { description = "Screenshot: region" })
hl.bind(mainMod .. " + Print",      hl.dsp.exec_cmd(shot .. "window"), { description = "Screenshot: pick a window" })
hl.bind("ALT + Print",              hl.dsp.exec_cmd(shot .. "active"), { description = "Screenshot: focused window" })
hl.bind("CTRL + Print",             hl.dsp.exec_cmd(shot .. "edit"), {
	description = "Screenshot: region -> annotate",
})
hl.bind(mainMod .. " + SHIFT + Print", hl.dsp.exec_cmd(shot .. "clip"), {
	description = "Screenshot: region -> clipboard only",
})
hl.bind(mainMod .. " + ALT + Print", hl.dsp.exec_cmd("qs ipc call recorder toggle region"), {
	description = "Record region (again to stop)",
})
hl.bind(mainMod .. " + ALT + SHIFT + Print", hl.dsp.exec_cmd("qs ipc call recorder toggle screen"), {
	description = "Record screen (again to stop)",
})


if M.workspaces and #M.workspaces > 0 then
    for _, w in ipairs(M.workspaces) do
        for i = w[1], w[2] do
            hl.workspace_rule({ workspace = tostring(i), monitor = w[3] })
        end
    end
    -- local.lua's pins win over the display panel's assignment.
    function set_workspace_pins() end
else
    -- 1-10 are split across the screens in reading order, extras to the earlier ones.
    local ws_rules, ws_pins = {}, {}
    local function distribute_workspaces()
        for _, rule in pairs(ws_rules) do rule:set_enabled(false) end

        local screens = {}
        for _, m in ipairs(hl.get_monitors()) do
            if not m.is_mirror then
                local s = (m.scale and m.scale > 0) and m.scale or 1
                screens[#screens + 1] = { name = m.name, x = m.x, y = m.y, b = m.y + m.height / s }
            end
        end
        if #screens == 0 then return end

        table.sort(screens, function(a, b) return a.y < b.y or (a.y == b.y and a.x < b.x) end)
        local rows = {}
        for _, s in ipairs(screens) do
            local row = rows[#rows]
            if row and s.y < row.b then row[#row + 1] = s
            else rows[#rows + 1] = { s, b = s.b } end
        end
        local order, is_up = {}, {}
        for _, row in ipairs(rows) do
            table.sort(row, function(a, b) return a.x < b.x end)
            for _, s in ipairs(row) do
                order[#order + 1] = s.name
                is_up[s.name] = true
            end
        end

        local n = #order
        local ws = 1
        for i, name in ipairs(order) do
            local count = 10 // n + (i <= 10 % n and 1 or 0)
            for _ = 1, count do
                local id = tostring(ws)
                local target = is_up[ws_pins[id]] and ws_pins[id] or name
                local key = id .. "@" .. target
                if ws_rules[key] then ws_rules[key]:set_enabled(true)
                else ws_rules[key] = hl.workspace_rule({ workspace = id, monitor = target }) end
                local existing = hl.get_workspace(id)
                if existing and existing.monitor and existing.monitor.name ~= target then
                    hl.dispatch(hl.dsp.workspace.move({ workspace = id, monitor = target }))
                end
                ws = ws + 1
            end
        end
    end
    -- Called by monitor-layout.py over `hyprctl eval`.
    function set_workspace_pins(pins)
        ws_pins = pins
        distribute_workspaces()
    end
    -- monitor-layout.py --restore handles start, reload and hotplug; doing it here too moved workspaces twice.
    hl.on("monitor.layout_changed", function()
        hl.timer(distribute_workspaces, { timeout = 500, type = "oneshot" })
    end)
end

hl.window_rule({
    name    = "kitty-opacity",
    match   = { class = "(?i)^kitty$" },
    opacity = "0.95 0.85",
})

hl.window_rule({
    name      = "no-shadow-when-tiled",
    match     = { float = false },
    no_shadow = true,
})

hl.window_rule({
    name     = "no-focus-popups",
    match    = { title = "(?i)pop-up" },
    no_focus = true,
})

hl.window_rule({
    name           = "suppress-maximize-events",
    match          = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

hl.window_rule({
    name  = "ripdrag-drag-pad",
    match = { class = "(?i)^it\\.catboy\\.ripdrag$" },
    float = true,
    pin   = true,
})
