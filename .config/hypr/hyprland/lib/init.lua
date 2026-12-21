-- ~/.config/hypr/hyprland/lib/init.lua
-- dream-wa1ker
-- Small filesystem helpers. Returns a table; defines no globals.

local M = {}

function M.is_file_exists(path)
    local f = io.open(path, "r")
    if f then
        f:close()
        return true
    end
    return false
end

-- Quote a string for /bin/sh: wrap in single quotes, turn each ' into '\''.
-- Anything that reaches os.execute must go through this; unquoted input
-- is how command injection happens.
function M.shell_quote(s)
    return "'" .. (tostring(s):gsub("'", "'\\''")) .. "'"
end

return M
