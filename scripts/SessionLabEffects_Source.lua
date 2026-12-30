-- DMHub game assets provide the media. Only the choice and labels are local preferences.
local visualFX = {}
do
    local EVENT = "sessionlab.visual.v1"
    local PREFERENCES = "sessionlab_action_fx_v1"
    local DURATION = 3
    local seen, order = {}, {}
    visualFX.presets = {
        {id = "fire", label = "\208\158\208\179\208\190\208\189\209\140", asset = "fire-radius.webm"},
        {id = "healing", label = "\208\155\208\181\209\135\208\181\208\189\208\184\208\181", asset = "cure-wounds.webm"},
        {id = "radiant", label = "\208\152\208\183\208\187\209\131\209\135\208\181\208\189\208\184\208\181", asset = "magic-effect.webm", color = "#ffe09c"},
        {id = "poison", label = "\208\175\208\180", asset = "magic-effect.webm", color = "#96ee6a"},
        {id = "magic", label = "\208\156\208\176\208\179\208\184\209\143", asset = "magic-effect.webm"},
    }
    local presets = {}
    for _, preset in ipairs(visualFX.presets) do presets[preset.id] = preset end
    local FIRE = presets.fire.asset
    local automatic = {
        ["fire"] = "fire", ["\208\190\208\179\208\190\208\189\209\140"] = "fire", ["fireball"] = "fire", ["\208\190\208\179\208\189\208\181\208\189\208\189\209\139\208\185 \209\136\208\176\209\128"] = "fire",
        ["healing"] = "healing", ["heal"] = "healing", ["\208\187\208\181\209\135\208\181\208\189\208\184\208\181"] = "healing", ["\208\184\209\129\209\134\208\181\208\187\208\181\208\189\208\184\208\181"] = "healing",
        ["healing word"] = "healing", ["\208\187\208\181\209\135\208\176\209\137\208\181\208\181 \209\129\208\187\208\190\208\178\208\190"] = "healing",
        ["cure wounds"] = "healing", ["\208\187\208\181\209\135\208\181\208\189\208\184\208\181 \209\128\208\176\208\189"] = "healing",
        ["lay on hands"] = "healing", ["\208\189\208\176\208\187\208\190\208\182\208\181\208\189\208\184\208\181 \209\128\209\131\208\186"] = "healing", ["\208\178\208\190\208\183\208\187\208\190\208\182\208\181\208\189\208\184\208\181 \209\128\209\131\208\186"] = "healing",
        ["radiant"] = "radiant", ["\208\184\208\183\208\187\209\131\209\135\208\181\208\189\208\184\208\181"] = "radiant", ["divine smite"] = "radiant",
        ["\208\177\208\190\208\182\208\181\209\129\209\130\208\178\208\181\208\189\208\189\208\176\209\143 \208\186\208\176\209\128\208\176"] = "radiant", ["\208\177\208\190\208\182\208\181\209\129\209\130\208\178\208\181\208\189\208\189\209\139\208\181 \208\186\208\176\209\128\209\139"] = "radiant",
        ["poison"] = "poison", ["\209\143\208\180"] = "poison", ["poison spray"] = "poison",
        ["\208\177\209\128\209\139\208\183\208\179\208\184 \209\143\208\180\208\176"] = "poison", ["\209\143\208\180\208\190\208\178\208\184\209\130\209\139\208\181 \208\177\209\128\209\139\208\183\208\179\208\184"] = "poison",
    }

    local function normalized(value)
        return tostring(value or ""):lower():gsub("\208([\144-\175])", function(byte)
            local code = byte:byte()
            if code < 160 then return string.char(208, code + 32) end
            return string.char(209, code - 32)
        end):gsub("\208\129", "\209\145"):match("^%s*(.-)%s*$")
    end

    function visualFX.assetId(value)
        if type(value) ~= "string" or #value > 50 then return nil end
        value = value:match("^%s*(.-)%s*$")
        if #value == 32 and value:match("^%x+$") then return value end
        if #value == 36 and value:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x+$")
                and #value:match("%x+$") == 12 then return value end
    end

    local function videoAsset(asset)
        return visualFX.assetId(asset) or (type(asset) == "string" and asset:match("^[%w_. /%-]+$")
            and not asset:find("..", 1, true) and asset:sub(1, 1) ~= "/"
            and (asset:lower():match("%.webm$") or asset:lower():match("%.mp4$")) and asset)
    end

    local function preferences(scope)
        local all = dmhub.GetSettingValue(PREFERENCES)
        if type(all) ~= "table" then all = {} end
        local own = all[scope]
        if type(own) ~= "table" then own = {} end
        return {
            choices = type(own.choices) == "table" and own.choices or {},
            library = type(own.library) == "table" and own.library or {},
        }, all
    end

    local function copy(values)
        local result = {}
        for key, value in pairs(values) do result[key] = value end
        return result
    end

    function visualFX.library(scope)
        return preferences(scope).library
    end

    function visualFX.choice(scope, actionId)
        if not scope or not actionId then return nil end
        return preferences(scope).choices[actionId]
    end

    function visualFX.save(scope, actionId, choice, clip, title)
        local own, all = preferences(scope)
        if actionId then
            own.choices = copy(own.choices)
            own.choices[actionId] = choice
        end
        if clip then
            own.library = copy(own.library)
            own.library[clip] = title
        end
        all = copy(all)
        all[scope] = own
        dmhub.SetSettingValue(PREFERENCES, all)
    end

    function visualFX.choiceLabel(choice, library)
        if choice == "none" then return "\208\145\208\181\208\183 \208\176\208\189\208\184\208\188\208\176\209\134\208\184\208\184" end
        if presets[choice] then return presets[choice].label end
        if choice then return library[choice] or choice end
        return "\208\159\208\190 \208\189\208\176\209\129\209\130\209\128\208\190\208\185\208\186\208\181 \208\187\208\184\209\129\209\130\208\176"
    end

    local function destroy(panel)
        if panel and panel.valid then panel:DestroySelf() end
    end

    local function cleanupLater(panel)
        dmhub.Schedule(DURATION, function() destroy(panel) end)
    end

    local function videoPanel(token, asset, key, color)
        local host = token.sheet
        if not host or not host.valid then return false end
        -- All targets of one cast reuse the same playback key.
        local panel = gui.Panel{
            width = 180, height = 180, halign = "center", valign = "center",
            floating = true, interactable = false, bgcolor = color or "white",
            bgimage = asset .. "###" .. key,
            videoFinished = function(element) destroy(element) end,
        }
        host:AddChild(panel)
        cleanupLater(panel)
        return true
    end

    local function registeredEffects(asset)
        local lookup = rawget(_G, "GetTokenEffects")
        if type(lookup) ~= "function" then return nil end
        local ok, effects = pcall(lookup, asset)
        if ok and type(effects) == "table" then return effects end
    end

    local function customEffect(token, asset, key)
        local video = videoAsset(asset)
        if video then return videoPanel(token, video, key) end
        local effects = registeredEffects(asset)
        local play = token.sheet and token.sheet.data and token.sheet.data.PlayEffect
        if effects and #effects > 0 and type(play) == "function" then
            local panels = play(asset, false)
            for _, panel in ipairs(panels or {}) do cleanupLater(panel) end
            return true
        end
        return false
    end

    function visualFX.receive(message)
        if rawget(_G, RUNTIME) ~= state or type(message) ~= "table" or message.v ~= 1
                or message.game ~= tostring(dmhub.gameid or "")
                or type(message.key) ~= "string" or #message.key > 160
                or type(message.tokens) ~= "table" then return end
        if message.mode ~= "fire" and message.mode ~= "custom" then return end
        local asset = message.mode == "fire" and FIRE or message.asset
        if type(asset) ~= "string" or asset == "" or #asset > 120 then return end
        local preset = presets[message.preset]
        if seen[message.key] then return end
        seen[message.key] = true
        order[#order + 1] = message.key
        if #order > 128 then seen[table.remove(order, 1)] = nil end
        local painted, failed, used = 0, false, {}
        for index, tokenId in ipairs(message.tokens) do
            if index > 50 then break end
            if type(tokenId) == "string" and #tokenId <= 200 and not used[tokenId] then
                used[tokenId] = true
                local token = dmhub.GetTokenById(tokenId)
                if token and token.valid and token.onBoard ~= false and token.canSee ~= false
                        and (not message.map or not token.mapid or token.mapid == message.map) then
                    local ok, result = pcall(function()
                        if preset and preset.asset == asset then
                            return videoPanel(token, asset, message.key, preset.color)
                        end
                        return customEffect(token, asset, message.key)
                    end)
                    if ok and result then painted = painted + 1
                    elseif not ok then
                        failed = true
                        report("\208\157\208\181 \209\131\208\180\208\176\208\187\208\190\209\129\209\140 \208\191\208\190\208\186\208\176\208\183\208\176\209\130\209\140 \208\178\208\184\208\183\209\131\208\176\208\187\209\140\208\189\209\139\208\185 \209\141\209\132\209\132\208\181\208\186\209\130: " .. safeText(result))
                    else failed = true end
                end
            end
        end
        if painted == 0 and failed then
            report("\208\146\208\184\208\183\209\131\208\176\208\187\209\140\208\189\209\139\208\185 \209\141\209\132\209\132\208\181\208\186\209\130 \208\189\208\181\208\180\208\190\209\129\209\130\209\131\208\191\208\181\208\189: " .. safeText(asset))
        end
    end

    local function send(mode, asset, tokens, map, preset)
        if #tokens == 0 then return end
        local message = {v = 1, key = "slfx-" .. dmhub.GenerateGuid(),
            game = tostring(dmhub.gameid or ""), mode = mode, asset = asset, tokens = tokens, map = map,
            preset = preset}
        visualFX.receive(message)
        if type(dmhub.BroadcastRemoteEvent) == "function" then
            -- sessionid is a sequence stream, not a recipient ID (PeerToPeerManager).
            local stream = "SessionLabFX|" .. message.game .. "|" .. tostring(dmhub.userid or "local")
            local ok, err = pcall(dmhub.BroadcastRemoteEvent, EVENT, stream, message)
            if not ok then report("\208\157\208\181 \209\131\208\180\208\176\208\187\208\190\209\129\209\140 \208\191\208\181\209\128\208\181\208\180\208\176\209\130\209\140 \209\141\209\132\209\132\208\181\208\186\209\130 \209\131\209\135\208\176\209\129\209\130\208\189\208\184\208\186\208\176\208\188: " .. safeText(err)) end
        else
            report("\208\146 \209\141\209\130\208\190\208\185 \208\178\208\181\209\128\209\129\208\184\208\184 DMHub \209\141\209\132\209\132\208\181\208\186\209\130 \208\180\208\190\209\129\209\130\209\131\208\191\208\181\208\189 \209\130\208\190\208\187\209\140\208\186\208\190 \208\189\208\176 \209\130\208\181\208\186\209\131\209\137\208\181\208\188 \208\186\208\187\208\184\208\181\208\189\209\130\208\181.")
        end
    end

    local function effectFor(targeting, radiant)
        local action = targeting.action
        local rules = targeting.rules or {}
        local choice = targeting.menu and action.id and visualFX.choice(targeting.menu.context, id(action.id))
        if choice == "none" then return nil end
        if presets[choice] then return presets[choice] end
        local clip = visualFX.assetId(choice)
        if clip then return {asset = clip} end
        local effect = rules.effect or "auto"
        if effect == "auto" then
            local key = radiant and "radiant" or automatic[normalized(action.damage_type)]
                or automatic[normalized(action.name)]
            return presets[key]
        end
        if presets[effect] then return presets[effect] end
        if effect == "custom" and type(rules.effect_asset) == "string" and rules.effect_asset ~= "" then
            if rules.effect_asset == "Fire Loop sim 3" or rules.effect_asset == FIRE then return presets.fire end
            return {asset = rules.effect_asset}
        end
    end

    local function affectsTarget(summary, payload)
        local outcomes = summary and summary.parts or {}
        if #outcomes == 0 then return true end
        local parts = payload.parts or {payload}
        for index, outcome in ipairs(outcomes) do
            if outcome.hit ~= false then
                if outcome.save_outcome ~= "success" then return true end
                local save = parts[index] and parts[index].save
                if save and (tonumber(save.success_damage) or 0) > 0 then return true end
            end
        end
        return false
    end

    local function playArea(shape, effect)
        local video = videoAsset(effect.asset)
        if not video then
            for _, candidate in ipairs(registeredEffects(effect.asset) or {}) do
                video = videoAsset(candidate.video)
                if video then break end
            end
        end
        if not video then
            report("\208\148\208\187\209\143 \209\141\209\132\209\132\208\181\208\186\209\130\208\176 \208\191\208\190 \208\190\208\177\208\187\208\176\209\129\209\130\208\184 \208\178\209\139\208\177\208\181\209\128\208\184\209\130\208\181 \208\178\208\184\208\180\208\181\208\190 WebM \208\184\208\187\208\184 \208\178\209\129\209\130\209\128\208\190\208\181\208\189\208\189\209\131\209\142 \208\176\208\189\208\184\208\188\208\176\209\134\208\184\209\142.")
            return
        end
        if visualFX.assetId(video) then
            -- Unlike GUI images, native shape markers expect a filename or URL.
            -- Resolve the game asset as DMHub's OpenImageAssetURL does.
            local rawId = type(dmhub.GetRawImageId) == "function" and dmhub.GetRawImageId(video)
            if type(rawId) ~= "string" or #rawId ~= 24 or not rawId:match("^[%w+/]+==$") then
                report("\208\146\208\184\208\180\208\181\208\190 \208\190\208\177\208\187\208\176\209\129\209\130\208\184 \208\191\208\190\208\186\208\176 \208\189\208\181\208\180\208\190\209\129\209\130\209\131\208\191\208\189\208\190 \208\178 \209\128\208\181\209\129\209\131\209\128\209\129\208\176\209\133 \209\141\209\130\208\190\208\185 \208\184\208\179\209\128\209\139 DMHub.")
                return
            end
            local key = rawId:gsub("/", "-"):gsub("%+", "_"):gsub("=", "~")
            video = "https://storage.googleapis.com/dmhub_images/" .. key
        end
        -- Mark broadcasts the resolved shape and its video using DMHub's native marker transport.
        local playback = video .. "###slfx-" .. dmhub.GenerateGuid()
        local marker = shape:Mark{video = playback, color = effect.color or "white", showLocs = true}
        if marker then dmhub.Schedule(DURATION, function() marker:Destroy() end) end
    end

    function visualFX.animate(targeting, rows, payload, shape)
        if targeting.area then
            local effect = effectFor(targeting, false)
            if shape and effect then playArea(shape, effect) end
            return
        end
        payload = payload or {}
        local summaries, groups = {}, {}
        for _, summary in ipairs(payload.token_targets or {}) do summaries[tostring(summary.id)] = summary end
        for _, row in ipairs(rows) do
            local summary = payload.token_target or summaries[tostring(row.id)]
            if type(row.token) == "string" and affectsTarget(summary, payload) then
                local effect = effectFor(targeting, summary and summary.visual_radiant == true)
                if effect then
                    local key = effect.id or effect.asset
                    local group = groups[key] or {effect = effect, tokens = {}}
                    group.tokens[#group.tokens + 1] = row.token
                    groups[key] = group
                end
            end
        end
        for _, group in pairs(groups) do
            local effect = group.effect
            send(effect.id == "fire" and "fire" or "custom", effect.asset, group.tokens,
                targeting.menu and targeting.menu.map, effect.id)
        end
    end

    function visualFX.test(args)
        local requested = tostring(args or ""):match("^%s*(.-)%s*$")
        local token = dmhub.tokenHovered
        if not controlled(token) then
            token = nil
            for _, candidate in ipairs(dmhub.selectedTokens or {}) do
                if controlled(candidate) then token = candidate break end
            end
        end
        if not token then report("\208\146\209\139\208\180\208\181\208\187\208\184\209\130\208\181 \209\129\208\178\208\190\208\185 \209\130\208\190\208\186\208\181\208\189 \208\184 \208\178\208\178\208\181\208\180\208\184\209\130\208\181 /slfx fire.") return end
        local mode = (requested == "" or requested == "fire") and "fire" or "custom"
        send(mode, requested, {token.charid}, token.mapid)
    end

    function visualFX.register()
        if type(dmhub.RegisterSetting) == "function" then
            dmhub.RegisterSetting{id = PREFERENCES, storage = "pergamepreference", default = {}}
        end
        if type(dmhub.RegisterRemoteEvent) ~= "function" then return end
        local ok, err = pcall(dmhub.RegisterRemoteEvent, EVENT, visualFX.receive)
        if not ok then report("\208\157\208\181 \209\131\208\180\208\176\208\187\208\190\209\129\209\140 \208\191\208\190\208\180\208\186\208\187\209\142\209\135\208\184\209\130\209\140 \208\190\208\177\209\137\208\184\208\181 \208\178\208\184\208\183\209\131\208\176\208\187\209\140\208\189\209\139\208\181 \209\141\209\132\209\132\208\181\208\186\209\130\209\139: " .. safeText(err)) end
    end
end

