-- ~/.config/hypr/hyprland/variables.lua
-- dream-wa1ker
-- Application and desktop settings. Edit shortcuts in hyprland/keybinds.lua.

-- Choose "kitty" or "foot" here. The other terminal becomes secondary automatically.
-- Super+Enter launches primary; Ctrl+Alt+Enter launches secondary.
local primaryTerminal = "kitty"
local terminals = {
    kitty = { command = "kitty", classes = { "kitty" }, exec_args = { "-e" } },
    foot = { command = "foot", classes = { "foot" }, exec_args = { "-e" } },
}
assert(terminals[primaryTerminal], 'primaryTerminal must be "kitty" or "foot"')
local secondaryTerminal = primaryTerminal == "kitty" and "foot" or "kitty"

return {
    ------------------
    ---- HYPRLAND ----
    ------------------

    -- Each app is defined once: command, classes, terminal wrapping, and geometry.
    -- command is a trusted shell command; terminal wraps it in apps.terminal.
    -- exec_args is the terminal's argument separator (e.g. {"-e"} or {"--"}).
    -- Geometry affects floating launches/toggles; auto_float also creates a native rule.
    -- Rule-only records may omit command. Classes are exact strings, not regexes.
    apps                            = {
        terminal = terminals[primaryTerminal],
        secondaryTerminal = terminals[secondaryTerminal],
        browser = { command = "chromium", classes = { "chromium" } },
        editor = { command = "nvim", terminal = true },
        fileManager = {
            command = "luciole",
            terminal = false,
            classes = { "dev.noctalia.luciole" },
            geometry = { w = 1000, h = 600, x = 100, y = 100 },
        },
        audioMixer = {
            command = "pavucontrol",
            classes = { "org.pulseaudio.pavucontrol", "pavucontrol" },
            geometry = { wp = 0.45, hp = 0.45 },
            auto_float = true,
        },
        bluetooth = {
            command = "blueman-manager",
            classes = { "blueman-manager" },
            geometry = { wp = 0.6, hp = 0.7 },
            auto_float = true,
        },
        appearance = {
            command = "nwg-look",
            classes = { "nwg-look" },
            geometry = { wp = 0.5, hp = 0.6 },
            auto_float = true,
        },
        partitionManager = {
            command = "partitionmanager",
            classes = { "org.kde.partitionmanager" },
            geometry = { wp = 0.7, hp = 0.8 },
            auto_float = true,
        },
        tuba = {
            command = "tuba",
            classes = { "dev.geopjr.Tuba" },
            geometry = { wp = 0.7, hp = 0.8 },
            auto_float = true,
        },
        networkEditor = {
            command = "nm-connection-editor",
            classes = { "nm-connection-editor" },
            geometry = { wp = 0.45, hp = 0.45 },
            auto_float = true,
        },
        kdePortal = {
            classes = { "org.freedesktop.impl.portal.desktop.kde" },
            geometry = { wp = 0.6, hp = 0.65 },
            auto_float = true,
        },
        zotero = {
            command = "zotero",
            classes = { "Zotero" },
            geometry = { wp = 0.45, hp = 0.45 },
            auto_float = true,
        },
        noctalia = {
            classes = { "dev.noctalia.Noctalia" },
            geometry = { w = 1080, h = 920 },
            auto_float = true,
        },
        spotify = {
            command = "spotify-launcher",
            classes = { "Spotify", "spotify" },
            geometry = { w = 1168, h = 810, x = 726, y = 365, center = false },
            auto_float = true,
        },
        colorPicker = { command = "hyprpicker -a" },
    },

    -- Touchpad / gestures
    touchpadDisableTyping           = true,
    touchpadScrollFactor            = 0.3,
    gestureFingers                  = 3,
    workspaceSwipeFingers           = 3,
    gestureFingersMore              = 4,
    gestureFingersFullscreen        = 3,

    -- Raise the focused window within Hyprland's native stacking layers.
    raiseOnFocus                    = true,

    -- Blur
    blurEnabled                     = true,
    blurSpecialWs                   = false,
    blurPopups                      = true,
    blurInputMethods                = true,
    blurSize                        = 6,
    blurPasses                      = 3,
    blurXray                        = true,

    -- Shadow
    shadowEnabled                   = true,
    shadowRange                     = 15,
    shadowRenderPower               = 4,
    shadowColour                    = "rgba(00000020)",

    -- Gaps
    workspaceGaps                   = 20,
    windowGapsIn                    = 5,
    windowGapsOut                   = 10,
    singleWindowGapsOut             = 10,
    -- Special overlay left gap depends on the normal workspace underneath.
    specialWorkspaceEmptyLeftGap    = 50,
    specialWorkspaceOccupiedLeftGap = 10,

    -- Window styling
    windowOpacity                   = 0.80,
    windowRounding                  = 12,
    windowBorderSize                = 1,

    -- Miscellaneous behavior
    floatingMoveStep                = 50, -- pixels per Super+Shift+Arrow repeat
    volumeStep                      = 10,
    volumeMax                       = 100,
    cursorTheme                     = "Bibata-Modern-Classic",
    cursorSize                      = 14,
    sleepGestureCmd                 = "systemctl suspend-then-hibernate",
    shell                           = "noctalia", -- executable name or path, without arguments
    autostartKdeConnect             = true,       -- launch the indicator at session startup

    -- Fallback geometry for applications without their own specification.
    defaultRule                     = { wp = 0.55, hp = 0.6 },
}
