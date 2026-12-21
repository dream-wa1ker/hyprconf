local M={}
function M.zone(enabled,mode,visibleWidth,surfaceWidth,targetWidth)
    if not enabled or mode=="closed" then return 0 end
    -- Layer-shell adds the right margin to the zone. Cancel the negative slide
    -- margin, keeping the final reserved width stable throughout the animation.
    return math.max(0,math.floor(targetWidth+surfaceWidth-visibleWidth+.5 - 30))
end
return M
