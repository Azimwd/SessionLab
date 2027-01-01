-- Shared native settings pages. Included after the token HUD and action helpers.
local TOOLS = "/api/integrations/dmhub/session-tools/"
local MOD_PROTOCOL = 2
local toolsPage, favoritePage, conditionPage, historyPage, encounterPage

local function toolInput(text, placeholder, changed)
    return gui.Input{width = WIDTH - 30, height = 30, halign = "center", fontSize = 13,
        text = text, placeholderText = placeholder,
        change = function(element) changed(element.text) end, edit = function(element) changed(element.text) end}
end

local function toolsQuery(menu)
    local binding = sheetBinding(menu)
    local sheet = type(binding) == "table" and id(binding.sheet)
    local path = TOOLS .. "?protocol=" .. MOD_PROTOCOL
    if sheet then path = path .. "&character=" .. sheet end
    if type(dmhub.gameid) == "string" then path = path .. "&game=" .. dmhub.gameid .. "&token=" .. menu.token end
    return path, sheet
end

local function toolLoad(menu, callback)
    show(menu, "Загружаю инструменты…", {})
    local page = menu.page
    local path, sheet = toolsQuery(menu)
    local function current() return active(menu) and menu.page == page and tokenStillControlled(menu) end
    request(path, nil, nil, function(data) if current() then callback(data, sheet) end end,
        function(message)
            if current() then show(menu, message, {
                button("Повторить загрузку", WIDTH - 20, function() toolLoad(menu, callback) end),
                button("Настроить подключение", WIDTH - 20, function() connection.open(URL) end),
                button("Назад", WIDTH - 20, function() settingsPage(menu) end),
            }) end
        end)
end

local function toolSend(menu, body, reload)
    if not active(menu) or menu.toolSending then return end
    menu.toolSending = true
    local key = "sl-tools-" .. dmhub.GenerateGuid()
    local scope, binding = menu.context, bindingKey(menu)
    local function send()
        show(menu, "Сохраняю…", {})
        request(TOOLS, body, key, function()
            menu.toolSending = false
            if active(menu) and context() == scope and bindingKey(menu) == binding then refreshVitals() reload() end
        end, function(message)
            menu.toolSending = false
            if not active(menu) then return end
            show(menu, message .. " Проверьте состояние перед новым действием.", {
                button("Повторить тот же запрос", WIDTH - 20, function() menu.toolSending = true send() end),
                button("Проверить состояние", WIDTH - 20, reload),
            })
        end)
    end
    send()
end

local function hudAppearance(menu)
    local hud = hudState()
    local preview
    local rows = {label("Положение панели меняется сразу на карте. Штатное имя DMHub остаётся над ХП.", 13, "#c4b9ed")}
    local function apply(key, value)
        local number = tonumber(value)
        local limits = {offset = {8, 80}, width = {100, 240}, font = {8, 16}}
        if not number or number % 1 ~= 0 or number < limits[key][1] or number > limits[key][2] then return end
        hud.appearance[key] = number
        saveVitalsPreferences(hud)
        for token, panel in pairs(hud.panels) do
            if panel.valid and panel.data.row then showVitals(hud, token, panel.data.row) end
        end
        if preview and preview.valid then
            preview.selfStyle.width = hud.appearance.width
            preview.selfStyle.fontSize = hud.appearance.font
            preview.selfStyle.vmargin = math.floor(hud.appearance.offset / 2)
        end
    end
    for _, field in ipairs({{"offset", "Отступ вниз: 8–80"}, {"width", "Ширина панели: 100–240"}, {"font", "Размер текста: 8–16"}}) do
        local key = field[1]
        rows[#rows + 1] = label(field[2], 12, "#d5cee5")
        rows[#rows + 1] = toolInput(tostring(hud.appearance[key]), field[2], function(value) apply(key, value) end)
    end
    rows[#rows + 1] = label("Предпросмотр · пример, не данные персонажа", 12, "#c4b9ed")
    rows[#rows + 1] = label("Токен / штатное название DMHub", 13, "#f2efff")
    preview = gui.Label{width = hud.appearance.width, height = 24, text = "45 / 60     КД 16",
        fontSize = hud.appearance.font, halign = "center", textAlignment = "center", color = "#ffffff",
        bgimage = "panels/square.png", bgcolor = "#265844", vmargin = math.floor(hud.appearance.offset / 2)}
    rows[#rows + 1] = preview
    rows[#rows + 1] = button("Сбросить настройки панели", WIDTH - 20, function()
        hud.appearance = {offset = VITALS_Y, width = 143, font = 10}
        saveVitalsPreferences(hud)
        for token, panel in pairs(hud.panels) do if panel.valid and panel.data.row then showVitals(hud, token, panel.data.row) end end
        hudAppearance(menu)
    end)
    rows[#rows + 1] = button("Назад", WIDTH - 20, function() settingsPage(menu) end)
    show(menu, "Вид панели ХП и КД", {menuRows(rows, 380)})
end

toolsPage = function(menu)
    toolLoad(menu, function(data, sheet)
        local d, rows = data.diagnostics or {}, {}
        rows[#rows + 1] = label("Кампания: " .. safeText(d.campaign and d.campaign.name), 13, "#f2efff")
        rows[#rows + 1] = label("Сессия: " .. safeText(d.session and d.session.name or "не началась"), 13, "#f2efff")
        rows[#rows + 1] = label("Токен: " .. safeText(d.binding and d.binding.name or menu.name), 13, "#f2efff")
        rows[#rows + 1] = label("Лист: " .. tostring(d.binding and d.binding.character or sheet or "не привязан"), 13, "#c4b9ed")
        rows[#rows + 1] = label("Обновлено: " .. safeText(d.server_time), 12, "#c4b9ed")
        rows[#rows + 1] = label(d.compatible and "Версии сайта и мода совместимы · протокол 2" or "Обновите сайт и мод: версии протокола различаются.", 13, d.compatible and "#a6e6c0" or "#f5c592")
        rows[#rows + 1] = button("Проверить связь и обновить", WIDTH - 20, function() refreshVitals() toolsPage(menu) end)
        rows[#rows + 1] = button("Переподключить личный ключ", WIDTH - 20, function() connection.open(URL) end)
        rows[#rows + 1] = button("Проверить привязку листа", WIDTH - 20, function() chooseSheet(menu) end)
        rows[#rows + 1] = button("Назад", WIDTH - 20, function() settingsPage(menu) end)
        show(menu, "Диагностика подключения", {menuRows(rows, 350)})
    end)
end

historyPage = function(menu)
    toolLoad(menu, function(data)
        local rows = {label("Отмена доступна до следующих изменений листа. Бросок и ячейки сохраняются.", 12, "#c4b9ed")}
        for _, value in ipairs(data.health_changes or {}) do
            local row = value
            local text = safeText(row.name) .. " · " .. ({damage = "урон", heal = "лечение", temporary = "временные ХП"})[row.action]
            rows[#rows + 1] = label(text .. (row.undone and " · отменено" or ""), 13, "#f2efff")
            if row.can_undo then rows[#rows + 1] = button("Отменить это изменение", WIDTH - 40, function()
                show(menu, "Восстановить предыдущее здоровье «" .. safeText(row.name) .. "»?", {
                    button("Подтвердить отмену", WIDTH - 20, function() toolSend(menu, {command = "undo", change = row.id}, function() historyPage(menu) end) end),
                    button("Назад", WIDTH - 20, function() historyPage(menu) end),
                })
            end) end
        end
        if #(data.health_changes or {}) == 0 then rows[#rows + 1] = label("Изменений здоровья пока нет.", 13, "#c4b9ed") end
        rows[#rows + 1] = button("Назад", WIDTH - 20, function() settingsPage(menu) end)
        show(menu, "История здоровья", {menuRows(rows, 350)})
    end)
end

conditionPage = function(menu)
    toolLoad(menu, function(data, sheet)
        if not sheet then chooseSheet(menu) return end
        local page = menu.page
        request(SHEETS .. sheet .. "/", nil, nil, function(detail)
            if not active(menu) or menu.page ~= page then return end
            local sh, rows = detail.sheet, {}
            local function change(operation, name, rounds)
                toolSend(menu, {command = "condition", operation = operation, character = tonumber(sheet),
                    condition = name, rounds = rounds, version = sh.version}, function() conditionPage(menu) end)
            end
            if sh.concentration_pending then
                rows[#rows + 1] = label("После урона нужна проверка концентрации. Укажите исход спасброска.", 13, "#f5c592")
                rows[#rows + 1] = button("Концентрация сохранена", WIDTH - 40, function() change("concentration_passed") end)
                rows[#rows + 1] = button("Концентрация потеряна", WIDTH - 40, function() change("concentration_failed") end)
            end
            rows[#rows + 1] = label("Раунды уменьшаются в инициативе. Ноль — напоминание; снимите состояние вручную.", 12, "#c4b9ed")
            for _, value in ipairs(sh.conditions or {}) do
                local name = value
                local rounds = sh.condition_durations and sh.condition_durations[name]
                rows[#rows + 1] = label(safeText(name) .. (rounds == 0 and " · срок истёк" or rounds and (" · раундов: " .. rounds) or " · без срока"), 13, "#f2efff")
                rows[#rows + 1] = button("Настроить «" .. safeText(name) .. "»", WIDTH - 40, function()
                    local entered = rounds and tostring(rounds) or ""
                    show(menu, safeText(name), {
                        toolInput(entered, "Раундов 0–1000; пусто — без срока", function(text) entered = text end),
                        button("Сохранить длительность", WIDTH - 20, function()
                            local number = tonumber(entered)
                            if entered ~= "" and (not number or number % 1 ~= 0 or number < 0 or number > 1000) then report("Введите целое число 0–1000.") return end
                            change("set", name, number)
                        end),
                        button("Снять состояние", WIDTH - 20, function() change("remove", name) end),
                        button("Назад", WIDTH - 20, function() conditionPage(menu) end),
                    })
                end)
            end
            rows[#rows + 1] = button("Добавить состояние", WIDTH - 20, function()
                local choices = {}
                for _, value in ipairs(data.conditions or {}) do
                    local name = value
                    choices[#choices + 1] = button(safeText(name), WIDTH - 40, function() change("set", name) end)
                end
                show(menu, "Выберите состояние", {menuRows(choices, 300), button("Назад", WIDTH - 20, function() conditionPage(menu) end)})
            end)
            rows[#rows + 1] = button("Назад", WIDTH - 20, function() settingsPage(menu) end)
            show(menu, "Состояния персонажа", {menuRows(rows, 350)})
        end, function(message) if active(menu) and menu.page == page then show(menu, message, {button("Повторить", WIDTH - 20, function() conditionPage(menu) end)}) end end)
    end)
end

favoritePage = function(menu, shortcut)
    toolLoad(menu, function(data, sheet)
        if not sheet then chooseSheet(menu) return end
        local page = menu.page
        request(SHEETS .. sheet .. "/", nil, nil, function(detail)
            if not active(menu) or menu.page ~= page then return end
            local indexed, rows = {}, {}
            for _, action in ipairs(detail.actions or {}) do indexed[tonumber(action.id)] = action end
            for _, value in ipairs(data.favorites or {}) do
                local pref, action = value, indexed[tonumber(value.action_id)]
                if action then
                    if shortcut and pref.shortcut == shortcut then chooseAction(menu, sheet, action, detail.sheet.slots or {}, detail.character.level) return end
                    rows[#rows + 1] = button(safeText(action.name) .. (pref.shortcut and (" · слот " .. pref.shortcut) or ""), WIDTH - 40,
                        function() chooseAction(menu, sheet, action, detail.sheet.slots or {}, detail.character.level) end)
                end
            end
            if shortcut then rows[#rows + 1] = label("В слоте " .. shortcut .. " нет действия. Назначьте его через настройки избранного.", 13, "#f5c592") end
            if #rows == 0 then rows[#rows + 1] = label("Закрепите часто используемые атаки и заклинания.", 13, "#c4b9ed") end
            rows[#rows + 1] = button("Настроить избранное и клавиши", WIDTH - 20, function()
                local choices = {label("Клавиши назначаются командам slfavorite1…slfavorite6 в настройках управления DMHub.", 12, "#c4b9ed")}
                for _, value in ipairs(detail.actions or {}) do
                    local action = value
                    choices[#choices + 1] = button(safeText(action.name), WIDTH - 40, function()
                        local options = {}
                        local function pin(favorite, slot)
                            toolSend(menu, {command = "favorite", character = tonumber(sheet), action = action.id,
                                favorite = favorite, shortcut = slot}, function() favoritePage(menu) end)
                        end
                        options[#options + 1] = button("Закрепить без клавиши", WIDTH - 40, function() pin(true) end)
                        for n = 1, 6 do local slot = n options[#options + 1] = button("Закрепить в слоте " .. slot, WIDTH - 40, function() pin(true, slot) end) end
                        options[#options + 1] = button("Убрать из избранного", WIDTH - 40, function() pin(false) end)
                        options[#options + 1] = button("Назад", WIDTH - 40, function() favoritePage(menu) end)
                        show(menu, safeText(action.name), {menuRows(options, 340)})
                    end)
                end
                choices[#choices + 1] = button("Назад", WIDTH - 20, function() favoritePage(menu) end)
                show(menu, "Настройки избранного", {menuRows(choices, 350)})
            end)
            rows[#rows + 1] = button("Назад", WIDTH - 20, function() settingsPage(menu) end)
            show(menu, "Избранные действия", {menuRows(rows, 350)})
        end, function(message) if active(menu) and menu.page == page then show(menu, message, {button("Повторить", WIDTH - 20, function() favoritePage(menu) end)}) end end)
    end)
end

encounterPage = function(menu)
    toolLoad(menu, function(data)
        local rows = {}
        for _, value in ipairs(data.presets or {}) do
            local row = value
            rows[#rows + 1] = button(safeText(row.name), WIDTH - 40, function()
                local detail = {label("NPC добавятся к текущей сцене. Настройте количества и защиту на сайте или сохраните текущую сцену.", 12, "#c4b9ed")}
                for _, member in ipairs(row.roster or {}) do detail[#detail + 1] = label(safeText(member.name) .. " × " .. member.count, 13, "#f2efff") end
                detail[#detail + 1] = button("Добавить этот состав в сцену", WIDTH - 20, function()
                    toolSend(menu, {command = "preset_apply", preset = row.id, version = row.version}, function() encounterPage(menu) end)
                end)
                detail[#detail + 1] = button("Назад", WIDTH - 20, function() encounterPage(menu) end)
                show(menu, safeText(row.name), {menuRows(detail, 330)})
            end)
        end
        rows[#rows + 1] = button("Сохранить состав текущей сцены", WIDTH - 20, function()
            local name = ""
            show(menu, "Название встречи", {toolInput("", "Например: засада у ворот", function(value) name = value end),
                button("Сохранить состав", WIDTH - 20, function()
                    if name:match("^%s*$") then report("Введите название встречи.") return end
                    toolSend(menu, {command = "preset_save", name = name, from_scene = true}, function() encounterPage(menu) end)
                end), button("Назад", WIDTH - 20, function() encounterPage(menu) end)})
        end)
        rows[#rows + 1] = button("Назад", WIDTH - 20, function() settingsPage(menu) end)
        show(menu, "Составы встреч", {menuRows(rows, 350)})
    end)
end
