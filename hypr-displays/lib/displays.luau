--!nonstrict
-- Pure helpers shared by the service and panel. `monitor` tables are entries of
-- `hyprctl monitors all -j`; a spec is the runtime rule the plugin applies.

local M = {}

M.ROTATIONS = { "0°", "90°", "180°", "270°" }
M.SIDES = { "left", "right", "above", "below" }
M.SIDE_LABELS = { left = "Left of", right = "Right of", above = "Above", below = "Below" }

local SCALES = { 1, 1.25, 4 / 3, 1.5, 1.6, 5 / 3, 1.75, 2, 2.25, 2.5, 3 }
local PRESETS = {
    auto = true,
    srgb = true,
    dcip3 = true,
    dp3 = true,
    adobe = true,
    wide = true,
    edid = true,
    hdr = true,
    hdredid = true,
}

-- "1920x1080@143.98Hz" or "1920x1080@144" -> 1920, 1080, 143.98
function M.parseMode(mode)
    if type(mode) ~= "string" then
        return nil
    end
    local w, h, hz = string.match(mode, "^(%d+)x(%d+)@([%d%.]+)")
    if w == nil then
        return nil
    end
    return tonumber(w), tonumber(h), tonumber(hz)
end

-- Rule form of each advertised mode, without duplicates.
function M.modes(monitor)
    local list, seen = {}, {}
    for _, available in ipairs(monitor.availableModes or {}) do
        local mode = string.gsub(available, "Hz$", "")
        if M.parseMode(mode) ~= nil and not seen[mode] then
            seen[mode] = true
            list[#list + 1] = mode
        end
    end
    return list
end

-- The advertised mode closest to what the output runs now.
function M.currentMode(monitor)
    local width, height, rate = monitor.width, monitor.height, tonumber(monitor.refreshRate)
    local best, distance = nil, math.huge
    for _, mode in ipairs(M.modes(monitor)) do
        local w, h, hz = M.parseMode(mode)
        if w == width and h == height and rate ~= nil and math.abs(hz - rate) < distance then
            best, distance = mode, math.abs(hz - rate)
        end
    end
    if best ~= nil and distance < 0.5 then
        return best
    end
    if type(width) == "number" and width > 0 and rate ~= nil and rate > 0 then
        return string.format("%dx%d@%.3f", width, height, rate)
    end
    return M.modes(monitor)[1] or "preferred"
end

function M.byName(monitors)
    local map = {}
    for _, monitor in ipairs(monitors) do
        map[monitor.name] = monitor
    end
    return map
end

local function mirrorName(monitor, monitors)
    local id = tonumber(monitor.mirrorOf)
    if id == nil then
        return ""
    end
    for _, other in ipairs(monitors) do
        if tonumber(other.id) == id then
            return other.name
        end
    end
    return ""
end

-- The live state of one output as an explicit rule.
function M.specOf(monitor, monitors)
    local format = tostring(monitor.currentFormat or "")
    return {
        output = monitor.name,
        mode = M.currentMode(monitor),
        x = math.floor(tonumber(monitor.x) or 0),
        y = math.floor(tonumber(monitor.y) or 0),
        scale = tonumber(monitor.scale) or 1,
        transform = math.clamp(math.floor(tonumber(monitor.transform) or 0), 0, 7),
        mirror = mirrorName(monitor, monitors),
        disabled = monitor.disabled == true,
        -- Runtime rules replace the configured one, so carry colour settings over.
        bitdepth = (
            string.find(format, "2101010", 1, true) or string.find(format, "16161616", 1, true)
        )
                and 10
            or 8,
        cm = PRESETS[monitor.colorManagementPreset] and monitor.colorManagementPreset or nil,
    }
end

function M.copy(spec)
    local result = {}
    for key, value in pairs(spec) do
        result[key] = value
    end
    return result
end

function M.same(a, b)
    if a.disabled and b.disabled then
        return true
    end
    return a.disabled == b.disabled
        and a.mirror == b.mirror
        and a.mode == b.mode
        and a.x == b.x
        and a.y == b.y
        and math.abs(a.scale - b.scale) < 1e-4
        and a.transform == b.transform
end

-- Size in layout pixels; odd transforms swap the axes.
function M.logicalSize(spec)
    local w, h = M.parseMode(spec.mode)
    if w == nil or type(spec.scale) ~= "number" or spec.scale <= 0 then
        return nil
    end
    if spec.transform % 2 == 1 then
        w, h = h, w
    end
    return math.round(w / spec.scale), math.round(h / spec.scale)
end

local function wholePixels(w, h, scale)
    local lw, lh = w / scale, h / scale
    return math.abs(lw - math.round(lw)) < 0.01 and math.abs(lh - math.round(lh)) < 0.01
end

-- Common fractional scales that give whole layout pixels, plus the current one.
function M.scales(spec)
    local w, h = M.parseMode(spec.mode)
    local list = {}
    for _, scale in ipairs(SCALES) do
        if w == nil or wholePixels(w, h, scale) then
            list[#list + 1] = scale
        end
    end
    local found = false
    for _, scale in ipairs(list) do
        found = found or math.abs(scale - spec.scale) < 1e-4
    end
    if not found then
        list[#list + 1] = spec.scale
        table.sort(list)
    end
    return list
end

function M.formatScale(scale)
    local text = string.format("%.2f", scale)
    text = string.gsub(text, "0+$", "")
    return (string.gsub(text, "%.$", ""))
end

function M.formatMode(mode)
    local w, h, hz = M.parseMode(mode)
    if w == nil then
        return tostring(mode)
    end
    return string.format("%d × %d · %s Hz", w, h, M.formatScale(hz))
end

-- Outputs that occupy layout space.
function M.placed(specs)
    local list = {}
    for _, spec in ipairs(specs) do
        if not spec.disabled and spec.mirror == "" and M.logicalSize(spec) ~= nil then
            list[#list + 1] = spec
        end
    end
    return list
end

-- Position of `spec` next to `anchor`, aligning the shared edge's start.
function M.place(spec, anchor, side)
    local w, h = M.logicalSize(spec)
    local aw, ah = M.logicalSize(anchor)
    if w == nil or aw == nil then
        return spec.x, spec.y
    end
    if side == "left" then
        return anchor.x - w, anchor.y
    elseif side == "right" then
        return anchor.x + aw, anchor.y
    elseif side == "above" then
        return anchor.x, anchor.y - h
    end
    return anchor.x, anchor.y + ah
end

-- First free spot right of everything else, for outputs rejoining the layout.
function M.rightEdge(specs, except)
    local x, y, found = 0, 0, false
    for _, other in ipairs(M.placed(specs)) do
        if other.output ~= except then
            local w = M.logicalSize(other)
            if not found or other.x + w > x then
                x, y, found = other.x + w, other.y, true
            end
        end
    end
    return x, y
end

local function overlaps(a, b)
    local aw, ah = M.logicalSize(a)
    local bw, bh = M.logicalSize(b)
    return a.x < b.x + bw and b.x < a.x + aw and a.y < b.y + bh and b.y < a.y + ah
end

-- Checks the whole planned layout; returns nil or a message. Modes are only
-- checked for `changed` outputs (a set of names; nil checks every output).
function M.validate(specs, monitors, changed)
    local live = M.byName(monitors)
    local bySpec, active = {}, 0
    for _, spec in ipairs(specs) do
        bySpec[spec.output] = spec
    end
    for _, spec in ipairs(specs) do
        local monitor = live[spec.output]
        if monitor == nil then
            return spec.output .. " is no longer connected"
        end
        if not spec.disabled then
            if spec.mirror ~= "" then
                local source = bySpec[spec.mirror]
                if spec.mirror == spec.output then
                    return spec.output .. " cannot mirror itself"
                elseif source == nil or source.disabled then
                    return spec.output .. " mirrors an output that is off"
                elseif source.mirror ~= "" then
                    return spec.output .. " cannot mirror " .. spec.mirror .. ", which is a mirror"
                end
            else
                active += 1
            end
            local modes = M.modes(monitor)
            local known = #modes == 0
                or spec.mode == "preferred"
                or (changed ~= nil and not changed[spec.output])
            local w, h, hz = M.parseMode(spec.mode)
            for _, mode in ipairs(modes) do
                local mw, mh, mhz = M.parseMode(mode)
                known = known or (mw == w and mh == h and math.abs(mhz - (hz or 0)) < 0.01)
            end
            if not known then
                return spec.output .. " does not support " .. M.formatMode(spec.mode)
            end
            if type(spec.scale) ~= "number" or spec.scale <= 0 or spec.scale > 10 then
                return spec.output .. " has an invalid scale"
            end
            if spec.x ~= math.floor(spec.x) or spec.y ~= math.floor(spec.y) then
                return spec.output .. " needs a whole-pixel position"
            end
        end
    end
    if active == 0 then
        return "At least one display must stay on and not mirror another"
    end
    local placed = M.placed(specs)
    for i = 1, #placed do
        for j = i + 1, #placed do
            if overlaps(placed[i], placed[j]) then
                return placed[i].output .. " overlaps " .. placed[j].output
            end
        end
    end
    return nil
end

local function quote(value)
    return string.format("%q", tostring(value))
end

function M.expression(spec)
    if spec.disabled then
        return "hl.monitor({ output = " .. quote(spec.output) .. ", disabled = true })"
    end
    local fields = {
        "output = " .. quote(spec.output),
        "disabled = false",
        "mode = " .. quote(spec.mode),
        "position = " .. quote(string.format("%dx%d", spec.x, spec.y)),
        "scale = " .. string.format("%.6g", spec.scale),
        "transform = " .. tostring(spec.transform),
        "mirror = " .. quote(spec.mirror),
        "bitdepth = " .. tostring(spec.bitdepth or 8),
    }
    if spec.cm ~= nil then
        fields[#fields + 1] = "cm = " .. quote(spec.cm)
    end
    return "hl.monitor({ " .. table.concat(fields, ", ") .. " })"
end

-- One `hyprctl eval` call. Sources come before mirrors and outputs switch off
-- last, so Hyprland never sees a layout without a usable display.
function M.script(specs)
    local ordered = {}
    for pass = 1, 3 do
        for _, spec in ipairs(specs) do
            local group = spec.disabled and 3 or (spec.mirror ~= "" and 2 or 1)
            if group == pass then
                ordered[#ordered + 1] = M.expression(spec)
            end
        end
    end
    return "(function() " .. table.concat(ordered, "; ") .. " end)()"
end

return M
