-- ~/.config/hypr/hyprland/execs.lua
-- dream-wa1ker

local vars = require("hyprland.variables")
local lib = require("hyprland.lib")
local apps = require("hyprland.lib.apps")
local special = require("hyprland.lib.special_workspace")

hl.on("hyprland.start", function()
    hl.exec_cmd("hyprpm reload")
    hl.exec_cmd(lib.shell_quote(vars.shell))
    hl.exec_cmd("hyprctl setcursor " .. vars.cursorTheme .. " " .. vars.cursorSize)
    -- Core components (authentication, lock screen, notification daemon)
    hl.exec_cmd("gnome-keyring-daemon --start --components=secrets")
    hl.exec_cmd("dbus-update-activation-environment --all")
    hl.exec_cmd("sleep 1 && dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")

    hl.exec_cmd("mpris-proxy")
    hl.exec_cmd("mpd-mpris")

    -- Startup-only setting; changing it does not stop a running indicator.
    if vars.autostartKdeConnect == true then
        hl.exec_cmd("kdeconnect-indicator")
    end
end)

-- Raise on every focus change, including keyboard navigation and app activation.
-- Native stacking keeps floating windows above tiled windows; raising does not
-- change a window's layout, floating state, or fullscreen mode.
-- alter_zorder simulates pointer movement, which can emit another focus event.
local raising = false
hl.on("window.active", function(win)
    if raising or vars.raiseOnFocus ~= true then return end
    if not (win and win.mapped and not win.hidden and win.accepts_input) then return end
    local active = hl.get_active_window()
    if not (active and active.address == win.address) then return end

    raising = true
    local ok, err = pcall(function()
        hl.dispatch(hl.dsp.window.alter_zorder({ window = win, mode = "top" }))
    end)
    raising = false
    if not ok then print("[Hyprland config] raiseOnFocus: " .. tostring(err)) end
end)

-- Global empty-special handling, regardless of which binding or app moved a window.
require("hyprland.lib.special_workspaces").install()

-- Reveal the music workspace once a newly launched Spotify window maps there.
hl.on("window.open", function(win)
    if win and win.mapped and apps.find(win.class) == apps.get("spotify")
        and win.workspace and win.workspace.addressable_name == "special:music" then
        special.show("music")
    end
end)

-- Manual opacity adjustments last until reset, closing the window, or config reload.
-- Clear our tags before rules are discarded; other window tags remain untouched.
hl.on("config.unload", function()
    local fn = require("hyprland.functions")
    for _, win in ipairs(hl.get_windows({ mapped = true })) do fn.reset_window_opacity(win) end
end)
