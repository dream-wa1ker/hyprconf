-- ~/.config/hypr/hyprland/gestures.lua
-- dream-wa1ker

local vars = require("hyprland.variables")
local scratchpad = require("hyprland.lib.scratchpad")
local special = require("hyprland.lib.special_workspace")

hl.config({
    gestures = {
        workspace_swipe_distance                 = 700,
        workspace_swipe_cancel_ratio             = 0.15,
        workspace_swipe_min_speed_to_force       = 5,
        workspace_swipe_direction_lock           = true,
        workspace_swipe_direction_lock_threshold = 10,
        workspace_swipe_create_new               = true,
    },
})

-- 3-finger horizontal swipe: switch workspace
hl.gesture({
    fingers   = vars.workspaceSwipeFingers,
    direction = "horizontal",
    action    = "workspace",
})

-- 3-finger swipe up: show special/scratchpad workspace
hl.gesture({
    fingers        = vars.gestureFingers,
    direction      = "up",
    action         = scratchpad.show,
})

-- 3-finger swipe down: hide special/scratchpad workspace
hl.gesture({
    fingers        = vars.gestureFingers,
    direction      = "down",
    action         = scratchpad.hide,
})

-- 4-finger swipe down: sleep
hl.gesture({
    fingers   = vars.gestureFingersMore,
    direction = "down",
    action    = function()
        hl.exec_cmd(vars.sleepGestureCmd)
    end,
})

-- 3-finger pinch: fullscreen toggle
hl.gesture({
    fingers   = vars.gestureFingersFullscreen,
    direction = "pinch",
    action    = "fullscreen",
})

-- CTRL controls music; SHIFT sends/returns the focused scratchpad window.
hl.gesture({
    fingers = vars.gestureFingers,
    direction = "up",
    mods = "CTRL",
    action = function() special.show("music") end,
})
hl.gesture({
    fingers = vars.gestureFingers,
    direction = "down",
    mods = "CTRL",
    action = function() special.hide("music") end,
})
-- Send the focused window to the scratchpad without opening it.
hl.gesture({
    fingers = vars.gestureFingers,
    direction = "down",
    mods = "SHIFT",
    action = scratchpad.send,
})
-- Return the focused scratchpad window to the normal workspace underneath.
hl.gesture({
    fingers = vars.gestureFingers,
    direction = "up",
    mods = "SHIFT",
    action = scratchpad.restore,
})
