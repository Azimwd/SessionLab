-- ASCII source: Russian labels use UTF-8 byte escapes.
-- SessionLab room / initiative. Personal token only. ASCII installable file is generated.
local URL="https://sessionlab.up.railway.app"
local TOKEN="PASTE_PERSONAL_SHEET_TOKEN_HERE"
-- Shared by the installed SessionLab mods; never replace DMHub's global GUI.
local sltheme = rawget(_G, "SessionLabThemeV1")
if not sltheme then
    sltheme = {tracked = setmetatable({}, {__mode = "k"}), listeners={}}
    rawset(_G, "SessionLabThemeV1", sltheme)
    local key = "sessionlab_paper_theme_v1"
    local palettes = {
        light = {bg="#f4f1e9", card="#fffefa", surface="#ebe8e0", ink="#262522", muted="#65625b", line="#c6c3b8", accent="#f6edb8", pink="#f0d9d0", sage="#dde8df"},
        dark = {bg="#1c1c1c", card="#252525", surface="#30302f", ink="#f1eee6", muted="#b8b4aa", line="#5f5d55", accent="#45412e", pink="#463734", sage="#303f37"},
    }
    if type(dmhub.RegisterSetting)=="function" then
        pcall(dmhub.RegisterSetting, {id=key, storage="pergamepreference", default="dark"})
    end
    function sltheme.name()
        local value = type(dmhub.GetSettingValue)=="function" and dmhub.GetSettingValue(key)
        return value=="light" and "light" or "dark"
    end
    function sltheme.palette() return palettes[sltheme.name()] end
    local roles = {}
    local function role(name, colors)
        for value in colors:gmatch("%S+") do roles[value:lower()]=name end
    end
    role("bg", "#101217 #111722 #161624 #17192b #161722 #10111b #111018 #15121e #18151f")
    role("card", "#1a1e26 #262338 #262a3a #201b2d #241e31 #211c30 #24202f #221c2e #202431 #161824")
    role("surface", "#232833 #303642 #2b3544 #342744 #302a4a #35304d #232039 #26243d #433456 #4b3a78 #514479 #39324b #29233a")
    role("line", "#5e506f #806a96 #514773 #5a4b70 #524966 #4a405d #493e5e #665334")
    role("accent", "#695cf5 #9085ff #8071ff #aba2ff #b3a9ff #c5bdff #d8d2ff #c3a8ed #a69aff #614817 #473823 #3a2d16 #2a261f")
    role("ink", "#f4f5f7 #f5ecff #f2efff #f5eafa #ffffff #ffffff #f4f1fa #f6f0ff #eeeeee #fffafa #ffffff")
    role("muted", "#a0a6b2 #858c9b #bfc4d0 #c4b9d0 #b6accd #858d9f #b7aec8 #c6bdd5 #d2c8e0 #9e94af #b0a4c0 #ddbc91")
    role("pink", "#f5a2b5 #ffb5bc #ff9baf #eb9aae #f08491")
    role("sage", "#8ce0b3 #8ce4be #91e3c4 #86e7b4 #45cba6")
    role("warning", "#ffd791 #f3c653 #ffd66b")
    local function mapped(value, property, options)
        if type(value)~="string" then return value end
        if options and (options.slThemeIgnore or options.textOutlineWidth) then return value end
        local hex=value:lower()
        if hex=="white" then hex="#ffffff" end
        if hex=="black" then hex="#101217" end
        local name=roles[hex:sub(1,7)]
        if not name and hex:match('^#%x%x%x%x%x%x') then
            local r,g,b=tonumber(hex:sub(2,3),16),tonumber(hex:sub(4,5),16),tonumber(hex:sub(6,7),16)
            if b>r+12 and b>g+8 then name=property=="color" and "ink" or (r+g+b<220 and "surface" or "accent") end
        end
        if not name then return value end
        if name=="warning" then
            if property=="color" then return sltheme.name()=="light" and "#76560f" or "#f3cc7d" end
            name="accent"
        end
        if property=="bgcolor" and options and options.bgimage and options.bgimage~="panels/square.png" then return value end
        if property=="borderColor" then name="line" end
        if property=="color" then
            if name=="accent" then name="ink" end
            if name=="pink" then return sltheme.name()=="light" and "#963d43" or "#efb4b4" end
            if name=="sage" then return sltheme.name()=="light" and "#326349" or "#9cd3b0" end
        end
        return sltheme.palette()[name]
    end
    local function mapOptions(options)
        local fresh={}
        for field,value in pairs(options) do
            if field~="slThemeIgnore" then
                if field=="color" or field=="bgcolor" or field=="borderColor" or field=="scrollHandleColor" then
                    fresh[field]=mapped(value,field,options)
                elseif field=="cornerRadius" and not options.slThemeIgnore and type(value)=="number" and value>3 then fresh[field]=3
                elseif field=="styles" and type(value)=="table" then
                    local styles={}
                    for i,style in ipairs(value) do styles[i]=mapOptions(style) end
                    fresh[field]=styles
                else fresh[field]=value end
            end
        end
        return fresh
    end
    function sltheme.wrap(native)
        if not native then return native end
        return setmetatable({}, {__index=function(_, kind)
            local ctor=native[kind]
            if kind~="Panel" and kind~="Label" and kind~="Button" and kind~="Input" and kind~="Dropdown" then return ctor end
            return function(options)
                local original=options
                local element=ctor(mapOptions(options))
                if not original.slThemeIgnore then sltheme.tracked[element]=original end
                return element
            end
        end})
    end
    function sltheme.set(name)
        if not palettes[name] then return end
        if type(dmhub.SetSettingValue)=="function" then dmhub.SetSettingValue(key,name) end
        for element,original in pairs(sltheme.tracked) do
            local ok=pcall(function()
                if element.valid==false then return end
                local fresh=mapOptions(original)
                for _,field in ipairs({"color","bgcolor","borderColor","scrollHandleColor","cornerRadius"}) do
                    if fresh[field]~=nil then element.selfStyle[field]=fresh[field] end
                end
                if fresh.styles then element.styles=fresh.styles end
            end)
            if not ok then sltheme.tracked[element]=nil end
        end
        for _,callback in pairs(sltheme.listeners) do pcall(callback) end
    end
    function sltheme.onChange(name,callback) sltheme.listeners[name]=callback end
    function sltheme.open()
        local hud=rawget(_G,"gamehud") or (rawget(_G,"GameHud") or {}).instance
        local host=hud and hud.dialogWorldPanel
        if not host then return end
        if sltheme.window and sltheme.window.valid~=false then sltheme.window:DestroySelf() end
        local g=sltheme.wrap(rawget(_G,"gui"))
        local panel
        local function close() if panel then panel:DestroySelf() end sltheme.window=nil end
        panel=g.Panel{width=340,height="auto",flow="vertical",floating=true,halign="center",valign="center",
            draggable=true,constrainToScreen=true,hpad=16,vpad=16,bgimage="panels/square.png",bgcolor="#101217",
            borderWidth=1,borderColor="#303642",cornerRadius=3,captureEscape=true,escape=close,
            drag=function(e) e.x=e.xdrag e.y=e.ydrag end,
            children={g.Label{text="\208\158\209\132\208\190\209\128\208\188\208\187\208\181\208\189\208\184\208\181 SessionLab",fontSize=19,width=308,height="auto",color="#f4f5f7",vmargin=6},
                g.Label{text="\208\158\208\180\208\189\208\176 \209\130\208\181\208\188\208\176 \208\180\208\187\209\143 \208\178\209\129\208\181\209\133 \208\188\208\190\208\180\208\190\208\178 \208\189\208\176 \209\141\209\130\208\190\208\188 \209\131\209\129\209\130\209\128\208\190\208\185\209\129\209\130\208\178\208\181.",fontSize=12,width=308,height="auto",color="#a0a6b2",vmargin=6},
                g.Button{text="\208\161\208\178\208\181\209\130\208\187\208\176\209\143 \194\183 \208\177\209\131\208\188\208\176\208\179\208\176",width=308,height=38,color="#f4f5f7",bgimage="panels/square.png",bgcolor="#232833",vmargin=4,press=function() sltheme.set("light") end},
                g.Button{text="\208\162\209\145\208\188\208\189\208\176\209\143 \194\183 \208\179\209\128\208\176\209\132\208\184\209\130",width=308,height=38,color="#f4f5f7",bgimage="panels/square.png",bgcolor="#232833",vmargin=4,press=function() sltheme.set("dark") end},
                g.Button{text="\208\151\208\176\208\186\209\128\209\139\209\130\209\140",width=308,height=34,color="#f4f5f7",bgimage="panels/square.png",bgcolor="#695cf5",vmargin=4,press=close}}}
        sltheme.window=panel host:AddChild(panel)
    end
    if rawget(_G,"Commands") then Commands.slappearance=sltheme.open end
end
local gui = sltheme.wrap(rawget(_G, "gui"))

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


local INTERVAL=5
local old=rawget(_G,"SessionLabRoomRuntime")
if old then old.active=false if old.window then old.window:DestroySelf() end end
local S={active=false,run=0,compact=false,preview=false,tab="table",folders={},selected={},counts={},draft={name="",bonus="0",count="1"},msg="\208\157\208\181 \208\191\208\190\208\180\208\186\208\187\209\142\209\135\208\181\208\189\208\190",x=0,y=40}
rawset(_G,"SessionLabRoomRuntime",S)
local draw,refresh,openWindow,send,closeWindow,start,renderSetup,buildWindow,refreshScene
local W=560
local function fmt(v) return type(v)=="number" and string.format("%g",v) or tostring(v or "") end
local function label(t,w,size,color)
 return gui.Label{text=tostring(t or ""),width=w or W,height="auto",fontSize=size or 14,color=color or "#F4F5F7",textAlignment="left",hpad=0,vpad=0,hmargin=0,vmargin=3,blocksGameInteraction=false,interactable=false}
end
local function column(c,w) return gui.Panel{width=w or W,height="auto",flow="vertical",hpad=0,vpad=0,hmargin=0,vmargin=0,blocksGameInteraction=false,children=c} end
local function row(c,w) return gui.Panel{width=w or W,height="auto",flow="horizontal",hpad=0,vpad=0,hmargin=0,vmargin=0,blocksGameInteraction=false,children=c} end
local function card(children,w,highlight)
 w=w or W
 local inner=gui.Panel{width=w-24,height="auto",flow="vertical",halign="center",valign="top",hpad=0,vpad=0,hmargin=0,vmargin=0,blocksGameInteraction=false,children=children}
 -- Insets are explicit children; no layout writes to native userdata.
 return gui.Panel{width=w,height="auto",flow="vertical",halign="left",valign="top",hpad=0,vpad=0,hmargin=0,vmargin=6,
  bgimage="panels/square.png",bgcolor=highlight and "#26243Dff" or "#1A1E26ff",classes={highlight and "slr-current" or "slr-card"},
  blocksGameInteraction=false,children={gui.Panel{width=w,height=10,interactable=false},gui.Panel{width=w,height="auto",flow="vertical",hpad=0,vpad=0,children={inner},halign="center"},gui.Panel{width=w,height=10,interactable=false}}}
end
local function gap() return gui.Panel{width=8,height=1,interactable=false,blocksGameInteraction=false} end
local function button(t,w,f,accent)
 return gui.Button{text=t,width=w,height=32,fontSize=13,color="#F4F5F7",hoverCursor="default",bgimage="panels/square.png",bgcolor=accent and "#695CF5ff" or "#232833ff",classes={accent and "slr-accent" or "slr-button"},hpad=0,vpad=0,hmargin=0,vmargin=3,blocksGameInteraction=true,press=f}
end
local function input(key,w,placeholder)
 return gui.Input{text=S.draft[key],placeholderText=placeholder,width=w,height=32,fontSize=14,color="#F4F5F7",hoverCursor="text",bgimage="panels/square.png",bgcolor="#101217ff",classes={"slr-input"},blocksGameInteraction=true,
  change=function(e) S.draft[key]=e.text end,edit=function(e) S.draft[key]=e.text end}
end
local function status(t) S.msg=t if S.status then S.status.text=t end if S.launchStatus then S.launchStatus.text=t end end
local function active() return rawget(_G,"SessionLabRoomRuntime")==S and S.active end
local function decode(body)
 if type(body)=="table" then return body end
 return dmhub.FromJson(body)
end
local function errorText(body)
 if type(body)=="table" then
  if body.detail then return tostring(body.detail) end
  for _,v in pairs(body) do return errorText(v) end
 end
 return tostring(body or "\208\158\209\136\208\184\208\177\208\186\208\176 \208\183\208\176\208\191\209\128\208\190\209\129\208\176"):sub(1,180)
end
local function http(path,body,key,done,failed)
 local run=S.run local finished=false
 local function fail(err)
  if finished then return end finished=true
  if not active() or run~=S.run then return end
  failed(err)
 end
 local personal=connection.get(URL,TOKEN)
 if not personal then fail("\208\159\208\190\208\180\208\186\208\187\209\142\209\135\208\184\209\130\208\181 \208\187\208\184\209\135\208\189\209\139\208\185 \208\186\208\187\209\142\209\135 \209\135\208\181\209\128\208\181\208\183 /slconnect") return end
 local opts={url=URL..path,headers={Authorization="Bearer "..personal,Accept="application/json"}}
 opts.success=function(raw)
  if finished then return end
  if not active() or run~=S.run then return end
  local ok,r=pcall(decode,raw)
  if not ok or type(r)~="table" or type(r.data)~="table" or r.error then fail(ok and errorText(type(r)=="table" and r.error or r) or "\208\157\208\181\208\178\208\181\209\128\208\189\209\139\208\185 JSON") return end
  finished=true done(r.data)
 end
 opts.error=fail opts.failure=fail
 if body then opts.data=body opts.headers["Idempotency-Key"]=key end
 local ok,err=pcall(function() if body then net.Post(opts) else net.Get(opts) end end)
 if not ok then fail(err) end
 -- Do not create overlapping requests if the native transport never invokes a callback.
 dmhub.Schedule(20,function() fail("\208\162\208\176\208\185\208\188-\208\176\209\131\209\130: \208\191\209\128\208\190\208\178\208\181\209\128\209\140\209\130\208\181 \209\129\208\190\209\129\209\130\208\190\209\143\208\189\208\184\208\181, \208\183\208\176\209\130\208\181\208\188 \208\191\208\190\208\178\209\130\208\190\209\128\208\184\209\130\208\181 \208\183\208\176\208\191\209\128\208\190\209\129") end)
end
local function fingerprint(v)
 if type(v)~="table" then return type(v)..":"..tostring(v) end
 local keys={} for k in pairs(v) do keys[#keys+1]=k end table.sort(keys,function(a,b) return tostring(a)<tostring(b) end)
 local out={} for _,k in ipairs(keys) do out[#out+1]=tostring(k).."="..fingerprint(v[k]) end return "{"..table.concat(out,";").."}"
end
refresh=function()
 if not active() or S.reading then return end
 S.reading=true
 local preview=S.preview
 local mode=preview and "?view=player" or ""
 http("/api/integrations/dmhub/room/"..mode,nil,nil,function(d)
  S.reading=false
  if preview~=S.preview then refresh() return end
  local needsWindow=not S.data or S.data.role~=d.role or S.data.master_view~=d.master_view
  if needsWindow then S.scene=nil S.sceneHash=nil S.sceneEdit=nil end
  d.revision=nil -- Unrelated chat/dice events must not rebuild the room UI.
  local hash=fingerprint(d)
  if hash~=S.hash then
   S.data=d S.hash=hash
   if d.role~="dm" then S.preview=false S.selected={} S.setup=false end
   if needsWindow and S.window then buildWindow() else draw() end
  end
  if not S.pending then status("\208\157\208\176 \209\129\208\178\209\143\208\183\208\184 \194\183 \208\186\208\176\208\182\208\180\209\139\208\181 "..INTERVAL.." \209\129\208\181\208\186.") end
  if refreshScene then refreshScene() end
 end,function(err) S.reading=false S.data=nil S.hash=nil S.setup=false S.selected={} status(errorText(err)) if S.window then buildWindow() end end)
end
local function nextKey()
 S.seq=(S.seq or 0)+1
 return "slroom-"..tostring(os.time()).."-"..math.random(100000,999999).."-"..S.seq
end
local function transmit()
 local pending=S.pending if not pending or pending.sending then return end
 pending.sending=true status("\208\161\208\190\209\133\209\128\208\176\208\189\208\181\208\189\208\184\208\181...")
 http(pending.path or "/api/integrations/dmhub/room/commands/",pending.body,pending.key,function()
  if S.pending~=pending then return end
  S.pending=nil S.confirm=nil S.hash=nil S.setup=false S.setupHost=nil
  if pending.scene then S.sceneEdit=nil S.sceneHash=nil S.sceneAdding=false S.removeTarget=nil S.damageTargets={} S.damageOutcomes={} refreshScene() end
  status("\208\161\208\190\209\133\209\128\208\176\208\189\208\181\208\189\208\190") refresh() draw()
 end,function(err)
  if S.pending~=pending then return end
  pending.sending=false status(errorText(err).." \194\183 \208\191\208\190\208\178\209\130\208\190\209\128\208\184\209\130\208\181 \209\130\208\190\209\130 \208\182\208\181 \208\183\208\176\208\191\209\128\208\190\209\129 \208\184\208\187\208\184 \208\190\208\177\208\189\208\190\208\178\208\184\209\130\208\181") if S.window then buildWindow() end
 end)
end
send=function(body)
 if S.pending or not S.data or not S.data.master_view then return end
 if body.command=="initiative" then
  if not S.data.session then status("\208\157\208\181\209\130 \208\176\208\186\209\130\208\184\208\178\208\189\208\190\208\185 \209\129\208\181\209\129\209\129\208\184\208\184") return end
  body.version=S.data.initiative.version body.session=S.data.session.id
 end
 S.pending={body=body,key=nextKey(),sending=false} transmit()
end
local function initiative(verb,extra)
 local b=extra or {} b.command="initiative" b.action=verb send(b)
end
local function visible(scope,id,value)
 local b={command="visibility",scope=scope,visible=value}
 if scope=="folder" then b.folder=id elseif scope=="character" then b.character=id end
 send(b)
end
local function characters(forTable)
 local out={} local d=S.data or {}
 for _,c in ipairs(d.party or {}) do out[#out+1]=c end
 for _,c in ipairs((forTable and d.table_npcs) or d.npcs or {}) do out[#out+1]=c end return out
end
local function currentText()
 local t=S.data and S.data.initiative or {}
 for _,e in ipairs(t.entries or {}) do if e.id==t.current then return e.name end end
 return t.hidden_turn and "\208\161\208\186\209\128\209\139\209\130\209\139\208\185 \209\131\209\135\208\176\209\129\209\130\208\189\208\184\208\186" or (t.running and "\208\158\208\182\208\184\208\180\208\176\208\189\208\184\208\181" or "\208\157\208\181 \208\189\208\176\209\135\208\176\209\130\208\190")
end
local function requestReset()
 if S.confirm=="reset" then initiative("reset") else S.confirm="reset" draw() end
end
local function trackerUI()
 local t=S.data.initiative local rows={} local C=W-24
 if S.data.master_view then
  rows[#rows+1]=row({button(t.running and "\208\159\208\176\209\131\208\183\208\176" or "\208\159\209\128\208\190\208\180\208\190\208\187\208\182\208\184\209\130\209\140",140,function() initiative(t.running and "stop" or "start") end),gap(),button("\208\161\208\187\208\181\208\180\209\131\209\142\209\137\208\184\208\185 \209\133\208\190\208\180",200,function() initiative("next") end,true),gap(),button(S.confirm=="reset" and "\208\159\208\190\208\180\209\130\208\178\208\181\209\128\208\180\208\184\209\130\209\140 \209\129\208\177\209\128\208\190\209\129" or "\208\161\208\177\209\128\208\190\209\129\208\184\209\130\209\140",204,requestReset)})
  if not t.running and (t.round_number or 0)==0 then rows[#rows+1]=button(S.setup and "\208\161\208\186\209\128\209\139\209\130\209\140 \208\191\208\190\208\180\208\179\208\190\209\130\208\190\208\178\208\186\209\131" or "\208\146\209\139\208\177\209\128\208\176\209\130\209\140 \209\131\209\135\208\176\209\129\209\130\208\189\208\184\208\186\208\190\208\178",W,function() S.setup=not S.setup draw() end) end
 end
 for i,e in ipairs(t.entries or {}) do
  local entry=e local current=e.id==t.current
  local content={label(current and "\208\162\208\149\208\154\208\163\208\169\208\152\208\153 \208\165\208\158\208\148" or "\208\163\208\167\208\144\208\161\208\162\208\157\208\152\208\154 "..i,C,11,current and "#B3A9FF" or "#858D9F"),
   row({label(e.name,C-112,20,current and "#CEC6FF" or "#F4F5F7"),gap(),column({label("\208\152\208\157\208\152\208\166\208\152\208\144\208\162\208\152\208\146\208\144",104,10,"#858D9F"),label(fmt(e.initiative),104,24,"#B3A9FF")},104)},C)}
  if e.hidden then content[#content+1]=label("\208\161\208\186\209\128\209\139\209\130 \208\190\209\130 \208\184\208\179\209\128\208\190\208\186\208\190\208\178",C,12,"#F0B17C") end
  if S.data.master_view and not t.running then
   content[#content+1]=row({button("\208\152\208\183\208\188\208\181\208\189\208\184\209\130\209\140",173,function() S.editEntry=entry.id S.draft.entryName=entry.name S.draft.entryScore=fmt(entry.initiative) draw() end),gap(),
    button(e.hidden and "\208\159\208\190\208\186\208\176\208\183\208\176\209\130\209\140" or "\208\161\208\186\209\128\209\139\209\130\209\140",173,function() initiative("edit",{entry=entry.id,hidden=not entry.hidden}) end),gap(),button("\208\163\208\177\209\128\208\176\209\130\209\140",174,function() initiative("remove",{entry=entry.id}) end)},C)
  end
  if S.editEntry==entry.id and not t.running then
   content[#content+1]=row({input("entryName",296,"\208\152\208\188\209\143 \209\131\209\135\208\176\209\129\209\130\208\189\208\184\208\186\208\176"),gap(),input("entryScore",104,"\208\152\208\189\208\184\209\134\208\184\208\176\209\130\208\184\208\178\208\176"),gap(),button("\208\161\208\190\209\133\209\128\208\176\208\189\208\184\209\130\209\140",120,function()
    local score=tonumber(S.draft.entryScore)
    if not score or score%1~=0 or score< -100 or score>100 or not S.draft.entryName:match("%S") then status("\208\152\208\188\209\143 \208\184 \208\184\208\189\208\184\209\134\208\184\208\176\209\130\208\184\208\178\208\176 \226\136\146100\226\128\166100") return end
    S.editEntry=nil initiative("edit",{entry=entry.id,name=S.draft.entryName,initiative=score})
   end)},C)
  end
  rows[#rows+1]=card(content,W,current)
 end
 if #(t.entries or {})==0 then rows[#rows+1]=card({label("\208\146 \208\184\208\189\208\184\209\134\208\184\208\176\209\130\208\184\208\178\208\181 \208\191\208\190\208\186\208\176 \208\189\208\181\209\130 \209\131\209\135\208\176\209\129\209\130\208\189\208\184\208\186\208\190\208\178",C,16),label("\208\146\209\139\208\177\208\181\209\128\208\184\209\130\208\181 \208\187\208\184\209\129\209\130\209\139 \208\180\208\187\209\143 \208\191\208\190\208\180\208\179\208\190\209\130\208\190\208\178\208\186\208\184 \208\177\208\190\209\143.",C,13,"#858D9F")}) end
 return column(rows)
end
local function tableUI()
 local rows={} local d=S.data local C=W-24
 if d.master_view then rows[#rows+1]=button(d.table_visible_to_players and "\208\161\209\130\208\190\208\187 \208\178\208\184\208\180\208\181\208\189 \208\184\208\179\209\128\208\190\208\186\208\176\208\188 \194\183 \209\129\208\186\209\128\209\139\209\130\209\140" or "\208\161\209\130\208\190\208\187 \209\129\208\186\209\128\209\139\209\130 \194\183 \208\191\208\190\208\186\208\176\208\183\208\176\209\130\209\140",W,function() visible("table",nil,not d.table_visible_to_players) end) end
 for _,f in ipairs(d.folders or {}) do
  local folder=f local key=tostring(f.id) local list={}
  for _,c in ipairs(characters(true)) do if tostring(c.folder or "unfiled")==key then list[#list+1]=c end end
  local parts={button((S.folders[key] and "+ " or "\226\136\146 ")..f.name.." \194\183 "..#list,d.master_view and 416 or W,function() S.folders[key]=not S.folders[key] draw() end,true)}
  if d.master_view then parts[#parts+1]=gap() parts[#parts+1]=button(f.visible_to_players and "\208\146\208\184\208\180\208\181\208\189" or "\208\161\208\186\209\128\209\139\209\130",136,function() visible("folder",folder.id,not folder.visible_to_players) end) end
  rows[#rows+1]=row(parts)
  if not S.folders[key] then
   for _,c in ipairs(list) do
    local char=c
    local content={label(c.kind=="npc" and "\208\159\208\149\208\160\208\161\208\158\208\157\208\144\208\150 \208\156\208\144\208\161\208\162\208\149\208\160\208\144" or "\208\159\208\149\208\160\208\161\208\158\208\157\208\144\208\150 \208\152\208\147\208\160\208\158\208\154\208\144",C,10,"#858D9F"),label(c.name,C,21),label((c.character_class or "").." \194\183 \208\163\209\128\208\190\208\178\208\181\208\189\209\140 "..fmt(c.level),C,13,"#A0A6B2")}
    local stats={}
    if c.hp_hidden then stats[#stats+1]="\208\165\208\159 \209\129\208\186\209\128\209\139\209\130\209\139 \208\178\208\187\208\176\208\180\208\181\208\187\209\140\209\134\208\181\208\188"
    elseif c.hp_current~=nil then stats[#stats+1]="\208\165\208\159 "..fmt(c.hp_current).."/"..fmt(c.hp_max)..(c.hp_temp and c.hp_temp>0 and " +"..fmt(c.hp_temp) or "") end
    stats[#stats+1]="\208\154\208\148 "..fmt(c.armor_class) stats[#stats+1]="\208\161\208\186\208\190\209\128\208\190\209\129\209\130\209\140 "..fmt(c.speed) stats[#stats+1]="\208\152\208\189\208\184\209\134. "..fmt(c.initiative)
    content[#content+1]=label(table.concat(stats,"    \194\183    "),C,15,"#B3A9FF")
    local scores={}
    for _,a in ipairs({{"str","\208\161\208\152\208\155"},{"dex","\208\155\208\158\208\146"},{"con","\208\162\208\149\208\155"},{"int","\208\152\208\157\208\162"},{"wis","\208\156\208\148\208\160"},{"cha","\208\165\208\144\208\160"}}) do scores[#scores+1]=a[2].." "..fmt((c.abilities or {})[a[1]]) end
    content[#content+1]=label(table.concat(scores,"   \194\183   "),C,12,"#A0A6B2")
    if #(c.conditions or {})>0 then content[#content+1]=label(table.concat(c.conditions,", "),C,12,"#F0B17C") end
    if d.master_view and not c.scene_target then content[#content+1]=button(c.table_visible and "\208\159\208\190\208\186\208\176\208\183\208\176\208\189" or "\208\161\208\186\209\128\209\139\209\130",C,function() visible("character",char.id,not char.table_visible) end) end
    rows[#rows+1]=card(content)
   end
  end
 end
 if #(d.folders or {})==0 then rows[#rows+1]=card({label("\208\156\208\176\209\129\209\130\208\181\209\128 \208\191\208\190\208\186\208\176 \208\189\208\181 \208\190\209\130\208\186\209\128\209\139\208\187 \209\129\209\130\208\190\208\187 \208\180\208\187\209\143 \208\184\208\179\209\128\208\190\208\186\208\190\208\178",C,14,"#A0A6B2")}) end
 return column(rows)
end
renderSetup=function()
 if not S.setupHost then return end
 local rows={label("\208\146\209\139\208\177\208\181\209\128\208\184\209\130\208\181 \208\187\208\184\209\129\209\130\209\139 \194\183 \208\191\208\190\208\178\209\130\208\190\209\128\208\189\208\190\208\181 \208\189\208\176\208\182\208\176\209\130\208\184\208\181 \208\188\208\181\208\189\209\143\208\181\209\130 \208\186\208\190\208\187\208\184\209\135\208\181\209\129\209\130\208\178\208\190 NPC",W,13,"#A0A6B2")}
 for _,f in ipairs(S.data.folders or {}) do
  rows[#rows+1]=label(f.name,W,16,"#B3A9FF")
  for _,c in ipairs(characters()) do
   if tostring(c.folder or "unfiled")==tostring(f.id) then
    local char=c local count=S.selected[c.id] or 0
    rows[#rows+1]=card({label(c.kind=="npc" and "NPC \194\183 \208\186\208\190\208\187\208\184\209\135\208\181\209\129\209\130\208\178\208\190 \208\178\209\139\208\177\208\184\209\128\208\176\208\181\209\130\209\129\209\143 \208\189\208\176\208\182\208\176\209\130\208\184\208\181\208\188" or "\208\159\208\149\208\160\208\161\208\158\208\157\208\144\208\150 \208\152\208\147\208\160\208\158\208\154\208\144",W-24,11,"#858D9F"),button((count>0 and "["..count.."] " or "[ ] ")..c.name,W-24,function()
     if char.kind=="player" then S.selected[char.id]=count>0 and 0 or 1 else S.selected[char.id]=(count+1)%21 end renderSetup()
    end,count>0)},W,count>0)
   end
  end
 end
 S.setupHost.children=rows
end
local function setupUI()
 S.setupHost=column({}) renderSetup()
 local rows={label("\208\159\208\190\208\180\208\179\208\190\209\130\208\190\208\178\208\186\208\176 \208\184\208\189\208\184\209\134\208\184\208\176\209\130\208\184\208\178\209\139",W,19),S.setupHost,label("\208\146\209\128\208\181\208\188\208\181\208\189\208\189\209\139\208\185 \209\131\209\135\208\176\209\129\209\130\208\189\208\184\208\186: \208\184\208\188\209\143 / \208\177\208\190\208\189\209\131\209\129 / \208\186\208\190\208\187\208\184\209\135\208\181\209\129\209\130\208\178\208\190",W,13,"#A0A6B2"),
  row({input("name",320,"\208\152\208\188\209\143"),gap(),input("bonus",104,"\208\145\208\190\208\189\209\131\209\129"),gap(),input("count",120,"\208\154\208\190\208\187-\208\178\208\190")}),
  button("\208\157\208\176\209\135\208\176\209\130\209\140 \194\183 \208\177\209\128\208\190\209\129\208\184\209\130\209\140 \208\184\208\189\208\184\209\134\208\184\208\176\209\130\208\184\208\178\209\131 \208\178\209\139\208\177\209\128\208\176\208\189\208\189\209\139\208\188",W,function()
   local participants={}
   for _,c in ipairs(characters()) do local count=S.selected[c.id] or 0 if count>0 then participants[#participants+1]={character=c.id,count=count} end end
   if S.draft.name:match("%S") then
    local bonus,count=tonumber(S.draft.bonus),tonumber(S.draft.count)
    if not bonus or bonus%1~=0 or bonus< -30 or bonus>30 or not count or count%1~=0 or count<1 or count>20 then status("\208\145\208\190\208\189\209\131\209\129 \226\136\14630\226\128\16630; \208\186\208\190\208\187\208\184\209\135\208\181\209\129\209\130\208\178\208\190 1\226\128\16620") return end
    participants[#participants+1]={name=S.draft.name,bonus=bonus,count=count}
   end
   if #participants==0 then status("\208\146\209\139\208\177\208\181\209\128\208\184\209\130\208\181 \209\133\208\190\209\130\209\143 \208\177\209\139 \208\190\208\180\208\189\208\190\208\179\208\190 \209\131\209\135\208\176\209\129\209\130\208\189\208\184\208\186\208\176") return end
   initiative("start",{participants=participants})
  end)}
 return column(rows)
end
-- Scene uses the same saved rolls, target identities and defenses as the website.
local scenePath="/api/integrations/dmhub/scene/"
local function resetDamage()
 S.damageTargets={} S.damageOutcomes={} S.damageParts=nil
end
refreshScene=function()
 if not active() or S.sceneReading or (S.tab~="damage" and S.tab~="scene") then return end
 S.sceneReading=true local preview=S.preview local epoch=S.sceneEpoch or 0
 http(scenePath..(preview and "?view=player" or ""),nil,nil,function(d)
  S.sceneReading=false
  if preview~=S.preview or epoch~=(S.sceneEpoch or 0) then refreshScene() return end
  local hash=fingerprint(d)
  if S.scene and S.scene.session~=d.session then S.sceneEdit=nil S.damageSource=nil resetDamage() end
  S.scene=d
  if S.sceneEdit and S.sceneEdit.target then
   for _,t in ipairs(d.targets or {}) do
    if t.id==S.sceneEdit.target.id and t.hp_hidden and not S.sceneEdit.target.hp_hidden then
     S.sceneEdit.target=t
     S.draft.sceneHP=nil S.draft.sceneMax=nil S.draft.sceneTemp=nil
     draw()
    end
   end
  end
  if hash~=S.sceneHash then S.sceneHash=hash if not S.sceneEdit then draw() end end
 end,function(err) S.sceneReading=false S.scene=nil S.sceneHash=nil status(errorText(err)) draw() end)
end
local function sendScene(b)
 if S.pending or not S.scene or not S.scene.session then status("\208\157\208\181\209\130 \208\176\208\186\209\130\208\184\208\178\208\189\208\190\208\185 \209\129\208\181\209\129\209\129\208\184\208\184 \208\184\208\187\208\184 \208\183\208\176\208\191\209\128\208\190\209\129 \208\181\209\137\209\145 \208\178\209\139\208\191\208\190\208\187\208\189\209\143\208\181\209\130\209\129\209\143") return end
 if b.command~="damage" and not S.scene.master_view then return end
 b.session=S.scene.session
 local function copy(v) if type(v)~="table" then return v end local result={} for k,x in pairs(v) do result[k]=copy(x) end return result end
 b=copy(b)
 S.pending={body=b,key=nextKey(),sending=false,path=scenePath.."commands/",scene=true} transmit()
end
local function defenseEditor()
 local rows={label("\208\151\208\176\209\137\208\184\209\130\209\139 \194\183 \208\189\208\176\208\182\208\188\208\184\209\130\208\181 \208\180\208\187\209\143 \209\129\208\188\208\181\208\189\209\139 \194\183 \209\131\209\135\208\184\209\130\209\139\208\178\208\176\209\142\209\130\209\129\209\143 \208\176\208\178\209\130\208\190\208\188\208\176\209\130\208\184\209\135\208\181\209\129\208\186\208\184",W,13,"#A0A6B2")}
 local opts={"normal","resistance","immunity","vulnerability"}
 local names={normal="\208\158\208\177\209\139\209\135\208\189\209\139\208\185",resistance="\208\161\208\190\208\191\209\128\208\190\209\130\208\184\208\178\208\187\208\181\208\189\208\184\208\181",immunity="\208\152\208\188\208\188\209\131\208\189\208\184\209\130\208\181\209\130",vulnerability="\208\163\209\143\208\183\208\178\208\184\208\188\208\190\209\129\209\130\209\140"}
 local keys={"all","acid","bludgeoning","cold","fire","force","lightning","necrotic","piercing","poison","psychic","radiant","slashing","thunder"}
 for _,key in ipairs(keys) do
  local k=key local v=S.sceneEdit.defenses[k] or "normal"
  rows[#rows+1]=button((k=="all" and "\208\146\209\129\208\181 \209\130\208\184\208\191\209\139" or (S.scene.damage_types or {})[k] or k)..": "..(names[v] or v),W,function()
   for i,value in ipairs(opts) do if value==v then S.sceneEdit.defenses[k]=opts[i%#opts+1] break end end draw()
  end)
 end
 return column(rows)
end
local function editScene(t,source)
 S.sceneEdit={target=t,source=source,defenses={},visible=t and t.visible~=false or true,targetable=t and t.targetable~=false or true}
 if t then S.sceneEdit.visible=t.visible S.sceneEdit.targetable=t.targetable end
 for k,v in pairs(t and t.defenses or {}) do S.sceneEdit.defenses[k]=v end
 S.draft.sceneName=t and t.name or source.name
 S.draft.sceneCount="1" S.draft.sceneHP=fmt(t and t.hp_current or 0) S.draft.sceneMax=fmt(t and t.hp_max or 1) S.draft.sceneTemp=fmt(t and t.hp_temp or 0)
 draw()
end
local function sceneEditorUI()
 local e=S.sceneEdit local t=e.target
 local rows={label(t and "\208\157\208\176\209\129\209\130\209\128\208\190\208\185\208\186\208\184: "..t.name or "\208\148\208\190\208\177\208\176\208\178\208\184\209\130\209\140: "..e.source.name,W,20,"#B3A9FF"),input("sceneName",W,"\208\152\208\188\209\143 \209\131\209\135\208\176\209\129\209\130\208\189\208\184\208\186\208\176")}
 if t then
  if t.hp_hidden then rows[#rows+1]=label("\208\165\208\159 \209\129\208\186\209\128\209\139\209\130\209\139 \208\178\208\187\208\176\208\180\208\181\208\187\209\140\209\134\208\181\208\188 \208\191\208\181\209\128\209\129\208\190\208\189\208\176\208\182\208\176",W,14,"#A0A6B2") else
  rows[#rows+1]=label("\208\162\208\181\208\186\209\131\209\137\208\184\208\181 / \208\188\208\176\208\186\209\129\208\184\208\188\208\176\208\187\209\140\208\189\209\139\208\181 / \208\178\209\128\208\181\208\188\208\181\208\189\208\189\209\139\208\181 \208\165\208\159",W,13,"#A0A6B2")
  rows[#rows+1]=row({input("sceneHP",180,"\208\165\208\159"),gap(),input("sceneMax",180,"\208\156\208\176\208\186\209\129\208\184\208\188\209\131\208\188"),gap(),input("sceneTemp",184,"\208\146\209\128\208\181\208\188\208\181\208\189\208\189\209\139\208\181 \208\165\208\159")})
  end
  rows[#rows+1]=button(e.visible and "\208\146\208\184\208\180\208\181\208\189 \208\184\208\179\209\128\208\190\208\186\208\176\208\188" or "\208\161\208\186\209\128\209\139\209\130 \208\190\209\130 \208\184\208\179\209\128\208\190\208\186\208\190\208\178",W,function() e.visible=not e.visible draw() end)
  rows[#rows+1]=button(e.targetable and "\208\156\208\190\208\182\208\189\208\190 \208\178\209\139\208\177\208\184\209\128\208\176\209\130\209\140 \209\134\208\181\208\187\209\140\209\142" or "\208\157\208\181\208\187\209\140\208\183\209\143 \208\178\209\139\208\177\208\184\209\128\208\176\209\130\209\140 \209\134\208\181\208\187\209\140\209\142",W,function() e.targetable=not e.targetable draw() end)
  if t.linked_sheet or t.sheet_character then rows[#rows+1]=label("\208\165\208\159 \209\129\208\178\209\143\208\183\208\176\208\189\209\139 \209\129 \208\187\208\184\209\129\209\130\208\190\208\188",W,13,"#A0A6B2") end
 elseif e.source.kind~="player" then
  rows[#rows+1]=label("\208\154\208\190\208\187\208\184\209\135\208\181\209\129\209\130\208\178\208\190 \208\190\209\130\208\180\208\181\208\187\209\140\208\189\209\139\209\133 \209\141\208\186\208\183\208\181\208\188\208\191\208\187\209\143\209\128\208\190\208\178 NPC \194\183 1\226\128\16620",W,13,"#A0A6B2")
  rows[#rows+1]=input("sceneCount",W,"\208\154\208\190\208\187\208\184\209\135\208\181\209\129\209\130\208\178\208\190 NPC")
 end
 rows[#rows+1]=defenseEditor()
 rows[#rows+1]=row({button("\208\158\209\130\208\188\208\181\208\189\208\176",276,function() S.sceneEdit=nil draw() end),gap(),button(t and "\208\161\208\190\209\133\209\128\208\176\208\189\208\184\209\130\209\140 \209\131\209\135\208\176\209\129\209\130\208\189\208\184\208\186\208\176" or "\208\148\208\190\208\177\208\176\208\178\208\184\209\130\209\140 \208\178 \209\129\209\134\208\181\208\189\209\131",276,function()
  if S.pending then return end
  local name=S.draft.sceneName
  if not name or not name:match("%S") then status("\208\146\208\178\208\181\208\180\208\184\209\130\208\181 \208\184\208\188\209\143 \209\131\209\135\208\176\209\129\209\130\208\189\208\184\208\186\208\176") return end
  if t then
   local body={command="update",target=t.id,version=t.version,name=name,visible=e.visible,targetable=e.targetable,defenses=e.defenses}
   if not t.hp_hidden then
   local hp,max,temp=tonumber(S.draft.sceneHP),tonumber(S.draft.sceneMax),tonumber(S.draft.sceneTemp)
   if not hp or not max or not temp or hp%1~=0 or max%1~=0 or temp%1~=0 or hp<0 or max<1 or hp>max or max>1000000 or temp<0 or temp>1000000 then status("\208\159\209\128\208\190\208\178\208\181\209\128\209\140\209\130\208\181 \208\165\208\159: \209\134\208\181\208\187\209\139\208\181 \209\135\208\184\209\129\208\187\208\176, \209\130\208\181\208\186\209\131\209\137\208\184\208\181 \208\189\208\181 \208\177\208\190\208\187\209\140\209\136\208\181 \208\188\208\176\208\186\209\129\208\184\208\188\208\176\208\187\209\140\208\189\209\139\209\133") return end
   body.hp_current=hp body.hp_max=max body.hp_temp=temp
   end
   sendScene(body)
  else
   local count=e.source.kind=="player" and 1 or tonumber(S.draft.sceneCount)
   if not count or count%1~=0 or count<1 or count>20 then status("\208\154\208\190\208\187\208\184\209\135\208\181\209\129\209\130\208\178\208\190 NPC: 1\226\128\16620") return end
   sendScene({command="add",source=e.source.id,count=count,name=name,defenses=e.defenses})
  end
 end,true)})
 return column(rows)
end
local function sceneUI()
 local d=S.scene
 if not d then return label("\208\163\209\135\208\176\209\129\209\130\208\189\208\184\208\186\208\184 \208\183\208\176\208\179\209\128\209\131\208\182\208\176\209\142\209\130\209\129\209\143\226\128\166",W,16) end
 if not d.session then return label("\208\156\208\176\209\129\209\130\208\181\209\128 \208\180\208\190\208\187\208\182\208\181\208\189 \208\183\208\176\208\191\209\131\209\129\209\130\208\184\209\130\209\140 \209\129\208\181\209\129\209\129\208\184\209\142 \208\189\208\176 \209\129\208\176\208\185\209\130\208\181",W,16) end
 if S.sceneEdit and d.master_view then return sceneEditorUI() end
 local C=W-24
 local rows={label("\208\163\209\135\208\176\209\129\209\130\208\189\208\184\208\186\208\184 \209\130\208\181\208\186\209\131\209\137\208\181\208\185 \209\129\209\134\208\181\208\189\209\139",W,20,"#B3A9FF")}
 if d.master_view then
  rows[#rows+1]=button(S.sceneAdding and "\208\161\208\186\209\128\209\139\209\130\209\140 \208\178\209\139\208\177\208\190\209\128 \208\187\208\184\209\129\209\130\208\190\208\178" or "\208\148\208\190\208\177\208\176\208\178\208\184\209\130\209\140 \208\184\208\183 \208\187\208\184\209\129\209\130\208\176",W,function() S.sceneAdding=not S.sceneAdding draw() end,true)
  if S.sceneAdding then
   for _,c in ipairs(characters()) do
    local source=c
    rows[#rows+1]=card({button("+ "..c.name..(c.kind=="npc" and " \194\183 NPC" or " \194\183 \208\152\208\179\209\128\208\190\208\186"),C,function() editScene(nil,source) end)})
   end
  end
 else rows[#rows+1]=label("\208\151\208\176\209\137\208\184\209\130\209\139 \208\184 \208\183\208\180\208\190\209\128\208\190\208\178\209\140\208\181 \208\189\208\176\209\129\209\130\209\128\208\176\208\184\208\178\208\176\208\181\209\130 \208\188\208\176\209\129\209\130\208\181\209\128. \208\165\208\159 \209\134\208\181\208\187\208\181\208\185 \209\129\208\186\209\128\209\139\209\130\209\139.",W,13,"#A0A6B2") end
 local function appendTarget(t, copies)
  local content={label(copies and "\208\155\208\152\208\161\208\162 \208\173\208\154\208\151\208\149\208\156\208\159\208\155\208\175\208\160\208\144" or t.linked_sheet and "\208\155\208\152\208\161\208\162 \208\152\208\147\208\160\208\158\208\154\208\144" or "\208\163\208\167\208\144\208\161\208\162\208\157\208\152\208\154 \208\161\208\166\208\149\208\157\208\171",C,10,"#858D9F"),label(t.name,C,21)}
  if d.master_view then
   content[#content+1]=label(t.hp_hidden and "\208\165\208\159 \209\129\208\186\209\128\209\139\209\130\209\139 \208\178\208\187\208\176\208\180\208\181\208\187\209\140\209\134\208\181\208\188" or "\208\165\208\159 "..fmt(t.hp_current).." / "..fmt(t.hp_max).."    + "..fmt(t.hp_temp).." \208\178\209\128\208\181\208\188\208\181\208\189\208\189\209\139\209\133",C,19,"#B3A9FF")
   content[#content+1]=label((t.visible and "\208\146\208\184\208\180\208\181\208\189 \208\184\208\179\209\128\208\190\208\186\208\176\208\188" or "\208\161\208\186\209\128\209\139\209\130 \208\190\209\130 \208\184\208\179\209\128\208\190\208\186\208\190\208\178").." \194\183 "..(t.targetable and "\208\148\208\190\209\129\209\130\209\131\208\191\208\181\208\189 \208\186\208\176\208\186 \209\134\208\181\208\187\209\140" or "\208\157\208\181\208\187\209\140\208\183\209\143 \208\178\209\139\208\177\209\128\208\176\209\130\209\140 \209\134\208\181\208\187\209\140\209\142"),C,12,"#A0A6B2")
   if copies then
    content[#content+1]=button("\208\158\209\130\208\186\209\128\209\139\209\130\209\140 \208\187\208\184\209\129\209\130",C,function()
     local sheet=rawget(_G,"SLsheet")
     if sheet and type(sheet.openSceneSheet)=="function" then
      sheet.openSceneSheet(copies,t.sheet_character.id)
     else
      status("\208\163\209\129\209\130\208\176\208\189\208\190\208\178\208\184\209\130\208\181 \208\190\208\177\208\189\208\190\208\178\208\187\209\145\208\189\208\189\209\139\208\185 \208\188\208\190\208\180 SessionLab \194\183 \208\187\208\184\209\129\209\130")
     end
    end,true)
   end
   content[#content+1]=row({button("\208\157\208\176\209\129\209\130\209\128\208\190\208\184\209\130\209\140",264,function() editScene(t,nil) end),gap(),button(S.removeTarget==t.id and "\208\159\208\190\208\180\209\130\208\178\208\181\209\128\208\180\208\184\209\130\209\140 \209\131\208\180\208\176\208\187\208\181\208\189\208\184\208\181" or "\208\163\208\177\209\128\208\176\209\130\209\140 \208\184\208\183 \209\129\209\134\208\181\208\189\209\139",264,function()
    if S.removeTarget==t.id then sendScene({command="update",target=t.id,version=t.version,active=false}) else S.removeTarget=t.id draw() end
   end)},C)
  end
  rows[#rows+1]=card(content)
 end
 local groups={}
 for _,t in ipairs(d.targets or {}) do
  if d.master_view and t.sheet_character then
   local group=groups[t.source] or {}
   group[#group+1]=t.sheet_character
   groups[t.source]=group
  end
 end
 for _,t in ipairs(d.targets or {}) do
  appendTarget(t,t.sheet_character and groups[t.source])
 end
 if #(d.targets or {})==0 then rows[#rows+1]=label("\208\146 \209\129\209\134\208\181\208\189\208\181 \208\191\208\190\208\186\208\176 \208\189\208\181\209\130 \209\131\209\135\208\176\209\129\209\130\208\189\208\184\208\186\208\190\208\178",W,14,"#A0A6B2") end
 return column(rows)
end
local function damageUI()
 local d=S.scene
 if not d then return label("\208\151\208\176\208\179\209\128\209\131\208\183\208\186\208\176 \208\177\209\128\208\190\209\129\208\186\208\190\208\178 \208\184 \209\134\208\181\208\187\208\181\208\185\226\128\166",W,16) end
 if not d.session then return label("\208\157\208\181\209\130 \208\176\208\186\209\130\208\184\208\178\208\189\208\190\208\185 \209\129\208\181\209\129\209\129\208\184\208\184",W,16) end
 local rows={label("\208\163\209\128\208\190\208\189 \208\184 \208\187\208\181\209\135\208\181\208\189\208\184\208\181",W,20,"#B3A9FF"),label("\208\146\209\139\208\177\208\181\209\128\208\184\209\130\208\181 \208\177\209\128\208\190\209\129\208\186\208\184 \208\184 \209\134\208\181\208\187\209\140. \208\159\209\128\208\184 \208\191\209\128\208\190\208\188\208\176\209\133\208\181 \209\129\208\189\208\184\208\188\208\184\209\130\208\181 \208\178\209\139\208\177\208\190\209\128 \209\129 \208\177\209\128\208\190\209\129\208\186\208\176.",W,13,"#A0A6B2")}
 local source
 for _,v in ipairs(d.sources or {}) do if v.id==S.damageSource then source=v break end end
 if not source then
  S.damageSource=nil
  for _,v in ipairs(d.sources or {}) do
   local item=v
   rows[#rows+1]=button(v.label.." \194\183 #"..fmt(v.id).." \194\183 "..v.damage_type,W,function() S.damageSource=item.id resetDamage() draw() end)
  end
  if #(d.sources or {})==0 then rows[#rows+1]=label("\208\157\208\181\209\130 \208\177\209\128\208\190\209\129\208\186\208\190\208\178 \209\131\209\128\208\190\208\189\208\176 \208\178 \209\141\209\130\208\190\208\185 \209\129\208\181\209\129\209\129\208\184\208\184. \208\152\209\129\208\191\208\190\208\187\209\140\208\183\209\131\208\185\209\130\208\181 \208\176\209\130\208\176\208\186\209\131 \208\184\208\187\208\184 \208\183\208\176\208\186\208\187\208\184\208\189\208\176\208\189\208\184\208\181 \208\178 \208\187\208\184\209\129\209\130\208\181.",W,14,"#A0A6B2") end
  return column(rows)
 end
 local healing=source.effect=="healing" or source.damage_type=="healing" or source.damage_type=="heal" or source.damage_type=="\208\187\208\181\209\135\208\181\208\189\208\184\208\181" or source.damage_type=="\208\184\209\129\209\134\208\181\208\187\208\181\208\189\208\184\208\181"
 rows[#rows+1]=button("\208\148\209\128\209\131\208\179\208\190\208\185 \208\177\209\128\208\190\209\129\208\190\208\186 \194\183 "..source.label,W,function() S.damageSource=nil resetDamage() draw() end)
 local used,spent={},{}
 for _,a in ipairs(d.applications or {}) do
  if a.source_event==source.id then
   used[a.part_index]=used[a.part_index] or {} used[a.part_index][a.target]=true
   for _,p in ipairs(source.parts or {}) do if p.index==a.part_index and p.roll and not healing then spent[p.index]=true end end
  end
 end
 if S.damageParts==nil then
  S.damageParts={}
  for _,p in ipairs(source.parts or {}) do if not spent[p.index] then S.damageParts[p.index]=true break end end
 end
 local function restrictTargets()
  local attack=false
  for _,p in ipairs(source.parts or {}) do if S.damageParts[p.index] and p.roll and not healing then attack=true end end
  if attack then
   local first
   for _,t in ipairs(d.targets or {}) do if S.damageTargets[t.id] then first=t.id break end end
   S.damageTargets=first and {[first]=true} or {}
  end
 end
 if #(source.parts or {})>1 then
  rows[#rows+1]=row({button("\208\146\209\139\208\177\209\128\208\176\209\130\209\140 \208\178\209\129\208\181",276,function()
   if S.pending then return end
   S.damageParts={} for _,p in ipairs(source.parts) do if not spent[p.index] then S.damageParts[p.index]=true end end
   restrictTargets() draw()
  end),gap(),button("\208\161\208\189\209\143\209\130\209\140 \208\178\209\139\208\177\208\190\209\128",276,function() if S.pending then return end S.damageParts={} draw() end)})
  for _,p in ipairs(source.parts) do
   local part=p
   local title="\208\145\209\128\208\190\209\129\208\190\208\186 "..fmt(p.index+1)..(not healing and p.roll and " \194\183 \208\159\208\190\208\191\208\176\208\180\208\176\208\189\208\184\208\181: "..fmt(p.roll.total) or "")..(not healing and p.save and " \194\183 \208\161\208\155 \209\129\208\191\208\176\209\129\208\177\209\128\208\190\209\129\208\186\208\176: "..fmt(p.save.dc) or "").." \194\183 "..fmt(p.damage.total)..(healing and " \208\187\208\181\209\135\208\181\208\189\208\184\209\143" or " \209\131\209\128\208\190\208\189\208\176")
   if spent[p.index] then rows[#rows+1]=label(title.." \194\183 \209\131\208\182\208\181 \208\191\209\128\208\184\208\188\208\181\208\189\209\145\208\189",W,13,"#858D9F")
   else rows[#rows+1]=button((S.damageParts[p.index] and "[X] " or "[ ] ")..title,W,function()
    if S.pending then return end
    S.damageParts[part.index]=not S.damageParts[part.index] restrictTargets() draw()
   end,S.damageParts[p.index]) end
  end
 end
 local chosen={} local attack=false local total=0
 for _,p in ipairs(source.parts or {}) do
  if S.damageParts[p.index] and not spent[p.index] then chosen[#chosen+1]=p total=total+p.damage.total if p.roll and not healing then attack=true end end
 end
 if #chosen==0 then rows[#rows+1]=label("\208\146\209\139\208\177\208\181\209\128\208\184\209\130\208\181 \208\189\208\181\208\191\209\128\208\184\208\188\208\181\208\189\209\145\208\189\208\189\209\139\208\181 \208\177\209\128\208\190\209\129\208\186\208\184",W,16,"#A0A6B2") return column(rows) end
 if #(source.parts or {})==1 and not healing and chosen[1].roll then rows[#rows+1]=label("\208\157\208\176 \208\191\208\190\208\191\208\176\208\180\208\176\208\189\208\184\208\181: "..fmt(chosen[1].roll.total),W,18,"#B3A9FF") end
 if #(source.parts or {})==1 and not healing and chosen[1].save then rows[#rows+1]=label("\208\161\208\155 \209\129\208\191\208\176\209\129\208\177\209\128\208\190\209\129\208\186\208\176: "..fmt(chosen[1].save.dc),W,18,"#B3A9FF") end
 for _,p in ipairs(chosen) do for _,effect in ipairs(p.effects or {}) do rows[#rows+1]=label("\208\145\209\128\208\190\209\129\208\190\208\186 "..fmt(p.index+1).." \194\183 "..effect.name.." "..(effect.sign==-1 and "\226\136\146" or "+")..fmt(effect.roll.total).." \194\183 "..effect.damage_type..(effect.frequency=="turn" and " \194\183 \209\128\208\176\208\183 \208\183\208\176 \209\133\208\190\208\180" or ""),W,13,"#B3A9FF") end end
 rows[#rows+1]=label((healing and "\208\146\208\190\209\129\209\129\209\130\208\176\208\189\208\190\208\178\208\187\208\181\208\189\208\184\208\181 \208\165\208\159: " or "\208\163\209\128\208\190\208\189 \208\180\208\190 \208\183\208\176\209\137\208\184\209\130\209\139: ")..fmt(total).." \194\183 \208\177\209\128\208\190\209\129\208\186\208\190\208\178: "..#chosen,W,16)
 local ids={} local complete=true
 for _,t in ipairs(d.targets or {}) do
  local available=(t.targetable or d.master_view) and (not source.effect_target or source.effect_target==t.id)
  for _,p in ipairs(chosen) do if used[p.index] and used[p.index][t.id] then available=false end end
  if available then
   local target=t local selected=S.damageTargets[t.id]
   local content={} local C=W-24
   content[#content+1]=button((selected and "[X] " or "[ ] ")..t.name,C,function()
    if S.pending then return end
    if attack and not selected then S.damageTargets={} end
    S.damageTargets[target.id]=not selected draw()
   end,selected)
   if selected then
    ids[#ids+1]=t.id
    for _,p in ipairs(chosen) do
     local part=p
     if not healing and p.save then
      local o=(S.damageOutcomes[p.index] or {})[t.id] or {}
      if o.save_outcome~="failure" and o.save_outcome~="success" then complete=false end
      if #chosen>1 then content[#content+1]=label("\208\145\209\128\208\190\209\129\208\190\208\186 "..fmt(p.index+1).." \194\183 \208\161\208\155 "..fmt(p.save.dc),C,13,"#B3A9FF") end
      local function outcome(value)
       if S.pending then return end
       S.damageOutcomes[part.index]=S.damageOutcomes[part.index] or {}
       S.damageOutcomes[part.index][target.id]={save_outcome=value} draw()
      end
      content[#content+1]=row({button((o.save_outcome=="failure" and "> " or "").."\208\157\208\181 \208\191\209\128\208\190\209\136\209\145\208\187",264,function() outcome("failure") end,o.save_outcome=="failure"),gap(),button((o.save_outcome=="success" and "> " or "").."\208\159\209\128\208\190\209\136\209\145\208\187",264,function() outcome("success") end,o.save_outcome=="success")},C)
     end
     for _,effect in ipairs(p.effects or {}) do
      local eff=effect local current=(S.damageOutcomes[p.index] or {})[target.id] or {}
      local enabled=current.effects
      if enabled==nil then enabled={} for _,v in ipairs(p.effects) do enabled[#enabled+1]=v.id end end
      local checked=false for _,id in ipairs(enabled) do if id==effect.id then checked=true end end
      content[#content+1]=button((checked and "[X] " or "[ ] ").."\208\145\209\128\208\190\209\129\208\190\208\186 "..fmt(p.index+1).." \194\183 "..effect.name,C,function()
       if S.pending then return end
       local nextIds={} for _,id in ipairs(enabled) do if id~=eff.id then nextIds[#nextIds+1]=id end end
       if not checked then nextIds[#nextIds+1]=eff.id end
       S.damageOutcomes[part.index]=S.damageOutcomes[part.index] or {}
       S.damageOutcomes[part.index][target.id]=S.damageOutcomes[part.index][target.id] or {}
       S.damageOutcomes[part.index][target.id].effects=nextIds draw()
      end,checked)
     end
    end
   end
   rows[#rows+1]=card(content,W,selected)
  end
 end
 if #ids>0 and complete and not S.pending then
  local batch={}
  for _,p in ipairs(chosen) do
   local outcomes={}
   for _,id in ipairs(ids) do
    local o={}
    for k,v in pairs((S.damageOutcomes[p.index] or {})[id] or {}) do o[k]=v end
    if not healing and p.roll then o.hit=true end
    outcomes[tostring(id)]=o
   end
   batch[#batch+1]={part_index=p.index,targets=ids,outcomes=outcomes}
  end
  local text=(healing and "\208\146\209\139\208\187\208\181\209\135\208\184\209\130\209\140 \194\183 " or "\208\157\208\176\208\189\208\181\209\129\209\130\208\184 \209\131\209\128\208\190\208\189 \194\183 ")..#ids.." \209\134\208\181\208\187\208\181\208\185"..(#batch>1 and " \194\183 \208\177\209\128\208\190\209\129\208\186\208\190\208\178: "..#batch or "")
  rows[#rows+1]=button(text,W,function()
   local body={command="damage",source_event=source.id}
   if #batch==1 then for k,v in pairs(batch[1]) do body[k]=v end else body.parts=batch end
   sendScene(body)
  end,true)
 else rows[#rows+1]=label(S.pending and "\208\151\208\176\208\191\209\128\208\190\209\129 \208\178\209\139\208\191\208\190\208\187\208\189\209\143\208\181\209\130\209\129\209\143\226\128\166" or (healing and "\208\146\209\139\208\177\208\181\209\128\208\184\209\130\208\181, \208\186\208\190\208\179\208\190 \208\178\209\139\208\187\208\181\209\135\208\184\209\130\209\140 \194\183 \208\189\208\181 \208\178\209\139\209\136\208\181 \208\188\208\176\208\186\209\129\208\184\208\188\209\131\208\188\208\176 \208\165\208\159" or "\208\146\209\139\208\177\208\181\209\128\208\184\209\130\208\181 \208\180\208\190\209\129\209\130\209\131\208\191\208\189\209\139\208\181 \209\134\208\181\208\187\208\184 \208\184 \208\184\209\129\209\133\208\190\208\180\209\139 \209\129\208\191\208\176\209\129\208\177\209\128\208\190\209\129\208\186\208\190\208\178, \208\181\209\129\208\187\208\184 \208\190\208\189\208\184 \208\181\209\129\209\130\209\140"),W,14,"#A0A6B2") end
 for _,a in ipairs(d.applications or {}) do
  if a.source_event==source.id and S.damageParts[a.part_index] then rows[#rows+1]=label("\208\159\209\128\208\184\208\188\208\181\208\189\208\181\208\189\208\190 \226\134\146 "..a.target_name,W,13,"#A0A6B2") end
 end
 return column(rows)
end

local function renderBody()
 if not S.body then return end
 if S.compact then S.body.children={} return end
 if not S.data then S.body.children={label("\208\159\208\190\208\180\208\186\208\187\209\142\209\135\208\181\208\189\208\184\208\181 \208\186 \208\186\208\190\208\188\208\189\208\176\209\130\208\181...",W,16)} return end
 if S.setup and S.data.master_view then
  -- Keep inputs alive during polling; selected counts update in a separate host.
  if not S.setupHost then S.body.children={setupUI()} end return
 end
 S.setupHost=nil
 S.body.children={S.tab=="scene" and sceneUI() or S.tab=="damage" and damageUI() or S.tab=="table" and tableUI() or trackerUI()}
end
draw=function()
 if S.title then S.title.text=currentText() end
 if S.round then local t=S.data and S.data.initiative or {} S.round.text="\208\160\208\176\209\131\208\189\208\180 "..fmt(t.round_number or 0).." \194\183 "..(t.running and "\208\145\208\190\208\185" or "\208\159\208\176\209\131\208\183\208\176") end
 if S.modeButton then S.modeButton.text=S.preview and "\208\160\208\181\208\182\208\184\208\188 \208\188\208\176\209\129\209\130\208\181\209\128\208\176" or "\208\146\208\184\208\180 \208\184\208\179\209\128\208\190\208\186\208\176" end
 renderBody()
end
closeWindow=function()
 S.active=false S.run=S.run+1 S.reading=false S.sceneReading=false S.pending=nil
 local win=S.window S.window=nil
 S.body=nil S.title=nil S.round=nil S.status=nil S.modeButton=nil S.setupHost=nil
 if win then win:DestroySelf() end
end
buildWindow=function()
 S.modeButton=nil S.setupHost=nil
 local screenHeight=720
 if dmhub.screenDimensions then screenHeight=tonumber(dmhub.screenDimensions.y) or 720 end
 local bodyHeight=math.min(360,math.max(100,screenHeight-350))
 local compact=S.compact local windowColor=compact and "#101217e8" or "#101217ff" local width=compact and 400 or 584 local inner=width-24
 S.title=label(currentText(),inner,compact and 19 or 24,"#B3A9FF")
 S.round=label("",inner,14,"#A0A6B2")
 local master=S.data and S.data.master_view
 local expandWidth=compact and (master and 120 or 184) or (master and 176 or 276)
 local closeWidth=compact and (master and 104 or 184) or (master and 176 or 276)
 local buttons={button(compact and "\208\160\208\176\208\183\208\178\208\181\209\128\208\189\209\131\209\130\209\140" or "\208\161\208\178\208\181\209\128\208\189\209\131\209\130\209\140",expandWidth,function() S.compact=not S.compact buildWindow() end),gap()}
 if master then
  buttons[#buttons+1]=button("\208\161\208\187\208\181\208\180\209\131\209\142\209\137\208\184\208\185 \209\133\208\190\208\180",compact and 136 or 192,function() initiative("next") end,true)
  buttons[#buttons+1]=gap()
 end
 buttons[#buttons+1]=button("\208\151\208\176\208\186\209\128\209\139\209\130\209\140",closeWidth,closeWindow)
 local top={label("SESSIONLAB \194\183 "..(compact and "\208\152\208\157\208\152\208\166\208\152\208\144\208\162\208\152\208\146\208\144" or "\208\154\208\158\208\156\208\157\208\144\208\162\208\144"),inner,11,"#9085FF"),S.title,S.round,row(buttons,inner),button("\208\158\209\132\208\190\209\128\208\188\208\187\208\181\208\189\208\184\208\181",inner,sltheme.open)}
 if not compact then
  if S.data then top[#top+1]=label((S.data.campaign_name or "").." \194\183 "..(S.data.session and S.data.session.name or "\208\157\208\181\209\130 \208\176\208\186\209\130\208\184\208\178\208\189\208\190\208\185 \209\129\208\181\209\129\209\129\208\184\208\184"),W,13,"#A0A6B2") end
  local nav={button("\208\151\208\176 \209\129\209\130\208\190\208\187\208\190\208\188",132,function() S.tab="table" S.setup=false buildWindow() end,S.tab=="table"),gap(),button("\208\152\208\189\208\184\209\134\208\184\208\176\209\130\208\184\208\178\208\176",132,function() S.tab="initiative" S.setup=false buildWindow() end,S.tab=="initiative")}
  if S.data and S.data.role=="dm" then
   S.modeButton=button(S.preview and "\208\160\208\181\208\182\208\184\208\188 \208\188\208\176\209\129\209\130\208\181\209\128\208\176" or "\208\146\208\184\208\180 \208\184\208\179\209\128\208\190\208\186\208\176",280,function() S.preview=not S.preview S.scene=nil S.sceneHash=nil S.sceneEdit=nil S.sceneReading=false S.data=nil S.hash=nil S.setup=false S.selected={} S.setupHost=nil buildWindow() refresh() end)
   nav[#nav+1]=gap() nav[#nav+1]=S.modeButton
  end
  top[#top+1]=row(nav)
  top[#top+1]=row({button("\208\163\209\135\208\176\209\129\209\130\208\189\208\184\208\186\208\184",276,function() S.tab="scene" S.setup=false S.sceneEdit=nil buildWindow() refreshScene() end,S.tab=="scene"),gap(),button("\208\163\209\128\208\190\208\189 / \208\187\208\181\209\135\208\181\208\189\208\184\208\181",276,function() S.tab="damage" S.setup=false S.sceneEdit=nil buildWindow() refreshScene() end,S.tab=="damage")})
  S.status=label(S.msg,W,12,"#A0A6B2") top[#top+1]=S.status
  if S.pending and not S.pending.sending then
   top[#top+1]=row({button("\208\159\208\190\208\178\209\130\208\190\209\128\208\184\209\130\209\140 \208\183\208\176\208\191\209\128\208\190\209\129",276,transmit),gap(),button("\208\159\209\128\208\190\208\178\208\181\209\128\208\184\209\130\209\140 \209\129\208\190\209\129\209\130\208\190\209\143\208\189\208\184\208\181",276,function() S.pending=nil S.hash=nil refresh() end)})
  end
  S.body=gui.Panel{width=W,height=bodyHeight,flow="vertical",vscroll=true,hpad=0,vpad=0,hmargin=0,vmargin=0,blocksGameInteraction=false,children={}}
  top[#top+1]=S.body
 else
  S.body=nil S.modeButton=nil S.status=label(S.msg,inner,11,"#A0A6B2") top[#top+1]=S.status
  if S.pending and not S.pending.sending then top[#top+1]=button("\208\159\208\190\208\178\209\130\208\190\209\128\208\184\209\130\209\140 \208\183\208\176\208\191\209\128\208\190\209\129",inner,transmit) end
 end
 local win
 win=gui.Panel{width=width,height="auto",flow="vertical",floating=true,halign="center",valign="top",x=S.x,y=S.y,hpad=12,vpad=8,
  bgimage="panels/square.png",bgcolor=windowColor,opacity=1,classes={"slr-window"},blocksGameInteraction=not compact,draggable=true,constrainToScreen=true,
  styles={
   {selectors={"slr-window"},priority=100,bgimage="panels/square.png",bgcolor=windowColor,opacity=1,cornerRadius=12,borderWidth=1,borderColor="#303642ff"},
   {selectors={"slr-card"},priority=100,bgimage="panels/square.png",bgcolor="#1A1E26ff",opacity=1,cornerRadius=9,borderWidth=1,borderColor="#303642ff"},
   {selectors={"slr-current"},priority=100,bgimage="panels/square.png",bgcolor="#26243Dff",opacity=1,cornerRadius=9,borderWidth=2,borderColor="#9085FFff"},
   {selectors={"slr-button"},priority=100,bgimage="panels/square.png",bgcolor="#232833ff",cornerRadius=6,borderWidth=1,borderColor="#303642ff",color="#F4F5F7",hpad=0,vpad=0,hmargin=0},
   {selectors={"slr-accent"},priority=100,bgimage="panels/square.png",bgcolor="#695CF5ff",cornerRadius=6,borderWidth=1,borderColor="#9085FFff",color="#FFFFFF",hpad=0,vpad=0,hmargin=0},
   {selectors={"slr-button","hover"},priority=110,bgcolor="#303747ff",borderColor="#606B82ff"},
   {selectors={"slr-accent","hover"},priority=110,bgcolor="#8071FFff"},
   {selectors={"slr-input"},priority=100,bgimage="panels/square.png",bgcolor="#101217ff",cornerRadius=6,borderWidth=1,borderColor="#303642ff",color="#F4F5F7"},
  },
  drag=function(e) S.x=e.xdrag S.y=e.ydrag e.x=S.x e.y=S.y end,
  destroy=function() if S.window==win then S.window=nil S.active=false S.run=S.run+1 S.body=nil S.title=nil S.round=nil S.status=nil S.modeButton=nil S.setupHost=nil end end,
  children=top}
 local previous=S.window S.window=win if previous then previous:DestroySelf() end
 local hud=rawget(_G,"GameHud") local host=hud and hud.instance and hud.instance.dialogWorldPanel
 if not host then S.window=nil win:DestroySelf() status("\208\158\209\130\208\186\209\128\208\190\208\185\209\130\208\181 \208\184\208\179\209\128\208\190\208\178\208\190\208\185 \209\129\209\130\208\190\208\187 DMHub \208\184 \208\191\208\190\208\191\209\128\208\190\208\177\209\131\208\185\209\130\208\181 \209\129\208\189\208\190\208\178\208\176") return false end
 host:AddChild(win) draw() return true
end


start=function()
 if S.active then return end
 if not connection.get(URL,TOKEN) then status("\208\159\208\190\208\180\208\186\208\187\209\142\209\135\208\184\209\130\208\181 \208\187\208\184\209\135\208\189\209\139\208\185 \208\186\208\187\209\142\209\135 \209\135\208\181\209\128\208\181\208\183 /slconnect") connection.open(URL) return end
 S.active=true S.run=S.run+1 S.reading=false S.sceneReading=false local run=S.run
 refresh()
 local function tick()
  if not active() or S.run~=run then return end
  refresh()
  dmhub.Schedule(INTERVAL,tick)
 end
 dmhub.Schedule(INTERVAL,tick)
end
connection.onChange("room",URL,function()
 local restart=S.active or S.window~=nil
 S.active=false S.run=S.run+1 S.reading=false S.sceneReading=false S.pending=nil
 S.data=nil S.hash=nil S.scene=nil S.sceneHash=nil S.sceneEdit=nil S.confirm=nil S.damageSource=nil
 S.setup=false S.setupHost=nil S.selected={} S.counts={} S.folders={} S.draft={name="",bonus="0",count="1"}
 resetDamage()
 draw()
 if restart then start() end
end)
openWindow=function()
 if S.window then return end
 if not buildWindow() then return end
 start()
end
S.openDamage=function(eventId)
 S.sceneEpoch=(S.sceneEpoch or 0)+1
 S.tab="damage" S.compact=false S.setup=false S.sceneEdit=nil S.scene=nil S.sceneHash=nil S.damageSource=eventId resetDamage()
 if S.window then buildWindow() else openWindow() end
 refreshScene()
end
Commands.slroom=function(args)
 local cmd=tostring(args or ""):lower():match("^%s*(.-)%s*$")
 if cmd=="close" or cmd=="stop" then closeWindow()
 elseif cmd=="refresh" then refresh()
 else openWindow() end
end
if type(Commands.RegisterMacro)=="function" then
 Commands.RegisterMacro{name="slroom",summary="SessionLab room and initiative",command=Commands.slroom}
end
DockablePanel.Register{name="SessionLab \194\183 \208\186\208\190\208\188\208\189\208\176\209\130\208\176",minWidth=300,maxWidth=420,vscroll=true,content=function()
 local launch=gui.Label{text="SUBSessionLab \194\183 \208\184\208\189\208\184\209\134\208\184\208\176\209\130\208\184\208\178\208\176",width=264,height="auto",fontSize=14,color="#A0A6B2",interactable=false,vmargin=3}
 S.launchStatus=launch
 return gui.Panel{width=288,height="auto",flow="vertical",halign="center",bgimage="panels/square.png",bgcolor="#101217ff",hpad=12,vpad=12,
  children={gui.Label{text="SessionLab \194\183 \208\184\208\189\208\184\209\134\208\184\208\176\209\130\208\184\208\178\208\176",width=264,height="auto",fontSize=23,color="#9085FF",interactable=false,vmargin=3},launch,
   gui.Button{text="\208\158\209\130\208\186\209\128\209\139\209\130\209\140 \208\186\208\190\208\188\208\189\208\176\209\130\209\131",width=260,height=34,fontSize=13,color="#F4F5F7",hoverCursor="default",vmargin=3,hmargin=2,
    bgimage="panels/square.png",bgcolor="#695CF5ff",cornerRadius=6,borderWidth=1,borderColor="#9085FFff",
    styles={{selectors={"hover"},bgcolor="#8071FFff"}},press=function() openWindow() end}},
  destroy=function() if S.launchStatus==launch then S.launchStatus=nil end end}
end}
print("SessionLab room loaded \194\183 /slroom")
-- End.
