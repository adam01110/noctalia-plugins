--!nonstrict

local function render()
    local data = noctalia.state.get("displays")
    local pending = type(data) == "table" and data.pending or nil
    local overrides = type(data) == "table" and tonumber(data.overrides) or 0
    local active = pending ~= nil or overrides > 0
    local glyph = noctalia.getConfig("glyph")
    if type(glyph) ~= "string" or glyph == "" then
        glyph = "device-desktop"
    end
    local children = {
        -- Idle: no colour, so the glyph inherits the bar's icon colour like built-in widgets.
        ui.glyph({ name = glyph, size = 15, color = active and "primary" or nil }),
    }
    -- Match Albedo Monitor's 12px bar text; the count shows only while active.
    if pending ~= nil then
        children[#children + 1] = ui.label({
            text = tostring(pending.remaining) .. "s",
            fontSize = 12,
            color = "primary",
            fontWeight = "semibold",
        })
    end
    barWidget.setVisible(true)
    barWidget.render(ui.row({ align = "center", gap = 6 }, children))
    if pending ~= nil then
        barWidget.setTooltip("Display change reverts in " .. tostring(pending.remaining) .. " s")
    elseif overrides > 0 then
        barWidget.setTooltip(
            tostring(overrides)
                .. (overrides == 1 and " display differs" or " displays differ")
                .. " from the Hyprland config"
        )
    else
        barWidget.setTooltip("Displays")
    end
end

noctalia.state.watch("displays", render)

function onClick()
    noctalia.togglePanel("adam0/hypr-displays:panel")
end

render()
