--!nonstrict
-- Hyprland Displays: pure helpers, service commands, panel drafts and bar widget.

local state, watchers = {}, {}
local commands, pendingCallbacks = {}, {}
local interval, now, notified, toggled = nil, 1000, nil, nil
local scale, borders, borderWidth, borderColor = 1.5, true, 2, "outline_variant"
local confirm = 15
local subscriber, renderedPanel, bar, tooltip = nil, nil, nil, nil
local config = { glyph = "device-desktop" }

local function decodeStub(value)
    if type(value) ~= "table" then
        error("invalid JSON")
    end
    return value
end

local noctalia = {
    getConfig = function(key)
        if key == "confirm_seconds" then
            return confirm
        end
        return config[key]
    end,
    getSetting = function(key)
        if key == "shell.corner_radius_scale" then
            return scale
        elseif key == "shell.panel.borders" then
            return borders
        elseif key == "shell.panel.border_width" then
            return borderWidth
        elseif key == "shell.panel.border_color" then
            return borderColor
        end
        error("Unexpected setting: " .. key)
    end,
    setUpdateInterval = function(value)
        interval = value
    end,
    nowMs = function()
        return now
    end,
    notifyError = function(title, body)
        notified = { title, body }
    end,
    string = {
        trim = function(value)
            return (string.gsub(value, "^%s*(.-)%s*$", "%1"))
        end,
    },
    state = {
        get = function(key)
            return state[key]
        end,
        set = function(key, value)
            state[key] = value
            for _, callback in ipairs(watchers[key] or {}) do
                callback(value)
            end
        end,
        watch = function(key, callback)
            watchers[key] = watchers[key] or {}
            table.insert(watchers[key], callback)
        end,
    },
    runAsync = function(argv, callback, timeout)
        commands[#commands + 1] = argv
        if callback ~= nil then
            assert(timeout == 5000)
            pendingCallbacks[#pendingCallbacks + 1] = { argv = argv, callback = callback }
        end
        return true
    end,
    json = { decode = decodeStub },
    compositor = {
        subscribe = function(_, callback)
            subscriber = callback
            return 7
        end,
        unsubscribe = function(id)
            assert(id == 7)
            return true
        end,
    },
    togglePanel = function(id)
        toggled = id
    end,
}
local ui = setmetatable({}, {
    __index = function(_, kind)
        return function(props, children)
            return { kind = kind, props = props or {}, children = children }
        end
    end,
})
local panel = {
    close = function() end,
    render = function(value)
        renderedPanel = value
    end,
}
local barWidget = {
    setVisible = function(value)
        assert(value == true)
    end,
    render = function(value)
        bar = value
    end,
    setTooltip = function(value)
        tooltip = value
    end,
}

local Displays = (function()
    -- DISPLAYS_SOURCE
end)()

local function monitor(id, name, x, extra)
    local value = {
        id = id,
        name = name,
        description = name == "eDP-1" and "BOE 0x0718" or "Dell U2720Q",
        width = 1920,
        height = 1080,
        refreshRate = 60.012,
        x = x,
        y = 0,
        scale = 1,
        transform = 0,
        focused = id == 0,
        disabled = false,
        mirrorOf = "none",
        currentFormat = "XRGB8888",
        colorManagementPreset = "srgb",
        availableModes = { "1920x1080@60.01Hz", "1920x1080@60.01Hz", "1280x720@60.00Hz" },
    }
    for key, item in pairs(extra or {}) do
        value[key] = item
    end
    return value
end

-- Pure helpers
do
    local w, h, hz = Displays.parseMode("2560x1440@143.97Hz")
    assert(w == 2560 and h == 1440 and hz == 143.97)
    local laptop = monitor(0, "eDP-1", 0)
    assert(#Displays.modes(laptop) == 2, "Duplicate modes must collapse")
    assert(Displays.currentMode(laptop) == "1920x1080@60.01")
    local external = monitor(1, "DP-1", 0, { mirrorOf = "0", currentFormat = "XRGB2101010" })
    local spec = Displays.specOf(external, { laptop, external })
    assert(spec.mirror == "eDP-1" and spec.bitdepth == 10 and spec.cm == "srgb")
    spec = Displays.specOf(monitor(0, "eDP-1", 0, { transform = 1, scale = 1.5 }), { laptop })
    local lw, lh = Displays.logicalSize(spec)
    assert(lw == 720 and lh == 1280, "Odd transforms swap axes")
    local scales = Displays.scales({ mode = "1920x1080@60", scale = 1 })
    local found = {}
    for _, value in ipairs(scales) do
        found[Displays.formatScale(value)] = true
    end
    assert(found["1.25"] and found["1.33"] and found["2"] and not found["1.75"])
    assert(#Displays.scales({ mode = "1920x1080@60", scale = 1.1 }) == #scales + 1)
    assert(Displays.formatMode("1920x1080@60.01") == "1920 × 1080 · 60.01 Hz")
    local a = {
        output = "A",
        mode = "1920x1080@60",
        x = 0,
        y = 0,
        scale = 1,
        transform = 0,
        mirror = "",
        disabled = false,
    }
    local b = Displays.copy(a)
    b.output = "B"
    assert(select(1, Displays.place(b, a, "left")) == -1920)
    local x, y = Displays.place(b, a, "below")
    assert(x == 0 and y == 1080)
    assert(Displays.rightEdge({ a, b }, "B") == 1920)
    local live = {
        { name = "A", availableModes = { "1920x1080@60.00Hz" } },
        { name = "B", availableModes = { "1920x1080@60.00Hz" } },
    }
    assert(string.find(Displays.validate({ a, b }, live), "overlaps", 1, true))
    b.x = 1920
    assert(Displays.validate({ a, b }, live) == nil)
    b.mode = "800x600@60"
    assert(string.find(Displays.validate({ a, b }, live), "does not support", 1, true))
    b.mode = "1920x1080@60"
    b.mirror = "A"
    assert(Displays.validate({ a, b }, live) == nil, "Mirrors take no layout space")
    a.mirror = "B"
    assert(Displays.validate({ a, b }, live) ~= nil, "A mirror cannot be mirrored")
    a.mirror, a.disabled = "", true
    assert(string.find(Displays.validate({ a, b }, live), "off", 1, true))
    b.mirror = ""
    assert(Displays.validate({ a, b }, live) == nil)
    b.disabled = true
    assert(string.find(Displays.validate({ a, b }, live), "At least one", 1, true))

    local quoted = Displays.expression({
        output = 'D"P',
        mode = "1920x1080@60",
        x = -1920,
        y = 0,
        scale = 4 / 3,
        transform = 5,
        mirror = "",
        disabled = false,
        bitdepth = 10,
        cm = "hdr",
    })
    assert(
        quoted
            == 'hl.monitor({ output = "D\\"P", disabled = false, mode = "1920x1080@60", position = "-1920x0", scale = 1.33333, transform = 5, mirror = "", bitdepth = 10, cm = "hdr" })',
        quoted
    )
    local script = Displays.script({
        { output = "Off", disabled = true },
        {
            output = "Copy",
            disabled = false,
            mirror = "Main",
            mode = "preferred",
            x = 0,
            y = 0,
            scale = 1,
            transform = 0,
        },
        {
            output = "Main",
            disabled = false,
            mirror = "",
            mode = "preferred",
            x = 0,
            y = 0,
            scale = 1,
            transform = 0,
        },
    })
    local main, copy, off =
        string.find(script, '"Main"', 1, true),
        string.find(script, '"Copy"', 1, true),
        string.find(script, '"Off"', 1, true)
    assert(main < copy and copy < off, "Sources first, disables last")
    assert(string.sub(script, 1, 13) == "(function() " .. "h")
end
print("Hyprland Displays: helpers passed")

local function reply(index, stdout, exitCode)
    local item = table.remove(pendingCallbacks, index or 1)
    item.callback({ exitCode = exitCode or 0, stdout = stdout, stderr = "" })
    return item.argv
end

do
    -- SERVICE_SOURCE
end
local serviceUpdate, serviceIpc, serviceExit = update, onIpc, onExit

local laptop, external = monitor(0, "eDP-1", 0), monitor(1, "DP-1", 1920)
assert(subscriber ~= nil and interval == 30000)
assert(commands[1][1] == "hyprctl" and commands[1][3] == "all" and commands[1][4] == "-j")
reply(1, { external, laptop })
assert(state.displays.loaded and #state.displays.monitors == 2)
assert(state.displays.monitors[1].name == "eDP-1", "Outputs are sorted by id")

-- Apply a scale change through the panel command channel.
local changed = Displays.copy(state.displays.monitors[2].spec)
changed.scale = 2
noctalia.state.set("command", { action = "apply", specs = { changed }, nonce = 1 })
assert(state.displays.busy == true)
local argv = reply(1, "ok")
assert(argv[2] == "eval" and string.find(argv[3], "scale = 2", 1, true))
assert(interval == 1000 and state.displays.pending.remaining == 15)
assert(state.displays.overrides == 1)
reply(1, { laptop, monitor(1, "DP-1", 1920, { scale = 2 }) })
now = now + 16000
serviceUpdate()
argv = reply(1, "ok")
assert(string.find(argv[3], "scale = 1,", 1, true), "Expired changes revert to the previous scale")
assert(state.displays.pending == nil and interval == 30000)
reply(1, { laptop, external })

-- Keep stops the countdown.
noctalia.state.set("command", { action = "mirror", target = "DP-1", source = "eDP-1", nonce = 2 })
argv = reply(1, "ok")
assert(string.find(argv[3], 'mirror = "eDP-1"', 1, true))
reply(1, { laptop, monitor(1, "DP-1", 0, { mirrorOf = "0" }) })
serviceIpc("keep", "")
assert(state.displays.pending == nil)
now = now + 60000
serviceUpdate()
assert(pendingCallbacks[1].argv[2] == "monitors", "Kept changes are not reverted")
reply(1, { laptop, monitor(1, "DP-1", 0, { mirrorOf = "0" }) })

-- Unmirroring puts the output back right of the layout.
serviceIpc("unmirror", "DP-1")
argv = reply(1, "ok")
assert(
    string.find(argv[3], 'position = "1920x0"', 1, true)
        and string.find(argv[3], 'mirror = ""', 1, true)
)
reply(1, { laptop, external })
serviceIpc("revert", "")
reply(1, "ok")
reply(1, { laptop, external })

-- Invalid plans never reach Hyprland.
serviceIpc("set", "DP-1 x=100")
assert(#pendingCallbacks == 0 and string.find(state.displays.error, "overlaps", 1, true))
serviceIpc("set", "DP-1 bogus=1")
assert(state.displays.error == "Unknown display setting bogus=1")
noctalia.state.set("command", { action = "dismiss", nonce = 3 })
assert(state.displays.error == "")

-- Rejections surface Hyprland's message and leave no countdown.
serviceIpc("set", "DP-1 transform=1 y=0")
local item = table.remove(pendingCallbacks, 1)
item.callback({
    exitCode = 7,
    stdout = "error: hl.monitor: error applying field 'transform'\n",
    stderr = "",
})
assert(notified[2] == "error: hl.monitor: error applying field 'transform'")
assert(state.displays.pending == nil)
reply(1, { laptop, external })

-- Config reloads drop overrides and pending confirmations.
confirm = 15
serviceIpc("set", "DP-1 scale=1.5")
reply(1, "ok")
reply(1, { laptop, monitor(1, "DP-1", 1920, { scale = 1.5 }) })
assert(state.displays.overrides >= 1 and state.displays.pending ~= nil)
subscriber("configreloaded", "")
reply(1, { laptop, external })
assert(state.displays.overrides == 0 and state.displays.pending == nil)
subscriber("monitoraddedv2", "2,HDMI-A-1,")
reply(1, { laptop, external })

-- Without confirmation, changes apply directly.
confirm = 0
serviceIpc("set", "DP-1 scale=2")
reply(1, "ok")
assert(state.displays.pending == nil)
reply(1, { laptop, external })
confirm = 15

-- A second change during a countdown reverts together with the first.
serviceIpc("set", "DP-1 scale=1.5")
reply(1, "ok")
reply(1, { laptop, monitor(1, "DP-1", 1920, { scale = 1.5 }) })
serviceIpc("set", "DP-1 scale=2")
reply(1, "ok")
reply(1, { laptop, monitor(1, "DP-1", 1920, { scale = 2 }) })
serviceIpc("revert", "")
argv = reply(1, "ok")
assert(
    string.find(argv[3], "scale = 1,", 1, true),
    "Revert returns to the state before the first change"
)
reply(1, { laptop, external })

-- Exit during a countdown restores the previous layout.
serviceIpc("set", "DP-1 scale=1.25")
reply(1, "ok")
reply(1, { laptop, monitor(1, "DP-1", 1920, { scale = 1.25 }) })
local before = #commands
serviceExit()
assert(#commands == before + 1 and string.find(commands[#commands][3], "scale = 1,", 1, true))
print("Hyprland Displays: service passed")

do
    -- PANEL_SOURCE
end
local panelOpen, panelIpc = onOpen, onIpc

local function find(tree, predicate)
    if predicate(tree) then
        return tree
    end
    for _, child in ipairs(tree.children or {}) do
        local found = find(child, predicate)
        if found then
            return found
        end
    end
end
local function byKey(key)
    return find(renderedPanel, function(node)
        return node.props.key == key
    end)
end

serviceIpc("keep", "")
state.command = nil
panelOpen()
assert(state.command.action == "refresh")
reply(1, { laptop, external })
assert(
    byKey("monitor-DP-1") == nil and byKey("monitor-eDP-1") ~= nil,
    "Only the focused output expands"
)
byKey("tile-DP-1").props.onClick()
local card = byKey("monitor-DP-1")
assert(card.props.radius == 12 * scale and card.props.borderWidth == 2)
assert(card.props.border == "outline_variant")
assert(byKey("layout") ~= nil and byKey("tile-eDP-1").props.translateY > 0)
assert(byKey("tile-DP-1").props.translateX > byKey("tile-eDP-1").props.translateX)
assert(byKey("tile-DP-1").props.borderWidth == 2 and byKey("tile-eDP-1").props.borderWidth == 1)
assert(byKey("apply").props.enabled == false)

byKey("scale-DP-1").props.onChange("6")
assert(byKey("apply").props.enabled == true, "A changed scale can be applied")
byKey("rotation-DP-1-1").props.onClick()
assert(
    byKey("rotation-DP-1-1").props.variant == "primary"
        and byKey("rotation-DP-1-0").props.variant == "default"
)
byKey("flip-DP-1").props.onClick()
byKey("apply").props.onClick()
assert(state.command.action == "apply" and #state.command.specs == 1)
local sent = state.command.specs[1]
assert(sent.output == "DP-1" and sent.scale == 2 and sent.transform == 5, tostring(sent.transform))
table.remove(pendingCallbacks, 1)

-- Mirroring hides layout controls and moves the output to a chip.
byKey("mirror-DP-1").props.onChange("1")
assert(byKey("mode-DP-1") == nil and byKey("tile-DP-1") == nil, "A mirror is drawn on its source")
local chip = byKey("chip-DP-1")
assert(chip.props.selected == true and chip.props.text == "DP-1 · mirrors eDP-1")
byKey("tile-eDP-1").props.onClick()
assert(byKey("on-eDP-1").props.enabled == false, "The last usable output stays on")
byKey("chip-DP-1").props.onClick()
byKey("on-DP-1").props.onChange("false")
assert(byKey("chip-DP-1").props.text == "DP-1 · off" and byKey("mirror-DP-1") == nil)
byKey("discard").props.onClick()
assert(byKey("mode-DP-1") ~= nil and byKey("chip-DP-1") == nil)

-- Overlapping manual positions block Apply with a reason.
find(renderedPanel, function(node)
    return type(node.props.key) == "string" and string.sub(node.props.key, 1, 10) == "pos-x-DP-1"
end).props.onChange("100")
assert(byKey("apply").props.enabled == false)
assert(find(renderedPanel, function(node)
    return type(node.props.text) == "string"
        and string.find(node.props.text, "overlaps", 1, true) ~= nil
end))
byKey("place-DP-1").props.onChange("1")
byKey("apply").props.onClick()
local placed = state.command.specs[1]
assert(placed.x == -1920 and placed.y == 0, "Left of eDP-1")

-- Shell settings: borders off and square corners.
borders, scale = false, 0
panelIpc("select", "DP-1")
assert(byKey("monitor-DP-1").props.borderWidth == 0 and byKey("monitor-DP-1").props.radius == 0)
borders, scale = true, 1.5

state.displays.pending = { remaining = 9, outputs = { "DP-1" } }
noctalia.state.set("displays", state.displays)
assert(byKey("pending") ~= nil and byKey("apply").props.enabled == false)
byKey("keep").props.onClick()
assert(state.command.action == "keep")
print("Hyprland Displays: panel passed")

state.displays = { loaded = true, monitors = {}, overrides = 1, pending = { remaining = 9 } }

do
    -- STATUS_SOURCE
end
local glyph = find(bar, function(node)
    return node.kind == "glyph"
end)
assert(glyph.props.color == "primary" and glyph.props.size == 15)
local count = find(bar, function(node)
    return node.kind == "label"
end)
assert(count.props.text == "9s" and count.props.fontSize == 12)
state.displays.pending = nil
state.displays.overrides = 0
noctalia.state.set("displays", state.displays)
assert(find(bar, function(node)
    return node.kind == "label"
end) == nil and tooltip == "Displays")
assert(find(bar, function(node)
    return node.kind == "glyph"
end).props.color == nil, "Idle glyph inherits the bar icon colour")
onClick()
assert(toggled == "adam0/hypr-displays:panel")
print("Hyprland Displays: bar widget passed")
