-- Hyprland entry point. Edit settings directly in hyprland/*.lua.
local home = assert(os.getenv("HOME"), "HOME is not set")
local hypr = home .. "/.config/hypr"
local boot = require("core.bootstrap")
local lib = require("hyprland.lib")

-- Load the locally built workspace overview before configuring bindings.
-- hl.plugin.load(home .. "/Projects/hyprscroll/scrolloverview.so")
hl.exec_cmd("hyprpm reload")

hl.config({
    plugin = {
        scrolloverview = {
            blur = true,
            layout = "horizontal",
            wallpaper = 2,
            wallpaper_layer = "background",
        },
    },
})

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

for _, name in ipairs({
    "env", "general", "input", "misc", "animations", "decoration", "group",
    "functions", "execs", "rules", "gestures", "keybinds",
}) do
    boot.safe_require("hyprland." .. name)
end

-- Optional files maintained by display configuration tools.
for _, name in ipairs({ "workspaces", "monitors" }) do
    if lib.is_file_exists(hypr .. "/" .. name .. ".lua") then boot.safe_require(name) end
end
boot.safe_require("hyprland.shellOverrides.main")

-- Noctalia generates the current wallpaper palette and applies it directly.
local noctalia = boot.safe_require("noctalia")
if type(noctalia) == "table" and type(noctalia.apply_theme) == "function" then
    noctalia.apply_theme()
end
