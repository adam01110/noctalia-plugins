--!nonstrict
-- Reads Hyprland outputs, applies runtime monitor rules, and reverts them
-- unless kept. Rules applied here last until Hyprland reloads its config.

local Displays = require("./lib/displays.luau")

local monitors = {}
local overridden = {}
local pending = nil
local errorText = ""
local busy = false
local loaded = false
local refreshing, refreshAgain = false, false
local subscription = nil

local function confirmSeconds()
    local value = tonumber(noctalia.getConfig("confirm_seconds"))
    if value == nil or value ~= value then
        return 15
    end
    return math.clamp(math.floor(value), 0, 120)
end

local function publish()
    local list = {}
    for _, monitor in ipairs(monitors) do
        list[#list + 1] = {
            name = monitor.name,
            description = tostring(monitor.description or ""),
            focused = monitor.focused == true,
            modes = Displays.modes(monitor),
            spec = Displays.specOf(monitor, monitors),
            overridden = overridden[monitor.name] == true,
            raw = {
                id = monitor.id,
                width = monitor.width,
                height = monitor.height,
                refreshRate = monitor.refreshRate,
                availableModes = monitor.availableModes,
                disabled = monitor.disabled,
            },
        }
    end
    table.sort(list, function(a, b)
        return (tonumber(a.raw.id) or 0) < (tonumber(b.raw.id) or 0)
    end)
    local count = 0
    for _ in pairs(overridden) do
        count += 1
    end
    noctalia.state.set("displays", {
        loaded = loaded,
        monitors = list,
        error = errorText,
        busy = busy,
        overrides = count,
        pending = pending
                and {
                    remaining = math.max(
                        0,
                        math.ceil((pending.deadline - noctalia.nowMs()) / 1000)
                    ),
                    outputs = pending.outputs,
                }
            or nil,
    })
end

local function refresh()
    if refreshing then
        refreshAgain = true
        return
    end
    refreshing = true
    local accepted = noctalia.runAsync({ "hyprctl", "monitors", "all", "-j" }, function(result)
        refreshing = false
        local ok, decoded = false, nil
        if type(result) == "table" and result.exitCode == 0 and not result.timedOut then
            ok, decoded = pcall(noctalia.json.decode, result.stdout or "")
        end
        if ok and type(decoded) == "table" then
            monitors = decoded
            loaded = true
            if errorText == "Could not read Hyprland outputs" then
                errorText = ""
            end
        else
            errorText = "Could not read Hyprland outputs"
        end
        publish()
        if refreshAgain then
            refreshAgain = false
            refresh()
        end
    end, 5000)
    if accepted == false then
        refreshing = false
        errorText = "Could not run hyprctl"
        publish()
    end
end

local function schedule()
    noctalia.setUpdateInterval(pending and 1000 or 30000)
end

local function liveSpecs()
    local specs = {}
    for _, monitor in ipairs(monitors) do
        specs[#specs + 1] = Displays.specOf(monitor, monitors)
    end
    return specs
end

-- The planned layout: live state with the requested rules on top.
local function plan(changes)
    local byName = {}
    for _, spec in ipairs(changes) do
        byName[spec.output] = spec
    end
    local specs = {}
    for _, spec in ipairs(liveSpecs()) do
        specs[#specs + 1] = byName[spec.output] or spec
    end
    return specs
end

local function apply(changes, revert)
    if busy or type(changes) ~= "table" or #changes == 0 then
        return
    end
    local planned = plan(changes)
    local names = {}
    for _, spec in ipairs(changes) do
        names[spec.output] = true
    end
    local problem = Displays.validate(planned, monitors, names)
    if problem ~= nil and not revert then
        errorText = problem
        publish()
        return
    end
    -- A change made during a countdown reverts together with the earlier one.
    local before, saved = {}, {}
    if pending ~= nil and not revert then
        for _, spec in ipairs(pending.previous) do
            before[#before + 1] = spec
            saved[spec.output] = true
        end
    end
    local live = Displays.byName(monitors)
    for _, spec in ipairs(changes) do
        local monitor = live[spec.output]
        if monitor ~= nil and not saved[spec.output] then
            before[#before + 1] = Displays.specOf(monitor, monitors)
        end
    end
    busy = true
    errorText = ""
    publish()
    local accepted = noctalia.runAsync(
        { "hyprctl", "eval", Displays.script(changes) },
        function(result)
            busy = false
            local failed = type(result) ~= "table" or result.exitCode ~= 0 or result.timedOut
            if failed then
                local detail = type(result) == "table"
                        and noctalia.string.trim((result.stdout or "") .. (result.stderr or ""))
                    or ""
                errorText = detail ~= "" and string.sub(detail, 1, 300)
                    or "Hyprland rejected the change"
                noctalia.notifyError("Displays", errorText)
            else
                local outputs = {}
                for _, spec in ipairs(before) do
                    outputs[#outputs + 1] = spec.output
                end
                for _, spec in ipairs(changes) do
                    overridden[spec.output] = true
                end
                local seconds = confirmSeconds()
                if revert or seconds == 0 then
                    pending = nil
                else
                    pending = {
                        previous = before,
                        outputs = outputs,
                        deadline = noctalia.nowMs() + seconds * 1000,
                    }
                end
            end
            schedule()
            publish()
            refresh()
        end,
        5000
    )
    if accepted == false then
        busy = false
        errorText = "Could not run hyprctl"
        publish()
    end
end

local function keep()
    pending = nil
    schedule()
    publish()
end

local function revert()
    if pending == nil then
        return
    end
    local previous = pending.previous
    pending = nil
    apply(previous, true)
end

local function restore()
    pending = nil
    schedule()
    noctalia.runAsync({ "hyprctl", "reload" }, function(result)
        if type(result) ~= "table" or result.exitCode ~= 0 then
            errorText = "Hyprland could not reload its config"
            publish()
        end
        -- The configreloaded event clears overrides and refreshes.
    end, 5000)
end

local function specFor(name)
    for _, monitor in ipairs(monitors) do
        if monitor.name == name then
            return Displays.specOf(monitor, monitors)
        end
    end
    return nil
end

local function mirror(target, source)
    local spec = specFor(target)
    if spec == nil then
        errorText = tostring(target) .. " is not connected"
        publish()
        return
    end
    spec.disabled = false
    if source == nil or source == "" then
        spec.mirror = ""
        spec.x, spec.y = Displays.rightEdge(liveSpecs(), target)
    else
        spec.mirror = source
    end
    apply({ spec }, false)
end

local FIELDS = {
    mode = "string",
    mirror = "string",
    scale = "number",
    transform = "number",
    x = "number",
    y = "number",
    disabled = "boolean",
}

-- `set DP-1 scale=1.5 transform=1`: unspecified fields keep their live value.
local function set(words)
    local spec = specFor(words[1])
    if spec == nil then
        errorText = tostring(words[1]) .. " is not connected"
        publish()
        return
    end
    for index = 2, #words do
        local key, value = string.match(words[index], "^([%w_]+)=(.*)$")
        local kind = key and FIELDS[key]
        if kind == "number" then
            value = tonumber(value)
        elseif kind == "boolean" then
            value = value == "true" or value == "1"
        end
        if kind == nil or value == nil then
            errorText = "Unknown display setting " .. words[index]
            publish()
            return
        end
        spec[key] = value
    end
    apply({ spec }, false)
end

local function handle(command)
    if type(command) ~= "table" then
        return
    end
    local action = command.action
    if action == "refresh" then
        refresh()
    elseif action == "apply" then
        apply(command.specs, false)
    elseif action == "keep" then
        keep()
    elseif action == "revert" then
        revert()
    elseif action == "restore" then
        restore()
    elseif action == "mirror" then
        mirror(command.target, command.source)
    elseif action == "dismiss" then
        errorText = ""
        publish()
    end
end

noctalia.state.watch("command", handle)

function update()
    if pending ~= nil and noctalia.nowMs() >= pending.deadline then
        revert()
        return
    end
    if pending ~= nil then
        publish()
    else
        refresh()
    end
end

function onOutputsChanged()
    refresh()
end

function onIpc(event, payload)
    local words = {}
    for word in string.gmatch(tostring(payload or ""), "%S+") do
        words[#words + 1] = word
    end
    if event == "set" then
        set(words)
    elseif event == "mirror" then
        handle({ action = "mirror", target = words[1], source = words[2] })
    elseif event == "unmirror" then
        handle({ action = "mirror", target = words[1], source = "" })
    else
        handle({ action = event })
    end
end

function onExit()
    -- An unconfirmed layout must not outlive the countdown that guards it.
    if pending ~= nil then
        noctalia.runAsync({ "hyprctl", "eval", Displays.script(pending.previous) })
    end
    if subscription ~= nil then
        noctalia.compositor.unsubscribe(subscription)
    end
end

subscription = noctalia.compositor.subscribe(nil, function(event)
    if event == "configreloaded" then
        overridden = {}
        pending = nil
        schedule()
        refresh()
    elseif
        string.sub(event, 1, 12) == "monitoradded"
        or string.sub(event, 1, 14) == "monitorremoved"
    then
        refresh()
    end
end)

schedule()
refresh()
