--!nonstrict
barWidget.setGlyph("cards")
barWidget.setText("")
barWidget.setTooltip("Cards — Markdown notes")

local serial = 0
function onClick()
    serial = serial + 1
    noctalia.state.set("command", { action = "toggle", serial = serial })
end
