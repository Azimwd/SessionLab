local function openEffectEditor(menu, action, back)
    if not active(menu) or not tokenStillControlled(menu) then return end
    local scope, actionId = menu.context, id(action.id)
    local page, uploading, draw
    local function current()
        return active(menu) and menu.page == page and tokenStillControlled(menu)
    end

    local function upload()
        if not current() or uploading then return end
        local uploadAsset = assets and assets.UploadImageAsset
        if type(uploadAsset) ~= "function" or type(dmhub.OpenFileDialog) ~= "function" then
            draw("\208\146 \209\141\209\130\208\190\208\185 \208\178\208\181\209\128\209\129\208\184\208\184 DMHub \208\183\208\176\208\179\209\128\209\131\208\183\208\186\208\176 \208\178\208\184\208\180\208\181\208\190 \208\189\208\181\208\180\208\190\209\129\209\130\209\131\208\191\208\189\208\176.")
            return
        end
        dmhub.OpenFileDialog{
            id = "SessionLabActionAnimation", extensions = {"webm"},
            prompt = "\208\146\209\139\208\177\208\181\209\128\208\184\209\130\208\181 \208\176\208\189\208\184\208\188\208\176\209\134\208\184\209\142 WebM",
            open = function(path)
                if not current() or uploading then return end
                if type(path) ~= "string" or not path:lower():match("%.webm$") then
                    draw("\208\146\209\139\208\177\208\181\209\128\208\184\209\130\208\181 \209\132\208\176\208\185\208\187 WebM.")
                    return
                end
                local name = safeText(path:match("[^/\\]+$") or "WebM")
                local finished = false
                uploading = true
                draw("\208\151\208\176\208\179\209\128\209\131\208\183\208\186\208\176 \208\178\208\184\208\180\208\181\208\190 \208\178 DMHub\226\128\166")
                local uploadPage = page
                local function stillEditing()
                    return page == uploadPage and current()
                end
                local function fail(message)
                    if finished then return end
                    finished, uploading = true, false
                    if stillEditing() then draw("DMHub \208\189\208\181 \208\183\208\176\208\179\209\128\209\131\208\183\208\184\208\187 \208\178\208\184\208\180\208\181\208\190. " .. safeText(message)) end
                end
                local ok, err = pcall(uploadAsset, {
                    path = path, description = name, error = fail,
                    upload = function(value)
                        if finished then return end
                        local clip = visualFX.assetId(value)
                        if not clip then fail("DMHub \208\189\208\181 \208\178\208\181\209\128\208\189\209\131\208\187 ID \208\178\208\184\208\180\208\181\208\190.") return end
                        finished, uploading = true, false
                        if context() ~= scope or rawget(_G, RUNTIME) ~= state then return end
                        if stillEditing() then
                            visualFX.save(scope, actionId, clip, clip, name)
                            draw("\208\146\208\184\208\180\208\181\208\190 \208\189\208\176\208\183\208\189\208\176\209\135\208\181\208\189\208\190.")
                        else
                            visualFX.save(scope, nil, nil, clip, name)
                        end
                    end,
                })
                if not ok then fail(err) end
            end,
        }
    end

    draw = function(message)
        local clips = visualFX.library(scope)
        local choice = visualFX.choice(scope, actionId)
        local selectedClip = visualFX.assetId(choice)
        local function option(caption, value)
            return button((choice == value and "\226\156\147 " or "") .. caption, WIDTH - 40, function()
                if current() and not uploading then
                    visualFX.save(scope, actionId, value)
                    draw("\208\144\208\189\208\184\208\188\208\176\209\134\208\184\209\143 \209\129\208\190\209\133\209\128\208\176\208\189\208\181\208\189\208\176.")
                end
            end)
        end
        local options = {option("\208\159\208\190 \208\189\208\176\209\129\209\130\209\128\208\190\208\185\208\186\208\181 \208\187\208\184\209\129\209\130\208\176", nil), option("\208\145\208\181\208\183 \208\176\208\189\208\184\208\188\208\176\209\134\208\184\208\184", "none")}
        for _, preset in ipairs(visualFX.presets) do
            options[#options + 1] = option(preset.label, preset.id)
        end
        local keys = {}
        for clip in pairs(clips) do keys[#keys + 1] = clip end
        table.sort(keys, function(a, b)
            if clips[a] == clips[b] then return a < b end
            return clips[a] < clips[b]
        end)
        for _, clip in ipairs(keys) do options[#options + 1] = option(safeText(clips[clip]), clip) end
        local input = gui.Input{
            width = WIDTH - 20, height = 28, halign = "center", fontSize = 13,
            text = "", placeholderText = "ID \208\178\208\184\208\180\208\181\208\190 \208\184\208\183 \209\141\209\130\208\190\208\185 \208\184\208\179\209\128\209\139 DMHub",
        }
        local content = {
            label(actionDetails(action), 12, "#bfb2f4"),
            label("\208\161\208\181\208\185\209\135\208\176\209\129: " .. safeText(visualFX.choiceLabel(choice, clips)), 13, "#f5ecff"),
            menuRows(options, 155),
            button("\208\151\208\176\208\179\209\128\209\131\208\183\208\184\209\130\209\140 WebM \208\184 \208\189\208\176\208\183\208\189\208\176\209\135\208\184\209\130\209\140", WIDTH - 20, upload, "#514479"),
            input,
            button("\208\157\208\176\208\183\208\189\208\176\209\135\208\184\209\130\209\140 \208\191\208\190 ID", WIDTH - 20, function()
                if not current() or uploading then return end
                local clip = visualFX.assetId(input.text)
                if not clip then draw("\208\146\208\178\208\181\208\180\208\184\209\130\208\181 ID \209\131\208\182\208\181 \208\183\208\176\208\179\209\128\209\131\208\182\208\181\208\189\208\189\208\190\208\179\208\190 \208\178 \208\184\208\179\209\128\209\131 \208\178\208\184\208\180\208\181\208\190.") return end
                visualFX.save(scope, actionId, clip, clip, clips[clip] or clip)
                draw("\208\146\208\184\208\180\208\181\208\190 \208\189\208\176\208\183\208\189\208\176\209\135\208\181\208\189\208\190.")
            end),
            button("\208\157\208\176\208\183\208\176\208\180", WIDTH - 20, back),
        }
        if selectedClip then
            table.insert(content, #content, button("\208\161\208\186\208\190\208\191\208\184\209\128\208\190\208\178\208\176\209\130\209\140 ID \208\178\208\184\208\180\208\181\208\190", WIDTH - 20, function()
                if not current() then return end
                if type(dmhub.CopyToClipboard) == "function" then
                    dmhub.CopyToClipboard(selectedClip)
                    draw("ID \208\178\208\184\208\180\208\181\208\190 \209\129\208\186\208\190\208\191\208\184\209\128\208\190\208\178\208\176\208\189.")
                else
                    input.text = selectedClip
                end
            end))
        end
        if message then table.insert(content, 3, label(message, 12, "#f5c592")) end
        show(menu, safeText(action.name), content)
        page = menu.page
    end
    draw()
end

local function openEffectActions(menu, actions, back)
    if not active(menu) or not tokenStillControlled(menu) then return end
    local clips, rows = visualFX.library(menu.context), {}
    for _, action in ipairs(actions) do
        local choice = visualFX.choice(menu.context, id(action.id))
        rows[#rows + 1] = button(
            safeText(action.name) .. " \194\183 " .. safeText(visualFX.choiceLabel(choice, clips)),
            WIDTH - 40,
            function()
                openEffectEditor(menu, action, function() openEffectActions(menu, actions, back) end)
            end
        )
    end
    show(menu, "\208\144\208\189\208\184\208\188\208\176\209\134\208\184\208\184 \208\180\208\181\208\185\209\129\209\130\208\178\208\184\208\185", {
        menuRows(rows, 248), button("\208\157\208\176\208\183\208\176\208\180", WIDTH - 20, back),
    })
end

