--!nonstrict
-- Proton VPN Control Panel for Noctalia Shell
-- Provides full GUI-less control: Kill Switch, NetShield, Port Forwarding,
-- Split Tunneling, Countries on the fly, and live throughput.

local STATE_KEY = "protonvpn.status"
local COMMAND_KEY = "protonvpn.cmd"

local snapshot = noctalia.state.get(STATE_KEY)
    or {
        connected = false,
        connecting = false,
        busy = false,
        server = "",
        country = "",
        city = "",
        ip = "",
        protocol = "WireGuard",
        device = "proton0",
        signedIn = false,
        account = { username = "", plan = "" },
        config = { killSwitch = "off", netshield = "off", portForwarding = "off" },
        forwardedPort = nil,
        traffic = { rxRate = 0, txRate = 0, sessionRx = 0, sessionTx = 0, uptimeSec = 0 },
        splitTunneling = { available = false, enabled = false, apps = {}, candidates = {} },
        countries = {},
        statusText = "Disconnected",
    }

local activeTab = "connections" -- "connections" | "protection" | "account"
local filterText = ""
local selectedAppToAdd = ""
local signinUserDraft = ""

local scale = 1
local borderWidth = 1
local borderColor = "outline_variant"

local function updateTheme()
    scale = noctalia.getSetting("shell.corner_radius_scale")
    if type(scale) ~= "number" or scale ~= scale or math.abs(scale) == math.huge then
        scale = 1
    end
    scale = math.clamp(scale, 0, 2)
    borderWidth = noctalia.getSetting("shell.panel.border_width")
    if
        type(borderWidth) ~= "number"
        or borderWidth ~= borderWidth
        or math.abs(borderWidth) == math.huge
    then
        borderWidth = 1
    end
    borderWidth = noctalia.getSetting("shell.panel.borders") == false and 0
        or math.clamp(borderWidth, 0, 20)
    borderColor = noctalia.getSetting("shell.panel.border_color")
    if type(borderColor) ~= "string" or borderColor == "" then
        borderColor = "outline_variant"
    end
end

local render

local function formatSpeed(bps)
    local v = tonumber(bps) or 0
    if v < 1024 then
        return string.format("%d B/s", v)
    elseif v < 1024 * 1024 then
        return string.format("%.1f KB/s", v / 1024)
    else
        return string.format("%.1f MB/s", v / (1024 * 1024))
    end
end

local function formatBytes(b)
    local v = tonumber(b) or 0
    if v < 1024 * 1024 then
        return string.format("%.1f KB", v / 1024)
    elseif v < 1024 * 1024 * 1024 then
        return string.format("%.1f MB", v / (1024 * 1024))
    else
        return string.format("%.2f GB", v / (1024 * 1024 * 1024))
    end
end

local function sendCmd(op, payload)
    local cmd = { op = op }
    if type(payload) == "table" then
        for k, v in pairs(payload) do
            cmd[k] = v
        end
    end
    noctalia.state.set(COMMAND_KEY, cmd)
end

-- ── Tab: Connections ──────────────────────────────────────────────────────

local function renderConnectionsTab()
    local rows = {}

    -- Fastest is the primary action above; keep specialty routes secondary.
    local canConnect = snapshot.signedIn and not snapshot.busy and not snapshot.connecting
    table.insert(
        rows,
        ui.row({ gap = 8, align = "center" }, {
            ui.button({
                fontSize = 12,
                text = "Random",
                glyph = "arrows-shuffle",
                variant = "ghost",
                controlSize = "sm",
                flexGrow = 1,
                enabled = canConnect,
                onClick = function()
                    sendCmd("connect", { target = "random" })
                end,
            }),
            ui.button({
                fontSize = 12,
                text = "P2P",
                glyph = "download",
                variant = "ghost",
                controlSize = "sm",
                flexGrow = 1,
                enabled = canConnect,
                onClick = function()
                    sendCmd("connect", { target = "p2p" })
                end,
            }),
            ui.button({
                fontSize = 12,
                text = "Tor",
                glyph = "eye-off",
                variant = "ghost",
                controlSize = "sm",
                flexGrow = 1,
                enabled = canConnect,
                onClick = function()
                    sendCmd("connect", { target = "tor" })
                end,
            }),
        })
    )

    -- Search filter input
    table.insert(
        rows,
        ui.row({ gap = 8, align = "center" }, {
            ui.input({
                key = "country-search",
                value = filterText,
                placeholder = "Search countries",
                flexGrow = 1,
                controlSize = "sm",
                onChange = "onSearchChange",
            }),
            ui.button({
                glyph = "x",
                variant = "ghost",
                controlSize = "sm",
                visible = filterText ~= "",
                onClick = function()
                    filterText = ""
                    render()
                end,
            }),
        })
    )

    -- Country list
    local countryList = snapshot.countries or {}
    local listItems = {}
    local query = noctalia.string.trim(filterText):lower()

    for _, c in ipairs(countryList) do
        local code = tostring(c.code or "")
        local name = tostring(c.name or code)
        local match = (query == "")
            or name:lower():find(query, 1, true)
            or code:lower():find(query, 1, true)

        if match then
            local isCurrentCountry = snapshot.connected
                and (snapshot.country:upper() == code:upper())

            table.insert(
                listItems,
                ui.row({
                    key = `country-{code}`,
                    align = "center",
                    gap = 8,
                    paddingV = 5,
                    paddingH = 8,
                    radius = 8 * scale,
                    border = borderColor,
                    borderWidth = borderWidth,
                    fill = isCurrentCountry and "primary/0.12" or "surface_container/0.3",
                }, {
                    ui.label({
                        text = code,
                        visible = name ~= code,
                        width = 28,
                        fontSize = 11,
                        fontWeight = "bold",
                        color = isCurrentCountry and "primary" or "on_surface_variant",
                    }),
                    ui.column({ flexGrow = 1, gap = 2 }, {
                        ui.label({
                            text = name,
                            maxLines = 1,
                            fontSize = 13,
                            fontWeight = isCurrentCountry and "bold" or "normal",
                            color = isCurrentCountry and "primary" or "on_surface",
                        }),
                        ui.label({
                            text = `{c.count or 0} servers  ·  {c.load or 50}% load`,
                            fontSize = 11,
                            color = "on_surface_variant",
                        }),
                    }),
                    ui.button({
                        tooltip = isCurrentCountry and noctalia.tr("status.connected")
                            or `{noctalia.tr("actions.connect")}: {name}`,
                        variant = "ghost",
                        glyph = isCurrentCountry and "check" or "player-play",
                        controlSize = "sm",
                        enabled = not isCurrentCountry and canConnect,
                        onClick = function()
                            sendCmd("connect", { target = code })
                        end,
                    }),
                })
            )
        end
    end

    if #listItems == 0 then
        table.insert(
            rows,
            ui.column({ align = "center", padding = 20, gap = 6 }, {
                ui.glyph({ name = "search", size = 28, color = "on_surface_variant" }),
                ui.label({
                    text = #countryList == 0 and "Country list unavailable"
                        or "No matching countries",
                    color = "on_surface_variant",
                    fontSize = 11,
                }),
            })
        )
    else
        table.insert(
            rows,
            ui.scroll({
                key = "countries-scroll",
                flexGrow = 1,
                gap = 6,
                align = "stretch",
            }, listItems)
        )
    end

    return ui.column({ gap = 8, flexGrow = 1, align = "stretch" }, rows)
end

-- ── Tab: Protection ───────────────────────────────────────────────────────

local function renderProtectionTab()
    local rows = {}

    -- 1. Kill Switch
    local ksOn = (snapshot.config.killSwitch == "standard")
    table.insert(
        rows,
        ui.column({
            key = "protection-killswitch",
            padding = 8,
            radius = 8 * scale,
            border = borderColor,
            borderWidth = borderWidth,
            fill = "surface_container/0.45",
            gap = 6,
            align = "stretch",
        }, {
            ui.row({ align = "center", gap = 8 }, {
                ui.glyph({
                    name = "shield-lock",
                    size = 18,
                    color = ksOn and "primary" or "on_surface_variant",
                }),
                ui.column({ flexGrow = 1, gap = 2 }, {
                    ui.label({
                        text = noctalia.tr("protection.killswitch"),
                        fontWeight = "bold",
                        fontSize = 13,
                    }),
                    ui.label({
                        text = noctalia.tr("protection.killswitch_desc"),
                        maxLines = 3,
                        fontSize = 11,
                        color = "on_surface_variant",
                    }),
                }),
                ui.toggle({
                    checked = ksOn,
                    enabled = not snapshot.busy,
                    onChange = function(checked)
                        local val = (checked == "true" or checked == true) and "standard" or "off"
                        sendCmd("set_killswitch", { value = val })
                    end,
                }),
            }),
        })
    )

    -- 2. NetShield Ad/Malware Blocker
    local nsVal = snapshot.config.netshield or "off"
    table.insert(
        rows,
        ui.column({
            key = "protection-netshield",
            padding = 8,
            radius = 8 * scale,
            border = borderColor,
            borderWidth = borderWidth,
            fill = "surface_container/0.45",
            gap = 8,
            align = "stretch",
        }, {
            ui.row({ align = "center", gap = 8 }, {
                ui.glyph({
                    name = "shield-check",
                    size = 18,
                    color = (nsVal ~= "off") and "primary" or "on_surface_variant",
                }),
                ui.column({ flexGrow = 1, gap = 2 }, {
                    ui.label({
                        text = noctalia.tr("protection.netshield"),
                        fontWeight = "bold",
                        fontSize = 13,
                    }),
                    ui.label({
                        text = noctalia.tr("protection.netshield_desc"),
                        maxLines = 3,
                        fontSize = 11,
                        color = "on_surface_variant",
                    }),
                }),
            }),
            ui.select({
                key = "netshield-mode",
                options = {
                    noctalia.tr("protection.netshield_off"),
                    noctalia.tr("protection.netshield_malware"),
                    noctalia.tr("protection.netshield_all"),
                },
                selectedIndex = nsVal == "malware-ads-trackers" and 2
                    or (nsVal == "malware-only" and 1 or 0),
                controlSize = "sm",
                enabled = not snapshot.busy,
                onChange = function(value)
                    local index = tonumber(value)
                    local modes = { "off", "malware-only", "malware-ads-trackers" }
                    if index and modes[index + 1] then
                        sendCmd("set_netshield", { value = modes[index + 1] })
                    end
                end,
            }),
        })
    )

    -- 3. Port Forwarding
    local pfOn = (snapshot.config.portForwarding == "on")
    local portChildren = {
        ui.row({ align = "center", gap = 8 }, {
            ui.glyph({
                name = "network",
                size = 18,
                color = pfOn and "primary" or "on_surface_variant",
            }),
            ui.column({ flexGrow = 1, gap = 2 }, {
                ui.label({
                    text = noctalia.tr("protection.port_forwarding"),
                    fontWeight = "bold",
                    fontSize = 13,
                }),
                ui.label({
                    text = noctalia.tr("protection.port_forwarding_desc"),
                    maxLines = 3,
                    fontSize = 11,
                    color = "on_surface_variant",
                }),
            }),
            ui.toggle({
                checked = pfOn,
                enabled = not snapshot.busy,
                onChange = function(checked)
                    local val = (checked == "true" or checked == true) and "on" or "off"
                    sendCmd("set_port_forwarding", { value = val })
                end,
            }),
        }),
    }

    if pfOn and snapshot.forwardedPort then
        table.insert(
            portChildren,
            ui.row({
                gap = 8,
                align = "center",
                padding = 8,
                radius = 6 * scale,
                border = borderColor,
                borderWidth = borderWidth,
                fill = "primary/0.15",
            }, {
                ui.label({
                    text = `Forwarded Inbound Port: {snapshot.forwardedPort}`,
                    fontWeight = "bold",
                    color = "primary",
                    fontSize = 11,
                    flexGrow = 1,
                }),
                ui.button({
                    fontSize = 12,
                    text = noctalia.tr("actions.copy_port"),
                    glyph = "copy",
                    controlSize = "sm",
                    onClick = function()
                        noctalia.copyToClipboard(tostring(snapshot.forwardedPort), "text/plain")
                        noctalia.notify(
                            noctalia.tr("title"),
                            `Port {snapshot.forwardedPort} copied to clipboard`
                        )
                    end,
                }),
            })
        )
    end

    table.insert(
        rows,
        ui.column({
            key = "protection-port-forwarding",
            padding = 8,
            radius = 8 * scale,
            border = borderColor,
            borderWidth = borderWidth,
            fill = "surface_container/0.45",
            gap = 6,
            align = "stretch",
        }, portChildren)
    )

    -- 4. Split Tunneling
    local stAvailable = (snapshot.splitTunneling and snapshot.splitTunneling.available == true)
    local stOn = (snapshot.splitTunneling and snapshot.splitTunneling.enabled == true)
    local splitChildren = {
        ui.row({ align = "center", gap = 8 }, {
            ui.glyph({
                name = "route",
                size = 18,
                color = stOn and "primary" or "on_surface_variant",
            }),
            ui.column({ flexGrow = 1, gap = 2 }, {
                ui.label({
                    text = noctalia.tr("protection.split_tunneling"),
                    fontWeight = "bold",
                    fontSize = 13,
                }),
                ui.label({
                    text = noctalia.tr("protection.split_tunneling_desc"),
                    maxLines = 3,
                    fontSize = 11,
                    color = "on_surface_variant",
                }),
            }),
            ui.toggle({
                checked = stOn,
                enabled = stAvailable and not ksOn,
                onChange = function()
                    sendCmd("toggle_split")
                end,
            }),
        }),
    }

    if ksOn then
        table.insert(
            splitChildren,
            ui.label({
                text = noctalia.tr("protection.split_tunneling_warning"),
                fontSize = 11,
                color = "on_surface_variant",
            })
        )
    end

    if not stAvailable then
        table.insert(
            splitChildren,
            ui.label({
                text = "Connect once with Proton VPN to initialize configuration.",
                fontSize = 11,
                color = "on_surface_variant",
            })
        )
    elseif stOn then
        local appRows = {}
        local apps = snapshot.splitTunneling.apps or {}
        for _, path in ipairs(apps) do
            local appName = path:match("([^/]+)$") or path
            table.insert(
                appRows,
                ui.row({
                    key = `split-{path}`,
                    align = "center",
                    paddingV = 4,
                    paddingH = 6,
                    radius = 6 * scale,
                    border = borderColor,
                    borderWidth = borderWidth,
                    fill = "surface_container/0.3",
                }, {
                    ui.glyph({ name = "app-window", size = 14, color = "on_surface_variant" }),
                    ui.label({ text = appName, fontSize = 11, flexGrow = 1, maxLines = 1 }),
                    ui.button({
                        glyph = "trash",
                        variant = "ghost",
                        controlSize = "sm",
                        onClick = function()
                            sendCmd("remove_split_app", { path = path })
                        end,
                    }),
                })
            )
        end

        if #appRows > 0 then
            table.insert(splitChildren, ui.column({ gap = 4, align = "stretch" }, appRows))
        else
            table.insert(
                splitChildren,
                ui.label({
                    text = "No apps excluded yet.",
                    fontSize = 11,
                    color = "on_surface_variant",
                })
            )
        end

        -- Add app candidates row
        local candidates = snapshot.splitTunneling.candidates or {}
        if #candidates > 0 then
            local candidateNames = {}
            for idx, c in ipairs(candidates) do
                if idx <= 30 then
                    table.insert(candidateNames, c.label or c.value)
                end
            end

            table.insert(
                splitChildren,
                ui.row({ gap = 6, align = "center" }, {
                    ui.select({
                        key = "split-app-select",
                        options = candidateNames,
                        placeholder = "Select app to exclude...",
                        flexGrow = 1,
                        controlSize = "sm",
                        onChange = function(val)
                            local idx = tonumber(val)
                            if idx and candidates[idx + 1] then
                                selectedAppToAdd = candidates[idx + 1].value
                            end
                        end,
                    }),
                    ui.button({
                        fontSize = 12,
                        text = "Add",
                        glyph = "plus",
                        controlSize = "sm",
                        enabled = selectedAppToAdd ~= "",
                        onClick = function()
                            if selectedAppToAdd ~= "" then
                                sendCmd("add_split_app", { path = selectedAppToAdd })
                                selectedAppToAdd = ""
                            end
                        end,
                    }),
                })
            )
        end
    end

    table.insert(
        rows,
        ui.column({
            key = "protection-split-tunneling",
            padding = 8,
            radius = 8 * scale,
            border = borderColor,
            borderWidth = borderWidth,
            fill = "surface_container/0.45",
            gap = 6,
            align = "stretch",
        }, splitChildren)
    )

    return ui.scroll({
        key = "protection-scroll",
        flexGrow = 1,
        gap = 8,
        align = "stretch",
    }, rows)
end

-- ── Tab: Account ──────────────────────────────────────────────────────────

local function renderAccountTab()
    local rows = {}

    local signedIn = (snapshot.signedIn == true)
    local username = snapshot.account and snapshot.account.username or ""
    local plan = snapshot.account and snapshot.account.plan or ""

    table.insert(
        rows,
        ui.column({
            padding = 12,
            radius = 10 * scale,
            border = borderColor,
            borderWidth = borderWidth,
            fill = "surface_container/0.45",
            gap = 8,
            align = "stretch",
        }, {
            ui.row({ align = "center", gap = 10 }, {
                ui.glyph({
                    name = signedIn and "user-check" or "user-x",
                    size = 28,
                    color = signedIn and "primary" or "error",
                }),
                ui.column({ flexGrow = 1, gap = 2 }, {
                    ui.label({
                        text = signedIn and (username ~= "" and username or "Proton User")
                            or noctalia.tr("account.not_signed_in"),
                        fontWeight = "bold",
                        fontSize = 14,
                    }),
                    ui.label({
                        text = signedIn
                                and (plan ~= "" and `{noctalia.tr("account.plan")}: {plan}` or "Account active")
                            or noctalia.tr("account.signin_hint"),
                        fontSize = 11,
                        color = "on_surface_variant",
                    }),
                }),
            }),
        })
    )

    if not signedIn then
        table.insert(
            rows,
            ui.column({
                gap = 10,
                padding = 12,
                align = "stretch",
                radius = 10 * scale,
                border = borderColor,
                borderWidth = borderWidth,
                fill = "surface_container/0.35",
            }, {
                ui.label({
                    text = "Sign in to Proton VPN",
                    fontSize = 11,
                    fontWeight = "bold",
                    color = "on_surface",
                }),
                ui.input({
                    key = "signin-username-input",
                    value = signinUserDraft,
                    placeholder = "Username or email",
                    controlSize = "sm",
                    onChange = function(v)
                        signinUserDraft = tostring(v or "")
                    end,
                }),
                ui.button({
                    fontSize = 12,
                    controlSize = "sm",
                    text = noctalia.tr("actions.signin"),
                    glyph = "login",
                    variant = "primary",
                    onClick = function()
                        sendCmd("signin", { username = signinUserDraft })
                    end,
                }),
                ui.label({
                    text = "Password and 2FA are entered in a terminal.",
                    maxLines = 2,
                    fontSize = 11,
                    color = "on_surface_variant",
                }),
            })
        )
    else
        table.insert(
            rows,
            ui.row({ gap = 8, align = "center" }, {
                ui.button({
                    fontSize = 12,
                    controlSize = "sm",
                    text = noctalia.tr("actions.signout"),
                    glyph = "logout",
                    flexGrow = 1,
                    onClick = function()
                        sendCmd("signout")
                    end,
                }),
                ui.button({
                    fontSize = 12,
                    controlSize = "sm",
                    text = "Refresh Status",
                    glyph = "refresh",
                    onClick = function()
                        sendCmd("refresh")
                    end,
                }),
            })
        )
    end

    -- Settings & Documentation Links
    table.insert(
        rows,
        ui.column({ gap = 6, padding = 10, align = "stretch" }, {
            ui.label({ text = "Information", fontWeight = "bold", fontSize = 11 }),
            ui.row({ gap = 6 }, {
                ui.label({
                    text = "Protocol:",
                    fontSize = 11,
                    color = "on_surface_variant",
                    width = 100,
                }),
                ui.label({ text = snapshot.protocol or "WireGuard", fontSize = 11, flexGrow = 1 }),
            }),
            ui.row({ gap = 6 }, {
                ui.label({
                    text = "Interface:",
                    fontSize = 11,
                    color = "on_surface_variant",
                    width = 100,
                }),
                ui.label({
                    text = snapshot.device ~= "" and snapshot.device or "proton0",
                    fontSize = 11,
                    flexGrow = 1,
                }),
            }),
        })
    )

    return ui.scroll({ key = "account-scroll", gap = 12, flexGrow = 1, align = "stretch" }, rows)
end

-- ── Main Render ───────────────────────────────────────────────────────────

render = function()
    updateTheme()
    local connected = (snapshot.connected == true)
    local connecting = (snapshot.connecting == true)

    -- Top Connection Card
    local connCardChildren = {
        ui.row({ align = "center", gap = 8 }, {
            ui.glyph({
                name = connected and "shield-check" or "shield-lock",
                size = 22,
                color = connected and "primary" or "on_surface_variant",
            }),
            ui.column({ flexGrow = 1, gap = 1 }, {
                ui.label({
                    text = connected
                            and (snapshot.server ~= "" and snapshot.server or noctalia.tr(
                                "status.connected"
                            ))
                        or (
                            connecting and noctalia.tr("status.connecting")
                            or (
                                snapshot.signedIn and noctalia.tr("status.disconnected")
                                or noctalia.tr("account.not_signed_in")
                            )
                        ),
                    fontWeight = "bold",
                    fontSize = 14,
                }),
                ui.label({
                    text = connected
                            and `{snapshot.city ~= "" and (snapshot.city .. ", ") or ""}{snapshot.country}  ·  {snapshot.ip}`
                        or (
                            connecting and "Establishing a secure tunnel"
                            or (
                                snapshot.signedIn and "No active tunnel"
                                or "Open Account to sign in"
                            )
                        ),
                    fontSize = 11,
                    color = "on_surface_variant",
                    maxLines = 1,
                }),
            }),
        }),
    }

    table.insert(
        connCardChildren,
        ui.button({
            fontSize = 12,
            text = connected and noctalia.tr("actions.disconnect")
                or (
                    snapshot.signedIn and noctalia.tr("actions.quick_connect")
                    or noctalia.tr("actions.signin")
                ),
            variant = connected and "default" or "primary",
            glyph = connected and "player-stop" or (snapshot.signedIn and "player-play" or "login"),
            controlSize = "sm",
            enabled = not snapshot.busy and not connecting,
            onClick = function()
                if connected then
                    sendCmd("disconnect")
                elseif snapshot.signedIn then
                    sendCmd("connect", { target = "fastest" })
                else
                    activeTab = "account"
                    render()
                end
            end,
        })
    )

    -- If connected: live bandwidth stats
    if connected and snapshot.traffic then
        local rx = formatSpeed(snapshot.traffic.rxRate or 0)
        local tx = formatSpeed(snapshot.traffic.txRate or 0)
        local totRx = formatBytes(snapshot.traffic.sessionRx or 0)
        local totTx = formatBytes(snapshot.traffic.sessionTx or 0)

        table.insert(
            connCardChildren,
            ui.row({ gap = 12, align = "center" }, {
                ui.column({ flexGrow = 1, gap = 2 }, {
                    ui.label({ text = `↓ {rx}`, fontSize = 11, fontWeight = "bold" }),
                    ui.label({
                        text = `{totRx} received`,
                        fontSize = 11,
                        color = "on_surface_variant",
                    }),
                }),
                ui.column({ flexGrow = 1, gap = 2 }, {
                    ui.label({ text = `↑ {tx}`, fontSize = 11, fontWeight = "bold" }),
                    ui.label({ text = `{totTx} sent`, fontSize = 11, color = "on_surface_variant" }),
                }),
            })
        )
    end

    local topCard = ui.column({
        padding = 8,
        radius = 12 * scale,
        border = borderColor,
        borderWidth = borderWidth,
        fill = connected and "primary/0.12" or "surface_container/0.4",
        gap = 8,
        align = "stretch",
    }, connCardChildren)

    -- Tab Navigation
    local tabNav = ui.row({ gap = 4, align = "center" }, {
        ui.button({
            fontSize = 12,
            text = noctalia.tr("tabs.connections"),
            controlSize = "sm",
            variant = (activeTab == "connections") and "primary" or "ghost",
            flexGrow = 1,
            onClick = function()
                activeTab = "connections"
                render()
            end,
        }),
        ui.button({
            fontSize = 12,
            text = noctalia.tr("tabs.protection"),
            controlSize = "sm",
            variant = (activeTab == "protection") and "primary" or "ghost",
            flexGrow = 1,
            onClick = function()
                activeTab = "protection"
                render()
            end,
        }),
        ui.button({
            fontSize = 12,
            text = noctalia.tr("tabs.account"),
            controlSize = "sm",
            variant = (activeTab == "account") and "primary" or "ghost",
            flexGrow = 1,
            onClick = function()
                activeTab = "account"
                render()
            end,
        }),
    })

    -- Tab Content
    local content
    if activeTab == "connections" then
        content = renderConnectionsTab()
    elseif activeTab == "protection" then
        content = renderProtectionTab()
    else
        content = renderAccountTab()
    end

    -- Main Panel Layout
    panel.render(ui.column({
        flexGrow = 1,
        padding = 8,
        gap = 8,
        align = "stretch",
    }, {
        -- Header
        ui.row({ align = "center", gap = 8 }, {
            ui.glyph({ name = "shield-lock-filled", size = 20, color = "primary" }),
            ui.label({
                text = noctalia.tr("title"),
                fontSize = 15,
                fontWeight = "bold",
                flexGrow = 1,
            }),
            ui.button({
                glyph = "refresh",
                controlSize = "sm",
                onClick = function()
                    sendCmd("refresh")
                end,
            }),
            ui.button({
                glyph = "x",
                controlSize = "sm",
                onClick = function()
                    noctalia.togglePanel("adam0/noctaproton-vpn:panel")
                end,
            }),
        }),
        topCard,
        tabNav,
        content,
    }))
end

noctalia.state.watch(STATE_KEY, function(value)
    if type(value) == "table" then
        snapshot = value
        render()
    end
end)

-- Account state and server list are fetched only when the panel opens (the service does not
-- poll the CLI while disconnected).
function onOpen()
    sendCmd("panel-open", { at = noctalia.nowMs() })
    render()
end

function onSearchChange(val)
    filterText = if type(val) == "string" then val else ""
    render()
end

render()
