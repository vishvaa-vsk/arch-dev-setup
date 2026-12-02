
-- Hyprland Lua Configuration
-- https://wiki.hypr.land/configuring/

-- Split configs are loaded via require() at the bottom.
-- DMS auto-generated files (colors, layout, input, windowrules) are also required there.


--------------------
---- MONITORS -----
--------------------

-- BenQ monitor (auto-detected by DMS outputs.conf equivalent)
-- hl.monitor({ output = "desc:BNQ BenQ GW2283 J5K00697019", mode = "1920x1080@60", position = "0x0", scale = 1, vrr = false })

-- Fallback: preferred mode on any output
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})


-------------------
---- AUTOSTART ----
-------------------

hl.on("hyprland.start", function()
    hl.exec_cmd("hyprlock")
    hl.exec_cmd("dbus-update-activation-environment --systemd --all")
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
    hl.exec_cmd("systemctl --user start hyprland-session.target")
end)


-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
    general = {
        gaps_in     = 5,
        gaps_out    = 5,
        border_size = 2,
        layout      = "dwindle",
    },

    decoration = {
        rounding       = 12,
        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        shadow = {
            enabled      = true,
            range        = 30,
            render_power = 4,
            offset       = "0 5",
            color        = "rgba(00000070)",
        },
    },

    animations = {
        enabled = true,
    },

    dwindle = {
        preserve_split = true,
    },

    master = {
        mfact = 0.5,
    },

    misc = {
        disable_hyprland_logo   = true,
        disable_splash_rendering = true,
    },

    render = {
        cm_enabled = false,
    },
})

-- Animations
hl.animation({ leaf = "windowsIn",  enabled = true, speed = 3, bezier = "default" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "default" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "default" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4, bezier = "default" })
hl.animation({ leaf = "fade",       enabled = true, speed = 3, bezier = "default" })
hl.animation({ leaf = "border",     enabled = true, speed = 3, bezier = "default" })


---------------
---- INPUT ----
---------------

hl.config({
    input = {
        kb_layout          = "us,in",
        kb_variant         = ",eng",
        numlock_by_default = true,
    },
})


--------------------
---- KEYBINDINGS ---
--------------------

local mainMod = "ALT"

-- === Application Launchers ===
hl.bind(mainMod .. " + Return",      hl.dsp.exec_cmd("ghostty"))
hl.bind(mainMod .. " + V",           hl.dsp.exec_cmd("dms ipc call clipboard toggle"))
hl.bind(mainMod .. " + M",           hl.dsp.exec_cmd("dms ipc call processlist focusOrToggle"))
hl.bind(mainMod .. " + comma",       hl.dsp.exec_cmd("dms ipc call settings focusOrToggle"))
hl.bind(mainMod .. " + N",           hl.dsp.exec_cmd("dms ipc call notifications toggle"))
hl.bind(mainMod .. " + SHIFT + N",   hl.dsp.exec_cmd("dms ipc call notepad toggle"))
hl.bind(mainMod .. " + Y",           hl.dsp.exec_cmd("dms ipc call dankdash wallpaper"))
hl.bind(mainMod .. " + TAB",         hl.dsp.exec_cmd("dms ipc call hypr toggleOverview"))
hl.bind(mainMod .. " + X",           hl.dsp.exec_cmd("dms ipc call powermenu toggle"))
hl.bind(mainMod .. " + Period",      hl.dsp.exec_cmd("hypremoji"))

-- Custom app launchers
hl.bind(mainMod .. " + B",           hl.dsp.exec_cmd("brave"))
hl.bind(mainMod .. " + C",           hl.dsp.exec_cmd("code"))
hl.bind(mainMod .. " + G",           hl.dsp.exec_cmd("antigravity-ide"))
hl.bind(mainMod .. " + E",           hl.dsp.exec_cmd("thunar"))

-- Shutdown / lock
hl.bind("CTRL + SHIFT + ESCAPE",     hl.dsp.exec_cmd("systemctl poweroff"))
hl.bind("ALT + SHIFT + L",           hl.dsp.exec_cmd("dms ipc call lock lock"))
hl.bind(mainMod .. " + SHIFT + E",   hl.dsp.exit())
hl.bind("CTRL + ALT + Delete",       hl.dsp.exec_cmd("dms ipc call processlist focusOrToggle"))

-- Monitor input switch
hl.bind("SUPER + ALT + 2",           hl.dsp.exec_cmd("ddcutil setvcp 60 12"))

-- Cheat sheet
hl.bind(mainMod .. " + SHIFT + slash", hl.dsp.exec_cmd("dms ipc call keybinds toggle hyprland"))

-- === Audio Controls ===
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("dms ipc call audio increment 3"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("dms ipc call audio decrement 3"), { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("dms ipc call audio mute"),         { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("dms ipc call audio micmute"),      { locked = true })
hl.bind("XF86AudioPause",       hl.dsp.exec_cmd("dms ipc call mpris playPause"),    { locked = true })
hl.bind("XF86AudioPlay",        hl.dsp.exec_cmd("dms ipc call mpris playPause"),    { locked = true })
hl.bind("XF86AudioPrev",        hl.dsp.exec_cmd("dms ipc call mpris previous"),     { locked = true })
hl.bind("XF86AudioNext",        hl.dsp.exec_cmd("dms ipc call mpris next"),         { locked = true })
hl.bind("CTRL + XF86AudioRaiseVolume", hl.dsp.exec_cmd("dms ipc call mpris increment 3"), { locked = true, repeating = true })
hl.bind("CTRL + XF86AudioLowerVolume", hl.dsp.exec_cmd("dms ipc call mpris decrement 3"), { locked = true, repeating = true })

-- === Brightness Controls ===
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("dms ipc call brightness increment 5 \"\""), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("dms ipc call brightness decrement 5 \"\""), { locked = true, repeating = true })

-- === Window Management ===
hl.bind(mainMod .. " + Q",           hl.dsp.window.close())
hl.bind(mainMod .. " + F",           hl.dsp.window.fullscreen({ mode = 1 }))
hl.bind(mainMod .. " + SHIFT + F",   hl.dsp.window.fullscreen({ mode = 0 }))
hl.bind(mainMod .. " + SHIFT + T",   hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + W",           function() hl.dispatch("togglegroup") end)
hl.bind(mainMod .. " + SHIFT + W",   hl.dsp.exec_cmd("dms ipc call window-rules toggle"))

-- === Focus Navigation ===
hl.bind(mainMod .. " + left",        hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + down",        hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + up",          hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + right",       hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + H",           hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + J",           hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + K",           hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + L",           hl.dsp.focus({ direction = "right" }))

-- === Window Movement ===
hl.bind(mainMod .. " + SHIFT + left",  hl.dsp.window.move({ direction = "left" }))
hl.bind(mainMod .. " + SHIFT + down",  hl.dsp.window.move({ direction = "down" }))
hl.bind(mainMod .. " + SHIFT + up",    hl.dsp.window.move({ direction = "up" }))
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.move({ direction = "right" }))
hl.bind(mainMod .. " + SHIFT + H",     hl.dsp.window.move({ direction = "left" }))
hl.bind(mainMod .. " + SHIFT + J",     hl.dsp.window.move({ direction = "down" }))
hl.bind(mainMod .. " + SHIFT + K",     hl.dsp.window.move({ direction = "up" }))
hl.bind(mainMod .. " + SHIFT + L",     hl.dsp.window.move({ direction = "right" }))

-- === Column Navigation ===
hl.bind(mainMod .. " + Home",         hl.dsp.focus({ window = "first" }))
hl.bind(mainMod .. " + End",          hl.dsp.focus({ window = "last" }))

-- === Monitor Navigation ===
hl.bind(mainMod .. " + CTRL + left",  hl.dsp.focus({ monitor = "left" }))
hl.bind(mainMod .. " + CTRL + right", hl.dsp.focus({ monitor = "right" }))
hl.bind(mainMod .. " + CTRL + H",     hl.dsp.focus({ monitor = "left" }))
hl.bind(mainMod .. " + CTRL + J",     hl.dsp.focus({ monitor = "down" }))
hl.bind(mainMod .. " + CTRL + K",     hl.dsp.focus({ monitor = "up" }))
hl.bind(mainMod .. " + CTRL + L",     hl.dsp.focus({ monitor = "right" }))

-- === Move Window to Monitor ===
hl.bind(mainMod .. " + SHIFT + CTRL + left",  hl.dsp.window.move({ monitor = "left" }))
hl.bind(mainMod .. " + SHIFT + CTRL + down",  hl.dsp.window.move({ monitor = "down" }))
hl.bind(mainMod .. " + SHIFT + CTRL + up",    hl.dsp.window.move({ monitor = "up" }))
hl.bind(mainMod .. " + SHIFT + CTRL + right", hl.dsp.window.move({ monitor = "right" }))
hl.bind(mainMod .. " + SHIFT + CTRL + H",     hl.dsp.window.move({ monitor = "left" }))
hl.bind(mainMod .. " + SHIFT + CTRL + J",     hl.dsp.window.move({ monitor = "down" }))
hl.bind(mainMod .. " + SHIFT + CTRL + K",     hl.dsp.window.move({ monitor = "up" }))
hl.bind(mainMod .. " + SHIFT + CTRL + L",     hl.dsp.window.move({ monitor = "right" }))

-- === Workspace Navigation ===
hl.bind(mainMod .. " + Page_Down",    hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + Page_Up",      hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + U",            hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + I",            hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + CTRL + down",  hl.dsp.window.move({ workspace = "e+1" }))
hl.bind(mainMod .. " + CTRL + up",    hl.dsp.window.move({ workspace = "e-1" }))
hl.bind(mainMod .. " + CTRL + U",     hl.dsp.window.move({ workspace = "e+1" }))
hl.bind(mainMod .. " + CTRL + I",     hl.dsp.window.move({ workspace = "e-1" }))

-- === Move Workspaces (silent) ===
hl.bind(mainMod .. " + SHIFT + Page_Down", hl.dsp.window.move({ workspace = "e+1" }))
hl.bind(mainMod .. " + SHIFT + Page_Up",   hl.dsp.window.move({ workspace = "e-1" }))
hl.bind(mainMod .. " + SHIFT + U",         hl.dsp.window.move({ workspace = "e+1" }))
hl.bind(mainMod .. " + SHIFT + I",         hl.dsp.window.move({ workspace = "e-1" }))

-- === Workspace Management ===
hl.bind("CTRL + SHIFT + R",           hl.dsp.exec_cmd("dms ipc call workspace-rename open"))

-- === Mouse Wheel Navigation ===
hl.bind(mainMod .. " + mouse_down",        hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",          hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + CTRL + mouse_down", hl.dsp.window.move({ workspace = "e+1" }))
hl.bind(mainMod .. " + CTRL + mouse_up",   hl.dsp.window.move({ workspace = "e-1" }))

-- === Numbered Workspaces ===
for i = 1, 9 do
    hl.bind(mainMod .. " + " .. i,           hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. i,   hl.dsp.window.move({ workspace = i }))
end

-- === Column Management ===
hl.bind(mainMod .. " + bracketleft",  hl.dsp.layout("preselect l"))
hl.bind(mainMod .. " + bracketright", hl.dsp.layout("preselect r"))

-- === Sizing & Layout ===
hl.bind(mainMod .. " + R",              hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + CTRL + F",       function() hl.dispatch("resizeactive", "exact 100% 100%") end)
hl.bind(mainMod .. " + minus",          function() hl.dispatch("resizeactive", "-10% 0") end,  { repeating = true })
hl.bind(mainMod .. " + equal",          function() hl.dispatch("resizeactive", "10% 0") end,   { repeating = true })
hl.bind(mainMod .. " + SHIFT + minus",  function() hl.dispatch("resizeactive", "0 -10%") end, { repeating = true })
hl.bind(mainMod .. " + SHIFT + equal",  function() hl.dispatch("resizeactive", "0 10%") end,  { repeating = true })

-- code:20 = minus key, code:21 = equal key (physical resize by 100px)
hl.bind(mainMod .. " + code:20",        function() hl.dispatch("resizeactive", "-100 0") end, { description = "Expand window left" })
hl.bind(mainMod .. " + code:21",        function() hl.dispatch("resizeactive", "100 0") end,  { description = "Shrink window left" })

-- === Move/Resize with Mouse ===
hl.bind(mainMod .. " + mouse:272",      hl.dsp.window.drag(),   { mouse = true, description = "Move window" })
hl.bind(mainMod .. " + mouse:273",      hl.dsp.window.resize(), { mouse = true, description = "Resize window" })

-- === Screenshots ===
hl.bind("Print",             hl.dsp.exec_cmd("dms screenshot"))
hl.bind("CTRL + Print",      hl.dsp.exec_cmd("dms screenshot full"))
hl.bind("ALT + Print",       hl.dsp.exec_cmd("dms screenshot window"))

-- === System Controls ===
hl.bind(mainMod .. " + SHIFT + P",      function() hl.dispatch("dpms", "toggle") end)

-- === Gamescope Session Switch ===
-- SUPER+SHIFT+G: exits Hyprland entirely and launches dedicated gamescope session
-- (720p→1080p FSR 1.0, 45 FPS, AMD Vega 8 tuned)
hl.bind("SUPER + SHIFT + G",            hl.dsp.exec_cmd("/home/vishvaa/.local/bin/switch-to-gamescope"))


--------------------
---- WINDOW RULES --
--------------------

-- Tile rules
hl.window_rule({ match = { class = "^(org\\.wezfurlong\\.wezterm)$" },      tile = true })
hl.window_rule({ match = { class = "^(gnome-control-center)$" },            tile = true })
hl.window_rule({ match = { class = "^(pavucontrol)$" },                     tile = true })
hl.window_rule({ match = { class = "^(nm-connection-editor)$" },            tile = true })

-- Rounding for GNOME apps
hl.window_rule({ match = { class = "^(org\\.gnome\\.)" },                   rounding = 12 })

-- Float rules
hl.window_rule({ match = { class = "^(org\\.gnome\\.Calculator)$" },        float = true })
hl.window_rule({ match = { class = "^(gnome-calculator)$" },                float = true })
hl.window_rule({ match = { class = "^(galculator)$" },                      float = true })
hl.window_rule({ match = { class = "^(blueman-manager)$" },                 float = true })
hl.window_rule({ match = { class = "^(org\\.gnome\\.Nautilus)$" },          float = true })
hl.window_rule({ match = { class = "^(xdg-desktop-portal)$" },              float = true })
hl.window_rule({ match = { class = "^(zoom)$" },                            float = true })

-- Firefox Picture-in-Picture
hl.window_rule({ match = { class = "^(firefox)$", title = "^(Picture-in-Picture)$" }, float = true })

-- Steam notifications
hl.window_rule({ match = { class = "^(steam)$", title = "^(notificationtoasts)" }, no_initial_focus = true, pin = true })

-- Layer rules
hl.layer_rule({ match = { namespace = "^(quickshell)$" },  no_anim = true })
hl.layer_rule({ match = { namespace = "^dms:.*" },          no_anim = true })


-----------------------
---- DMS INCLUDES -----
-----------------------

-- DMS auto-managed configs — load after main config so they can override
require("dms.colors")
require("dms.layout")
require("dms.input")
require("dms.windowrules")
require("dms.binds")
require("dms.binds-user")
require("dms.outputs")
