--!nonstrict
-- One card per connected output, a scaled layout sketch, and a keep/revert banner.

local Displays = require("./lib/displays.luau")

local SKETCH_WIDTH, SKETCH_HEIGHT = 440, 132
local opened = false
local drafts = {}
local inputRevision = 0
local selected = nil

local function label(text, size, color, extra)
    local props = {
        text = text,
        fontSize = size or 12,
        color = color or "on_surface",
        maxLines = 2,
    }
    for key, value in pairs(extra or {}) do
        props[key] = value
    end
    return ui.label(props)
end

local function panelBorder()
    local enabled = noctalia.getSetting("shell.panel.borders")
    local width = noctalia.getSetting("shell.panel.border_width")
    local color = noctalia.getSetting("shell.panel.border_color")
    if type(width) ~= "number" or width ~= width or math.abs(width) == math.huge then
        width = 1
    end
    if type(color) ~= "string" or color == "" then
        color = "outline_variant"
    end
    return { width = enabled == false and 0 or math.clamp(width, 0, 20), color = color }
end

local function radiusScale()
    local scale = noctalia.getSetting("shell.corner_radius_scale")
    if type(scale) ~= "number" or scale ~= scale or math.abs(scale) == math.huge then
        scale = 1
    end
    return math.max(0, scale)
end

local function send(command)
    command.nonce = noctalia.nowMs()
    noctalia.state.set("command", command)
end

local function data()
    local value = noctalia.state.get("displays")
    if type(value) ~= "table" then
        return { loaded = false, monitors = {}, error = "", overrides = 0 }
    end
    return value
end

-- Monitor-like tables for Displays.validate.
local function liveList(monitors)
    local list = {}
    for _, monitor in ipairs(monitors) do
        list[#list + 1] = { name = monitor.name, availableModes = monitor.raw.availableModes }
    end
    return list
end

local function plannedSpecs(monitors)
    local specs = {}
    for _, monitor in ipairs(monitors) do
        specs[#specs + 1] = drafts[monitor.name] or monitor.spec
    end
    return specs
end

local function changedSpecs(monitors)
    local changes = {}
    for _, monitor in ipairs(monitors) do
        local draft = drafts[monitor.name]
        if draft ~= nil and not Displays.same(draft, monitor.spec) then
            changes[#changes + 1] = draft
        end
    end
    return changes
end

local render

local function edit(monitor, patch)
    local spec = Displays.copy(drafts[monitor.name] or monitor.spec)
    for key, value in pairs(patch) do
        spec[key] = value
    end
    drafts[monitor.name] = spec
    render()
end

local function card(key, children, scale, border, extra)
    local props = {
        key = key,
        gap = 10,
        padding = 12,
        fill = "surface_container/0.58",
        radius = 12 * scale,
        border = border.color,
        borderWidth = border.width,
    }
    for name, value in pairs(extra or {}) do
        props[name] = value
    end
    return ui.column(props, children)
end

local function field(text, control)
    return ui.row({ gap = 12, align = "center" }, {
        label(text, 12, "on_surface_variant", { flexGrow = 1, maxLines = 1 }),
        control,
    })
end

local function badge(text, color, scale)
    return ui.row({
        align = "center",
        paddingH = 8,
        paddingV = 2,
        fill = color .. "/0.14",
        radius = 10 * scale,
    }, {
        label(text, 12, color, { maxLines = 1 }),
    })
end

-- Paint each output at its layout position. Children of a column stack, so
-- translateY subtracts the heights already stacked above.
local function selectOutput(name)
    selected = name
    inputRevision += 1
    render()
end

local function sketch(specs, scale)
    local placed = Displays.placed(specs)
    if #placed == 0 then
        return nil
    end
    local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
    for _, spec in ipairs(placed) do
        local w, h = Displays.logicalSize(spec)
        minX, minY = math.min(minX, spec.x), math.min(minY, spec.y)
        maxX, maxY = math.max(maxX, spec.x + w), math.max(maxY, spec.y + h)
    end
    local factor =
        math.min((SKETCH_WIDTH - 16) / (maxX - minX), (SKETCH_HEIGHT - 16) / (maxY - minY))
    local offsetX = (SKETCH_WIDTH - (maxX - minX) * factor) / 2
    local offsetY = (SKETCH_HEIGHT - (maxY - minY) * factor) / 2
    local mirrors = {}
    for _, spec in ipairs(specs) do
        if not spec.disabled and spec.mirror ~= "" then
            mirrors[spec.mirror] = (mirrors[spec.mirror] and (mirrors[spec.mirror] .. ", ") or "")
                .. spec.output
        end
    end
    local tiles, stacked = {}, 0
    for _, spec in ipairs(placed) do
        local w, h = Displays.logicalSize(spec)
        local width = math.max(24, math.floor(w * factor) - 2)
        local height = math.max(18, math.floor(h * factor) - 2)
        local children = { label(spec.output, 12, "on_surface", { maxLines = 1 }) }
        if mirrors[spec.output] ~= nil and height >= 40 then
            children[#children + 1] =
                label("+ " .. mirrors[spec.output], 12, "on_surface_variant", { maxLines = 1 })
        end
        tiles[#tiles + 1] = ui.column({
            key = "tile-" .. spec.output,
            width = width,
            height = height,
            translateX = offsetX + (spec.x - minX) * factor + 1,
            translateY = offsetY + (spec.y - minY) * factor + 1 - stacked,
            fill = spec.output == selected and "primary/0.30" or "primary/0.12",
            border = spec.output == selected and "primary" or "primary/0.35",
            borderWidth = spec.output == selected and 2 or 1,
            radius = math.min(10 * scale, height / 4),
            justify = "center",
            align = "center",
            gap = 2,
            clip = true,
            tooltip = spec.output
                .. " · "
                .. string.format("%d × %d at %d, %d", w, h, spec.x, spec.y),
            onClick = function()
                selectOutput(spec.output)
            end,
        }, children)
        stacked += height
    end
    return ui.column({
        key = "sketch",
        width = SKETCH_WIDTH,
        height = SKETCH_HEIGHT,
        gap = 0,
        align = "start",
        clip = true,
        fill = "surface/0.45",
        radius = 10 * scale,
    }, tiles)
end

local function placementOptions(monitor, spec, specs)
    local labels, values = { "Custom" }, { false }
    if spec.disabled or spec.mirror ~= "" then
        return labels, values, 0
    end
    local selected = 0
    for _, anchor in ipairs(Displays.placed(specs)) do
        if anchor.output ~= monitor.name then
            for _, side in ipairs(Displays.SIDES) do
                labels[#labels + 1] = Displays.SIDE_LABELS[side] .. " " .. anchor.output
                values[#values + 1] = { anchor = anchor, side = side }
                local x, y = Displays.place(spec, anchor, side)
                if selected == 0 and x == spec.x and y == spec.y then
                    selected = #labels - 1
                end
            end
        end
    end
    return labels, values, selected
end

local function positionInput(monitor, spec, axis)
    return ui.input({
        key = "pos-" .. axis .. "-" .. monitor.name .. "-" .. tostring(inputRevision),
        value = tostring(spec[axis]),
        placeholder = string.upper(axis),
        controlSize = "sm",
        width = 86,
        onChange = function(text)
            local value = tonumber(text)
            if value ~= nil and value == math.floor(value) and math.abs(value) < 100000 then
                local current = drafts[monitor.name] or monitor.spec
                if current[axis] ~= value then
                    edit(monitor, { [axis] = value })
                end
            end
        end,
    })
end

local function rotationButtons(monitor, spec)
    local buttons = {}
    for index, text in ipairs(Displays.ROTATIONS) do
        local active = spec.transform % 4 == index - 1
        buttons[index] = ui.button({
            key = "rotation-" .. monitor.name .. "-" .. tostring(index - 1),
            text = text,
            controlSize = "sm",
            variant = active and "primary" or "default",
            width = 70,
            height = 32,
            onClick = function()
                edit(monitor, { transform = (spec.transform >= 4 and 4 or 0) + index - 1 })
            end,
        })
    end
    return buttons
end

local function monitorCard(monitor, specs, scale, border)
    local spec = drafts[monitor.name] or monitor.spec
    local changed = drafts[monitor.name] ~= nil
        and not Displays.same(drafts[monitor.name], monitor.spec)
    local on = not spec.disabled
    local mirroring = on and spec.mirror ~= ""
    local logicalW, logicalH = Displays.logicalSize(spec)

    local badges = {}
    if monitor.focused then
        badges[#badges + 1] = badge("Focused", "primary", scale)
    end
    if monitor.overridden then
        badges[#badges + 1] = badge("Temporary", "tertiary", scale)
    end
    if changed then
        badges[#badges + 1] = badge("Unsaved", "secondary", scale)
    end

    local detail
    if not on then
        detail = "Off"
    elseif mirroring then
        detail = "Mirroring " .. spec.mirror
    elseif logicalW ~= nil then
        detail = string.format("%d × %d at %d, %d", logicalW, logicalH, spec.x, spec.y)
    else
        detail = spec.mode
    end
    if monitor.description ~= "" and monitor.description ~= monitor.name then
        detail = monitor.description .. " · " .. detail
    end

    local enabledCount = 0
    for _, other in ipairs(specs) do
        if not other.disabled and other.mirror == "" then
            enabledCount += 1
        end
    end

    local header = ui.row({ gap = 10, align = "center" }, {
        ui.glyph({
            name = string.match(monitor.name, "^eDP") and "device-laptop" or "device-desktop",
            size = 20,
            color = on and "primary" or "on_surface_variant",
        }),
        ui.column({ gap = 2, flexGrow = 1 }, {
            ui.row({ gap = 6, align = "center" }, {
                ui.label({
                    text = monitor.name,
                    fontSize = 14,
                    fontWeight = "semibold",
                    color = "on_surface",
                    maxLines = 1,
                }),
                ui.row({ gap = 4, align = "center" }, badges),
            }),
            label(detail, 12, "on_surface_variant", { maxLines = 1 }),
        }),
        ui.toggle({
            key = "on-" .. monitor.name,
            checked = on,
            -- The last usable output cannot be switched off.
            enabled = not on or mirroring or enabledCount > 1,
            onChange = function(value)
                local patch = { disabled = value ~= "true" }
                if value == "true" then
                    patch.x, patch.y =
                        Displays.rightEdge(plannedSpecs(data().monitors), monitor.name)
                    if spec.mode == "preferred" or Displays.parseMode(spec.mode) == nil then
                        patch.mode = monitor.modes[1] or "preferred"
                    end
                    inputRevision += 1
                end
                edit(monitor, patch)
            end,
        }),
    })

    local body = { header }
    if not on then
        return card("monitor-" .. monitor.name, body, scale, border)
    end

    -- Mirror: off, or any other output that is on and not itself a mirror.
    local mirrorLabels, mirrorValues, mirrorIndex = { "Off" }, { "" }, 0
    for _, other in ipairs(specs) do
        if other.output ~= monitor.name and not other.disabled and other.mirror == "" then
            mirrorLabels[#mirrorLabels + 1] = other.output
            mirrorValues[#mirrorValues + 1] = other.output
            if spec.mirror == other.output then
                mirrorIndex = #mirrorLabels - 1
            end
        end
    end
    if spec.mirror ~= "" and mirrorIndex == 0 then
        mirrorLabels[#mirrorLabels + 1] = spec.mirror
        mirrorValues[#mirrorValues + 1] = spec.mirror
        mirrorIndex = #mirrorLabels - 1
    end
    body[#body + 1] = field(
        "Mirror",
        ui.select({
            key = "mirror-" .. monitor.name,
            options = mirrorLabels,
            selectedIndex = mirrorIndex,
            controlSize = "sm",
            width = 330,
            enabled = #mirrorLabels > 1,
            onChange = function(index)
                local source = mirrorValues[(tonumber(index) or 0) + 1] or ""
                local patch = { mirror = source }
                if source == "" then
                    patch.x, patch.y =
                        Displays.rightEdge(plannedSpecs(data().monitors), monitor.name)
                    inputRevision += 1
                end
                edit(monitor, patch)
            end,
        })
    )

    if mirroring then
        return card("monitor-" .. monitor.name, body, scale, border)
    end

    local modes = table.clone(monitor.modes)
    if not table.find(modes, spec.mode) then
        table.insert(modes, 1, spec.mode)
    end
    local modeLabels, modeIndex = {}, -1
    for index, mode in ipairs(modes) do
        modeLabels[index] = Displays.formatMode(mode)
        if mode == spec.mode then
            modeIndex = index - 1
        end
    end
    body[#body + 1] = field(
        "Resolution",
        ui.select({
            key = "mode-" .. monitor.name,
            options = modeLabels,
            selectedIndex = modeIndex,
            placeholder = Displays.formatMode(spec.mode),
            controlSize = "sm",
            width = 330,
            onChange = function(index)
                local mode = modes[(tonumber(index) or 0) + 1]
                if mode ~= nil then
                    edit(monitor, { mode = mode })
                end
            end,
        })
    )

    local scales = Displays.scales(spec)
    local scaleLabels, scaleIndex = {}, -1
    for index, value in ipairs(scales) do
        scaleLabels[index] = Displays.formatScale(value) .. "×"
        if math.abs(value - spec.scale) < 1e-4 then
            scaleIndex = index - 1
        end
    end
    body[#body + 1] = field(
        "Scale",
        ui.select({
            key = "scale-" .. monitor.name,
            options = scaleLabels,
            selectedIndex = scaleIndex,
            controlSize = "sm",
            width = 330,
            onChange = function(index)
                local value = scales[(tonumber(index) or 0) + 1]
                if value ~= nil then
                    edit(monitor, { scale = value })
                end
            end,
        })
    )

    body[#body + 1] = field(
        "Rotation",
        ui.row({ gap = 4, align = "center", width = 330 }, {
            rotationButtons(monitor, spec)[1],
            rotationButtons(monitor, spec)[2],
            rotationButtons(monitor, spec)[3],
            rotationButtons(monitor, spec)[4],
            ui.button({
                key = "flip-" .. monitor.name,
                glyph = "flip-vertical",
                tooltip = "Flip",
                controlSize = "sm",
                -- Glyph-only buttons are square, so width sets the height too.
                width = 32,
                height = 32,
                selected = spec.transform >= 4,
                onClick = function()
                    edit(monitor, { transform = (spec.transform + 4) % 8 })
                end,
            }),
        })
    )

    local placeLabels, placeValues, placeIndex = placementOptions(monitor, spec, specs)
    body[#body + 1] = field(
        "Position",
        ui.row({ gap = 6, align = "center", width = 330 }, {
            ui.select({
                key = "place-" .. monitor.name,
                options = placeLabels,
                selectedIndex = placeIndex,
                controlSize = "sm",
                flexGrow = 1,
                enabled = #placeLabels > 1,
                onChange = function(index)
                    local choice = placeValues[(tonumber(index) or 0) + 1]
                    if choice then
                        local x, y = Displays.place(spec, choice.anchor, choice.side)
                        inputRevision += 1
                        edit(monitor, { x = x, y = y })
                    end
                end,
            }),
            positionInput(monitor, spec, "x"),
            positionInput(monitor, spec, "y"),
        })
    )

    return card("monitor-" .. monitor.name, body, scale, border)
end

render = function()
    if not opened then
        return
    end
    local state = data()
    local monitors = state.monitors or {}
    local scale = radiusScale()
    local border = panelBorder()

    -- Drop drafts for outputs that disappeared or already match.
    local live = {}
    for _, monitor in ipairs(monitors) do
        live[monitor.name] = monitor
    end
    for name, draft in pairs(drafts) do
        if live[name] == nil or Displays.same(draft, live[name].spec) then
            drafts[name] = nil
        end
    end

    if live[selected] == nil then
        selected = nil
        for _, monitor in ipairs(monitors) do
            if selected == nil or monitor.focused then
                selected = monitor.name
            end
            if monitor.focused then
                break
            end
        end
    end

    local specs = plannedSpecs(monitors)
    local changes = changedSpecs(monitors)
    local names = {}
    for _, spec in ipairs(changes) do
        names[spec.output] = true
    end
    local problem = #changes > 0 and Displays.validate(specs, liveList(monitors), names) or nil

    local content = {}
    if state.pending ~= nil then
        content[#content + 1] = card("pending", {
            ui.row({ gap = 10, align = "center" }, {
                ui.glyph({ name = "clock", size = 18, color = "primary" }),
                ui.column({ gap = 2, flexGrow = 1 }, {
                    label("Keep these settings?", 14, "on_surface", { fontWeight = "semibold" }),
                    label(
                        "Reverting in " .. tostring(state.pending.remaining) .. " s",
                        12,
                        "on_surface_variant"
                    ),
                }),
                ui.button({
                    key = "revert",
                    text = "Revert",
                    controlSize = "sm",
                    onClick = function()
                        send({ action = "revert" })
                    end,
                }),
                ui.button({
                    key = "keep",
                    text = "Keep",
                    variant = "primary",
                    controlSize = "sm",
                    onClick = function()
                        send({ action = "keep" })
                    end,
                }),
            }),
        }, scale, border, { border = "primary", borderWidth = math.max(1, border.width) })
    end
    if state.error ~= nil and state.error ~= "" then
        content[#content + 1] = card("error", {
            ui.row({ gap = 10, align = "center" }, {
                ui.glyph({ name = "alert-triangle", size = 18, color = "error" }),
                label(state.error, 12, "on_surface", { flexGrow = 1, maxLines = 4 }),
                ui.button({
                    glyph = "x",
                    variant = "ghost",
                    controlSize = "sm",
                    tooltip = "Dismiss",
                    onClick = function()
                        send({ action = "dismiss" })
                    end,
                }),
            }),
        }, scale, border)
    end

    if not state.loaded then
        content[#content + 1] = card("loading", {
            label("Reading Hyprland outputs…", 12, "on_surface_variant"),
        }, scale, border)
    else
        local layout = {
            ui.row({ justify = "space_between", align = "center" }, {
                label("Layout", 14, "on_surface", { fontWeight = "semibold" }),
                label("Select a display to edit it", 12, "on_surface_variant"),
            }),
        }
        local map = sketch(specs, scale)
        if map ~= nil then
            layout[#layout + 1] = ui.row({ justify = "center" }, { map })
        end
        -- Outputs that take no layout space stay reachable here.
        local hidden = {}
        for _, spec in ipairs(specs) do
            if spec.disabled or spec.mirror ~= "" then
                hidden[#hidden + 1] = ui.button({
                    key = "chip-" .. spec.output,
                    text = spec.output
                        .. (spec.disabled and " · off" or (" · mirrors " .. spec.mirror)),
                    glyph = spec.disabled and "device-desktop-off" or "copy",
                    variant = "ghost",
                    controlSize = "sm",
                    selected = spec.output == selected,
                    onClick = function()
                        selectOutput(spec.output)
                    end,
                })
            end
        end
        if #hidden > 0 then
            layout[#layout + 1] = ui.row({ gap = 6, align = "center" }, hidden)
        end
        content[#content + 1] = card("layout", layout, scale, border)
        if live[selected] ~= nil then
            content[#content + 1] = monitorCard(live[selected], specs, scale, border)
        end
    end

    local footer = {}
    if problem ~= nil then
        footer[#footer + 1] = label(problem, 12, "error", { flexGrow = 1 })
    else
        footer[#footer + 1] = label(
            #changes > 0
                    and (tostring(#changes) .. (#changes == 1 and " unsaved change" or " unsaved changes"))
                or "Temporary until Hyprland reloads",
            12,
            "on_surface_variant",
            { flexGrow = 1 }
        )
    end
    footer[#footer + 1] = ui.button({
        key = "discard",
        text = "Discard",
        controlSize = "sm",
        enabled = #changes > 0,
        onClick = function()
            drafts = {}
            inputRevision += 1
            render()
        end,
    })
    footer[#footer + 1] = ui.button({
        key = "apply",
        text = "Apply",
        glyph = "check",
        variant = "primary",
        controlSize = "sm",
        enabled = #changes > 0 and problem == nil and not state.busy and state.pending == nil,
        onClick = function()
            send({ action = "apply", specs = changedSpecs(data().monitors) })
            drafts = {}
            inputRevision += 1
        end,
    })

    panel.render(ui.column({ flexGrow = 1, padding = 16, gap = 12 }, {
        ui.row({ justify = "space_between", align = "center" }, {
            label("Displays", 18),
            ui.row({ key = "panel-actions", align = "center", gap = 6 }, {
                ui.button({
                    glyph = "refresh",
                    controlSize = "sm",
                    tooltip = "Refresh",
                    onClick = function()
                        send({ action = "refresh" })
                    end,
                }),
                ui.button({
                    glyph = "restore",
                    controlSize = "sm",
                    tooltip = "Restore Hyprland config",
                    enabled = (state.overrides or 0) > 0 and not state.busy,
                    onClick = function()
                        drafts = {}
                        inputRevision += 1
                        send({ action = "restore" })
                    end,
                }),
                ui.button({
                    glyph = "x",
                    controlSize = "sm",
                    tooltip = "Close",
                    onClick = function()
                        panel.close()
                    end,
                }),
            }),
        }),
        ui.scroll({ key = "displays", flexGrow = 1, gap = 10 }, content),
        ui.row({ key = "footer", gap = 8, align = "center" }, footer),
    }))
end

noctalia.state.watch("displays", function()
    render()
end)

function onOpen()
    opened = true
    send({ action = "refresh" })
    render()
end

function onClose()
    opened = false
    drafts = {}
    selected = nil
end

function onIpc(event, payload)
    if event == "select" then
        selectOutput(tostring(payload or ""))
    end
end
