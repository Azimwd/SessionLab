-- Inlined into each installable Main.lua. All four mods share one local preference.
local connection = rawget(_G, "SessionLabConnectionV1")
if not connection then
    local setting = "sessionlab_personal_connection_v1"
    local endpoint = "/api/integrations/dmhub/sheets/"
    local listeners = {}
    local window
    connection = {}
    rawset(_G, "SessionLabConnectionV1", connection)

    if type(dmhub.RegisterSetting) == "function" then
        pcall(dmhub.RegisterSetting, {id = setting, storage = "pergamepreference", default = {}})
    end

    function connection.scope(url)
        local game, user = dmhub.gameid, dmhub.userid
        if type(game) == "string" and game ~= "" and type(user) == "string" and user ~= "" then
            return url .. "|" .. game .. "|" .. user
        end
    end

    local function validKey(key)
        return type(key) == "string" and #key >= 24 and #key <= 128
            and key:match("^[A-Za-z0-9_%-]+$") and not key:find("^PASTE_")
    end

    function connection.get(url, fallback)
        local scope = connection.scope(url)
        local saved = scope and type(dmhub.GetSettingValue) == "function" and dmhub.GetSettingValue(setting)
        local key = type(saved) == "table" and saved[scope]
        if validKey(key) then return key end
        if validKey(fallback) then return fallback end
    end

    function connection.onChange(name, url, callback)
        listeners[name] = {url = url, callback = callback}
    end

    function connection.open(url)
        local scope = connection.scope(url)
        local gameHudType = rawget(_G, "GameHud")
        local hud = rawget(_G, "gamehud") or (gameHudType and gameHudType.instance)
        local host = hud and hud.dialogWorldPanel
        if not scope or not host or host.valid == false or not gui or not gui.Input then return end
        if window and window.scope == scope and window.panel.valid then return end
        if window and window.panel.valid then window.panel:DestroySelf() end
        local width = 360
        local input = gui.Input{width = width, height = 32, halign = "center", text = "",
            placeholderText = "\208\155\208\184\209\135\208\189\209\139\208\185 \208\186\208\187\209\142\209\135 SessionLab", fontSize = 13, color = "#f5ecff",
            bgimage = "panels/square.png", bgcolor = "#262a3a", swallowPress = true}
        local function label(text, size)
            return gui.Label{text = text, width = width, height = "auto", fontSize = size,
                halign = "center", textWrap = true, color = "#f5ecff", interactable = false}
        end
        local status = label(connection.get(url) and "\208\154\208\187\209\142\209\135 \209\131\208\182\208\181 \209\129\208\190\209\133\209\128\208\176\208\189\209\145\208\189. \208\156\208\190\208\182\208\189\208\190 \208\178\208\178\208\181\209\129\209\130\208\184 \208\189\208\190\208\178\209\139\208\185." or "", 13)
        local panel, busy
        local function current()
            return window and window.panel == panel and panel.valid and connection.scope(url) == scope
        end
        local function close()
            if panel and panel.valid then
                input.text = ""
                panel:DestroySelf()
            end
        end
        local function save()
            if busy or not current() then return end
            local key = tostring(input.text or ""):match("^%s*(.-)%s*$")
            if not validKey(key) then
                status.text = "\208\146\209\129\209\130\208\176\208\178\209\140\209\130\208\181 \208\187\208\184\209\135\208\189\209\139\208\185 \208\186\208\187\209\142\209\135 \208\187\208\184\209\129\209\130\208\176 \208\184\208\183 \208\191\209\128\208\190\209\132\208\184\208\187\209\143 SessionLab."
                return
            end
            input.text = ""
            busy = true
            status.text = "\208\159\209\128\208\190\208\178\208\181\209\128\209\143\209\142 \208\186\208\187\209\142\209\135\226\128\166"
            local function fail(message)
                if not busy or not current() then return end
                busy = false
                status.text = message
            end
            local function success(raw)
                if not busy or not current() then return end
                local ok, response = pcall(function()
                    return type(raw) == "table" and raw or dmhub.FromJson(raw)
                end)
                if not ok or type(response) ~= "table" or type(response.data) ~= "table"
                    or type(response.data.characters) ~= "table" then
                    fail("\208\154\208\187\209\142\209\135 \208\189\208\181 \208\191\209\128\208\184\208\189\209\143\209\130. \208\159\209\128\208\190\208\178\208\181\209\128\209\140\209\130\208\181 \208\187\208\184\209\135\208\189\209\139\208\185 \208\186\208\187\209\142\209\135 \208\184 \208\186\208\176\208\188\208\191\208\176\208\189\208\184\209\142.")
                    return
                end
                local previous = connection.get(url)
                local saved = dmhub.GetSettingValue(setting)
                local keys = {}
                if type(saved) == "table" then
                    for name, value in pairs(saved) do keys[name] = value end
                end
                keys[scope] = key
                local written = pcall(dmhub.SetSettingValue, setting, keys)
                if not written or connection.get(url) ~= key then
                    fail("DMHub \208\189\208\181 \209\129\208\190\209\133\209\128\208\176\208\189\208\184\208\187 \208\186\208\187\209\142\209\135. \208\159\208\190\208\178\209\130\208\190\209\128\208\184\209\130\208\181 \208\191\208\190\208\180\208\186\208\187\209\142\209\135\208\181\208\189\208\184\208\181.")
                    return
                end
                busy = false
                status.text = "\208\159\208\190\208\180\208\186\208\187\209\142\209\135\208\181\208\189\208\190. \208\155\208\184\209\135\208\189\209\139\208\185 \208\186\208\187\209\142\209\135 \209\129\208\190\209\133\209\128\208\176\208\189\209\145\208\189 \208\180\208\187\209\143 \208\178\209\129\208\181\209\133 \208\188\208\190\208\180\208\190\208\178 SessionLab."
                if previous ~= key then
                    for _, listener in pairs(listeners) do
                        if listener.url == url then pcall(listener.callback) end
                    end
                end
            end
            local function failure()
                fail("\208\154\208\187\209\142\209\135 \208\189\208\181 \208\191\209\128\208\184\208\189\209\143\209\130 \208\184\208\187\208\184 SessionLab \208\189\208\181\208\180\208\190\209\129\209\130\209\131\208\191\208\181\208\189. \208\159\208\190\208\191\209\128\208\190\208\177\209\131\208\185\209\130\208\181 \208\181\209\137\209\145 \209\128\208\176\208\183.")
            end
            local ok = pcall(function()
                net.Get{url = url .. endpoint, headers = {Authorization = "Bearer " .. key, Accept = "application/json"},
                    success = success, error = failure, failure = failure}
            end)
            if not ok then failure() end
            dmhub.Schedule(15, function() fail("SessionLab \208\189\208\181 \208\190\209\130\208\178\208\181\209\130\208\184\208\187 \208\178\208\190\208\178\209\128\208\181\208\188\209\143.") end)
        end
        local function button(text, press, color)
            return gui.Button{text = text, width = width, height = 30, halign = "center",
                color = "#f5ecff", bgcolor = color, bgimage = "panels/square.png",
                cornerRadius = 5, swallowPress = true, press = press}
        end
        panel = gui.Panel{
            width = width + 20, height = "auto", flow = "vertical", halign = "center", valign = "center",
            floating = true, swallowPress = true, captureEscape = true, escape = close,
            bgimage = "panels/square.png", bgcolor = "#17192b", cornerRadius = 9, vpad = 6,
            thinkTime = 0.5, think = function() if not current() then close() end end,
            destroy = function() if window and window.panel == panel then window = nil end end,
            children = {label("\208\159\208\190\208\180\208\186\208\187\209\142\209\135\208\181\208\189\208\184\208\181 SessionLab", 16),
                label("\208\161\208\186\208\190\208\191\208\184\209\128\209\131\208\185\209\130\208\181 \208\186\208\187\209\142\209\135 \208\184\208\183 \194\171\208\156\208\190\208\185 \208\191\209\128\208\190\209\132\208\184\208\187\209\140 \226\134\146 \208\156\208\190\208\185 \208\187\208\184\209\129\209\130 \208\178 DMHub\194\187 \208\178\209\139\208\177\209\128\208\176\208\189\208\189\208\190\208\185 \208\186\208\176\208\188\208\191\208\176\208\189\208\184\208\184.", 13),
                input, status, button("\208\159\208\190\208\180\208\186\208\187\209\142\209\135\208\184\209\130\209\140", save, "#514479"), button("\208\151\208\176\208\186\209\128\209\139\209\130\209\140", close, "#262a3a")},
        }
        window = {panel = panel, scope = scope}
        host:AddChild(panel)
    end

    local function open()
        connection.open(URL)
    end
    if type(Commands.RegisterMacro) == "function" then
        Commands.RegisterMacro{name = "slconnect", summary = "Open the SessionLab personal connection dialog", command = open}
    else
        Commands.slconnect = open
    end
end

