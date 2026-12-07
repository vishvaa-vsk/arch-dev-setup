-- Your keybinds. dms setup never overwrites this file.
-- Loaded after binds.lua: binding a stock key here replaces it, hl.unbind("SUPER + X") frees it.
-- Saving in the DMS keybind editor rewrites this file and keeps only hl.bind/hl.unbind lines.

hl.unbind("ALT + space")
hl.bind("ALT + space", hl.dsp.exec_cmd("dms ipc call spotlight toggle"), { description = "Default Launcher: Toggle" })

hl.unbind("ALT + SHIFT + L")
hl.bind("ALT + SHIFT + L", hl.dsp.exec_cmd("/home/vishvaa/.config/hypr/scripts/maclock.sh"), { description = "Lock Screen: macOS Liquid Glass" })
