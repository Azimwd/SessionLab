-- ASCII installable source.
-- SessionLab / DMHub bridge. Keep your campaign token private.
local URL = "https://sessionlab.up.railway.app"
local TOKEN = "PASTE_NEW_TOKEN_HERE"
local PERSONAL_TOKEN = "PASTE_PERSONAL_SHEET_TOKEN_HERE"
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


-- Small bounded visual simulation; never computes an authoritative dice result.
local dicePhysics = {}
local meshes={}
function dicePhysics.mesh(sides)
    if meshes[sides] then return meshes[sides] end
    local vertices={}
    local function v(x,y,z) vertices[#vertices+1]={x,y,z} end
    local phi=(1+math.sqrt(5))/2
    if sides==4 then
        v(1,1,1) v(1,-1,-1) v(-1,1,-1) v(-1,-1,1)
    elseif sides==8 then
        v(1,0,0) v(-1,0,0) v(0,1,0) v(0,-1,0) v(0,0,1) v(0,0,-1)
    elseif sides==20 then
        for _,a in ipairs({-1,1}) do for _,b in ipairs({-1,1}) do
            v(0,a,b*phi) v(a,b*phi,0) v(b*phi,0,a)
        end end
    elseif sides==12 then
        for _,a in ipairs({-1,1}) do for _,b in ipairs({-1,1}) do
            for _,c in ipairs({-1,1}) do v(a,b,c) end
            v(0,a/phi,b*phi) v(a/phi,b*phi,0) v(b*phi,0,a/phi)
        end end
    elseif sides==10 or sides==100 then
        v(0,0,1.35) v(0,0,-1.35)
        for i=0,9 do local a=i*math.pi/5 v(math.cos(a),math.sin(a),i%2==0 and .25 or -.25) end
    else
        for _,a in ipairs({-1,1}) do for _,b in ipairs({-1,1}) do for _,c in ipairs({-1,1}) do v(a,b,c) end end end
    end
    local radius=0
    for _,p in ipairs(vertices) do radius=math.max(radius,math.sqrt(p[1]^2+p[2]^2+p[3]^2)) end
    for _,p in ipairs(vertices) do for k=1,3 do p[k]=p[k]/radius end end
    local edges={}
    if sides==10 or sides==100 then
        for i=3,12 do edges[#edges+1]={i,i==12 and 3 or i+1} edges[#edges+1]={i,i%2==1 and 1 or 2} end
    else
        local shortest=10
        for i,p in ipairs(vertices) do for j=i+1,#vertices do local q=vertices[j]
            local distance=(p[1]-q[1])^2+(p[2]-q[2])^2+(p[3]-q[3])^2
            shortest=math.min(shortest,distance)
        end end
        for i,p in ipairs(vertices) do for j=i+1,#vertices do local q=vertices[j]
            local distance=(p[1]-q[1])^2+(p[2]-q[2])^2+(p[3]-q[3])^2
            if distance<shortest*1.01 then edges[#edges+1]={i,j} end
        end end
    end
    meshes[sides]={vertices=vertices,edges=edges}
    return meshes[sides]
end

function dicePhysics.project(point, die)
    local x,y,z=point[1],point[2],point[3]
    local s,c=math.sin(die.rx),math.cos(die.rx) y,z=y*c-z*s,y*s+z*c
    s,c=math.sin(die.ry),math.cos(die.ry) x,z=x*c+z*s,-x*s+z*c
    s,c=math.sin(die.rz),math.cos(die.rz) x,y=x*c-y*s,x*s+y*c
    local perspective=1/(1+z*.2)
    return x*die.r*perspective,y*die.r*perspective,z
end

function dicePhysics.step(dice,dt,width,height)
    for _,d in ipairs(dice) do
        d.age=d.age+dt
        d.vz=d.vz-580*dt
        d.x,d.y,d.z=d.x+d.vx*dt,d.y+d.vy*dt,d.z+d.vz*dt
        if d.z<0 then
            d.z=0 d.vz=math.abs(d.vz)>.8 and math.abs(d.vz)*.43 or 0
            d.vx,d.vy=d.vx*.83,d.vy*.83
        end
        if d.x<d.r or d.x>width-d.r then d.x=math.max(d.r,math.min(width-d.r,d.x)) d.vx=-d.vx*.72 end
        if d.y<d.r or d.y>height-d.r then d.y=math.max(d.r,math.min(height-d.r,d.y)) d.vy=-d.vy*.72 end
        d.vx,d.vy=d.vx*.989,d.vy*.989
        local spin=math.max(.1,math.abs(d.vx)+math.abs(d.vy)+math.abs(d.vz))*.015
        d.rx,d.ry,d.rz=d.rx+spin*dt,d.ry+spin*dt*.8,d.rz+spin*dt*.6
    end
    for i,a in ipairs(dice) do for j=i+1,#dice do local b=dice[j]
        local dx,dy=b.x-a.x,b.y-a.y local distance=math.sqrt(dx*dx+dy*dy)
        local contact=a.r+b.r
        if distance<contact and math.abs(a.z-b.z)<contact and distance>.001 then
            local nx,ny=dx/distance,dy/distance
            local overlap=(contact-distance)/2
            a.x,a.y=a.x-nx*overlap,a.y-ny*overlap b.x,b.y=b.x+nx*overlap,b.y+ny*overlap
            local velocity=(b.vx-a.vx)*nx+(b.vy-a.vy)*ny
            if velocity<0 then
                local impulse=-velocity*.76
                a.vx,a.vy=a.vx-impulse*nx,a.vy-impulse*ny b.vx,b.vy=b.vx+impulse*nx,b.vy+impulse*ny
            end
        end
    end end
    for _,d in ipairs(dice) do
        d.x=math.max(d.r,math.min(width-d.r,d.x))
        d.y=math.max(d.r,math.min(height-d.r,d.y))
    end
end

local diceFX={phase="idle",dice={},pending={},seen={},epoch=0}
local previousFX=rawget(_G,"SessionLabDiceFXV1")
if previousFX and previousFX.close then
    previousFX.close()
    if previousFX.settingsWindow and previousFX.settingsWindow.valid~=false then previousFX.settingsWindow:DestroySelf() end
end
rawset(_G,"SessionLabDiceFXV1",diceFX)
local PREF="sessionlab_dice_visual_v1"
local defaults={enabled=true,others=true,auto=true,idle=.9,width=480,x=0,y=0,color="#f6edb8",ink="#262522",size=24,duration=2.6}
if type(dmhub.RegisterSetting)=="function" then pcall(dmhub.RegisterSetting,{id=PREF,storage="pergamepreference",default=defaults}) end
local saved=type(dmhub.GetSettingValue)=="function" and dmhub.GetSettingValue(PREF)
local prefs={}
for key,value in pairs(defaults) do
    prefs[key]=value
    if type(saved)=="table" and saved[key]~=nil then prefs[key]=saved[key] end
end
local function clamp(n,low,high) return math.max(low,math.min(high,tonumber(n) or low)) end
prefs.width=clamp(prefs.width,320,720) prefs.size=clamp(prefs.size,18,32)
prefs.x=clamp(tonumber(prefs.x) or 0,-4000,4000) prefs.y=clamp(tonumber(prefs.y) or 0,-4000,4000)
prefs.duration=clamp(prefs.duration,1.2,4) prefs.idle=clamp(prefs.idle,.5,2)
local function validColor(s) return type(s)=="string" and s:match('^#%x%x%x%x%x%x$') end
if not validColor(prefs.color) then prefs.color=defaults.color end
if not validColor(prefs.ink) then prefs.ink=defaults.ink end
local function save() if type(dmhub.SetSettingValue)=="function" then dmhub.SetSettingValue(PREF,prefs) end end
function diceFX.options() return prefs end
local draw,show,nextEvent
local atan2=math.atan2 or function(y,x) return math.atan(y,x) end
local function host()
    local hud=rawget(_G,"gamehud") or (rawget(_G,"GameHud") or {}).instance
    return hud and hud.dialogWorldPanel
end
local function label(text,w,size)
    return gui.Label{text=text,width=w,height="auto",fontSize=size or 12,color="#f4f5f7",textWrap=true,interactable=false,vmargin=3}
end
local function button(text,w,fn)
    return gui.Button{text=text,width=w,height=30,fontSize=12,color="#f4f5f7",bgimage="panels/square.png",bgcolor="#232833",borderWidth=1,borderColor="#303642",cornerRadius=3,press=fn,hmargin=2,vmargin=2}
end
local function row(children,w)
    return gui.Panel{width=w,height="auto",flow="horizontal",children=children,hpad=0,vpad=0,hmargin=0,vmargin=0}
end
function diceFX.close()
    diceFX.epoch=diceFX.epoch+1 diceFX.phase="idle" diceFX.preview=false diceFX.collapsed=false diceFX.dice={} diceFX.pending={}
    local win=diceFX.window diceFX.window=nil diceFX.stage=nil
    if win and win.valid~=false then win:DestroySelf() end
end
function diceFX.reset()
    diceFX.close()
    diceFX.resultText=nil diceFX.seen={} diceFX.hidden=false diceFX.suppressConfirm=false
end
function diceFX.dismiss()
    local waiting=diceFX.preview
    diceFX.close()
    diceFX.suppressConfirm=waiting
end
function diceFX.cancel()
    diceFX.epoch=diceFX.epoch+1 diceFX.preview=false diceFX.phase="idle" diceFX.dice={} diceFX.pending={}
    if diceFX.stage and diceFX.stage.valid~=false then diceFX.stage.thinkTime=nil diceFX.stage.children={} end
end
local function width()
    local max=720
    pcall(function() max=math.max(320,dmhub.screenDimensions.x-40) end)
    return clamp(prefs.width,320,max)
end
local function resetNodes()
    if not diceFX.stage then return end
    diceFX.stage.children={}
    for _,d in ipairs(diceFX.dice) do
        d.lines={}
        d.shadow=gui.Panel{slThemeIgnore=true,width=d.r*1.7,height=7,floating=true,halign="left",valign="top",
            bgimage="panels/square.png",bgcolor="#000000",opacity=.18,cornerRadius=8,interactable=false}
        diceFX.stage:AddChild(d.shadow)
        for _ in ipairs(dicePhysics.mesh(d.sides).edges) do
            local line=gui.Panel{slThemeIgnore=true,width=1,height=1.6,floating=true,halign="left",valign="top",
                bgimage="panels/square.png",bgcolor=prefs.color,interactable=false}
            d.lines[#d.lines+1]=line diceFX.stage:AddChild(line)
        end
        d.face=gui.Label{slThemeIgnore=true,text="D"..d.sides,width=38,height=24,fontSize=12,bold=true,
            floating=true,halign="left",valign="top",textAlignment="center",interactable=false,
            bgimage="panels/square.png",bgcolor=prefs.color,color=prefs.ink,cornerRadius=3}
        diceFX.stage:AddChild(d.face)
    end
end
draw=function()
    if not diceFX.stage or diceFX.collapsed then return end
    for _,d in ipairs(diceFX.dice) do
        local mesh=dicePhysics.mesh(d.sides) local points={}
        for i,p in ipairs(mesh.vertices) do points[i]={dicePhysics.project(p,d)} end
        for i,edge in ipairs(mesh.edges) do
            local a,b=points[edge[1]],points[edge[2]] local dx,dy=b[1]-a[1],b[2]-a[2]
            local style=d.lines[i].selfStyle
            style.x=d.x+(a[1]+b[1])/2-math.sqrt(dx*dx+dy*dy)/2
            style.y=d.y-d.z+(a[2]+b[2])/2
            style.width=math.max(1,math.sqrt(dx*dx+dy*dy))
            style.rotate=atan2(dy,dx)*180/math.pi
            style.bgcolor=sltheme.name()=="light" and prefs.ink or prefs.color
            style.opacity=(a[3]+b[3]>0 and .4 or 1)*(d.kept==false and .35 or 1)
        end
        d.face.selfStyle.x=d.x-19 d.face.selfStyle.y=d.y-d.z-12
        d.face.selfStyle.rotate=d.rz*180/math.pi%360
        d.face.selfStyle.opacity=d.kept==false and .5 or 1
        d.shadow.selfStyle.x=d.x-d.r*.85 d.shadow.selfStyle.y=d.y+10
        d.shadow.selfStyle.opacity=.2/(1+d.z/50)
    end
end
sltheme.onChange("dice",function() draw() end)
local function resize(delta)
    prefs.width=clamp(width()+delta,320,720) save()
    if diceFX.window then
        diceFX.window.selfStyle.width=width()
        diceFX.stage.selfStyle.width=width()-24
        diceFX.heading.selfStyle.width=width()-24
        diceFX.footer.selfStyle.width=width()-24
    end
end
show=function()
    if not prefs.enabled or diceFX.hidden then return false end
    if diceFX.window and diceFX.window.valid~=false then return true end
    local parent=host() if not parent then return false end
    local w=width()
    diceFX.heading=label("\208\145\209\128\208\190\209\129\208\190\208\186 \208\186\209\131\208\177\208\184\208\186\208\190\208\178",w-24,16)
    diceFX.footer=label("",w-24,12)
    local stage=gui.Panel{width=w-24,height=220,flow="none",halign="center",clip=true,
        bgimage="panels/square.png",bgcolor="#101217",borderWidth=1,borderColor="#303642",cornerRadius=3,
        think=function(element)
            if diceFX.phase=="idle" then element.thinkTime=nil return end
            if diceFX.phase=="preview" then
                for _,d in ipairs(diceFX.dice) do d.rx=d.rx+.05 d.ry=d.ry+.07 d.rz=d.rz+.03 end
                draw() return
            end
            dicePhysics.step(diceFX.dice,1/30,width()-24,200)
            diceFX.elapsed=diceFX.elapsed+1/30
            if diceFX.elapsed>prefs.duration-.55 then
                local function toward(value,target) return value+((target-value+math.pi)%(2*math.pi)-math.pi)*.35 end
                for _,d in ipairs(diceFX.dice) do
                    d.vx,d.vy,d.vz=d.vx*.75,d.vy*.75,d.vz*.5
                    d.rx,d.ry,d.rz=toward(d.rx,.4),toward(d.ry,.3),toward(d.rz,0)
                end
            end
            draw()
            if diceFX.elapsed>=prefs.duration then
                diceFX.phase="idle" element.thinkTime=nil
                for _,d in ipairs(diceFX.dice) do d.z=0 d.rz=0 d.rx=.4 d.ry=.3 d.face.text=d.percent and string.format('%02d',d.value) or tostring(d.value) end
                draw()
                diceFX.footer.text=diceFX.resultText or ""
                nextEvent()
            end
        end}
    diceFX.stage=stage
    local collapseButton
    collapseButton=button("\208\161\208\178\208\181\209\128\208\189\209\131\209\130\209\140",88,function()
        diceFX.collapsed=not diceFX.collapsed
        stage:SetClass("collapsed",diceFX.collapsed)
        collapseButton.text=diceFX.collapsed and "\208\160\208\176\208\183\208\178\208\181\209\128\208\189\209\131\209\130\209\140" or "\208\161\208\178\208\181\209\128\208\189\209\131\209\130\209\140"
    end)
    local win
    win=gui.Panel{width=w,height="auto",flow="vertical",halign="center",valign="bottom",floating=true,
        x=prefs.x,y=prefs.y,hpad=12,vpad=10,draggable=true,constrainToScreen=true,captureEscape=true,
        bgimage="panels/square.png",bgcolor="#1a1e26",borderWidth=1,borderColor="#303642",cornerRadius=3,
        drag=function(e) e.x=e.xdrag e.y=e.ydrag prefs.x=e.x prefs.y=e.y save() end,
        escape=diceFX.dismiss,
        destroy=function() if diceFX.window==win then diceFX.window=nil diceFX.stage=nil diceFX.phase="idle" end end,
        children={diceFX.heading,row({button("\226\136\146",28,function() resize(-40) end),button("+",28,function() resize(40) end),collapseButton,
            button("\208\161\208\186\209\128\209\139\209\130\209\140",62,function() diceFX.dismiss() diceFX.hidden=true end),button("\208\151\208\176\208\186\209\128\209\139\209\130\209\140",62,diceFX.dismiss)},w-24),stage,diceFX.footer}}
    diceFX.window=win parent:AddChild(win) resetNodes() return true
end
local function newDie(sides,index,value,kept)
    local w=width()-24 local r=prefs.size
    local d={sides=sides,value=value,kept=kept,r=r,age=0,
        x=r+((index*71)%(math.max(1,w-2*r))),y=70+(index*41)%100,z=80+(index%3)*18,
        vx=(index%2==0 and 1 or -1)*(140+index%5*24),vy=(index%3-1)*100,vz=60,
        rx=index*.7,ry=index*.4,rz=index*.2}
    return d
end
function diceFX.previewAdd(sides)
    if not prefs.enabled or diceFX.hidden then return end
    diceFX.suppressConfirm=false
    if diceFX.phase~="preview" then diceFX.preview=true diceFX.phase="preview" diceFX.dice={} diceFX.previewCount=0 end
    local count=sides==100 and 2 or 1
    diceFX.previewCount=diceFX.previewCount+count
    for i=1,count do if #diceFX.dice<24 then
        local d=newDie(sides==100 and 10 or sides,#diceFX.dice+1) d.z=0 d.percent=sides==100 and i==1
        diceFX.dice[#diceFX.dice+1]=d
    end end
    if show() then resetNodes() diceFX.heading.text="\208\157\208\176\208\177\208\190\209\128 \208\186\209\131\208\177\208\184\208\186\208\190\208\178" diceFX.footer.text=diceFX.previewCount>24 and "\208\157\208\176 \209\141\208\186\209\128\208\176\208\189\208\181 24 \208\186\209\131\208\177\208\184\208\186\208\176; \208\191\208\190\208\187\208\189\209\139\208\185 \208\189\208\176\208\177\208\190\209\128 \209\131\208\186\208\176\208\183\208\176\208\189 \208\178 \208\191\208\176\208\189\208\181\208\187\208\184." or "\208\148\208\190\208\177\208\176\208\178\208\187\209\143\208\185\209\130\208\181 \208\186\209\131\208\177\208\184\208\186\208\184; \208\191\208\176\209\131\208\183\208\176 \208\183\208\176\208\178\208\181\209\128\209\136\208\184\209\130 \208\178\209\139\208\177\208\190\209\128." diceFX.stage.thinkTime=1/30 draw() end
end
local function play(ev)
    local values=ev.card and ev.card.dice or {}
    if #values==0 then diceFX.cancel() return end
    diceFX.preview=false diceFX.phase="rolling" diceFX.elapsed=0 diceFX.dice={}
    local visualCount=0
    for _,face in ipairs(values) do
        visualCount=visualCount+(face.sides==100 and 2 or 1)
        if #diceFX.dice<24 and type(face.sides)=="number" and type(face.value)=="number" then
            if face.sides==100 then
                local value=face.value%100
                local d=newDie(10,#diceFX.dice+1,math.floor(value/10)*10,face.kept) d.percent=true
                diceFX.dice[#diceFX.dice+1]=d
                if #diceFX.dice<24 then diceFX.dice[#diceFX.dice+1]=newDie(10,#diceFX.dice+1,value%10,face.kept) end
            else diceFX.dice[#diceFX.dice+1]=newDie(face.sides,#diceFX.dice+1,face.value,face.kept) end
        end
    end
    local results={}
    for _,result in ipairs(ev.card.rows or {}) do results[#results+1]=tostring(result.label)..": "..tostring(result.value) end
    diceFX.resultText=table.concat(results," \194\183 ")
    if show() then
        resetNodes() diceFX.heading.text=tostring(ev.actor or "").." \194\183 "..tostring(ev.title or "\208\145\209\128\208\190\209\129\208\190\208\186")
        diceFX.footer.text=visualCount>24 and "\208\159\208\190\208\186\208\176\208\183\208\176\208\189\209\139 24 \208\186\209\131\208\177\208\184\208\186\208\176; \208\178\209\129\208\181 \208\183\208\189\208\176\209\135\208\181\208\189\208\184\209\143 \209\129\208\190\209\133\209\128\208\176\208\189\208\181\208\189\209\139 \208\178 \208\191\208\176\208\189\208\181\208\187\208\184 \209\128\208\181\208\183\209\131\208\187\209\140\209\130\208\176\209\130\208\190\208\178." or "\208\154\209\131\208\177\208\184\208\186\208\184 \208\178 \208\180\208\178\208\184\208\182\208\181\208\189\208\184\208\184\226\128\166"
        diceFX.stage.thinkTime=1/30
    else diceFX.phase="idle" end
end
nextEvent=function()
    if #diceFX.pending==0 or diceFX.preview or diceFX.phase~="idle" then return end
    local epoch=diceFX.epoch diceFX.phase="waiting"
    dmhub.Schedule(1.2,function()
        if epoch==diceFX.epoch and diceFX.phase=="waiting" then
            local ev=table.remove(diceFX.pending,1) if ev then play(ev) else diceFX.phase="idle" end
        end
    end)
end
function diceFX.confirm(ev)
    if not prefs.enabled then diceFX.cancel() return end
    local id=tostring(ev.id or "") diceFX.seen[id]=true
    if diceFX.suppressConfirm then diceFX.suppressConfirm=false diceFX.cancel() return end
    for i=#diceFX.pending,1,-1 do if tostring(diceFX.pending[i].id)==id then table.remove(diceFX.pending,i) end end
    play(ev)
end
function diceFX.event(ev)
    if not prefs.enabled or not prefs.others or ev.card_of or not ev.card or not ev.card.dice or #ev.card.dice==0 then return end
    local id=tostring(ev.id or "") if diceFX.seen[id] then return end diceFX.seen[id]=true
    if diceFX.phase=="idle" and not diceFX.preview then play(ev)
    elseif #diceFX.pending<8 then diceFX.pending[#diceFX.pending+1]=ev end
end
function diceFX.fail()
    diceFX.phase="idle"
    if diceFX.stage then diceFX.stage.thinkTime=nil diceFX.footer.text="\208\158\209\130\208\178\208\181\209\130 \208\189\208\181 \208\191\208\190\208\180\209\130\208\178\208\181\209\128\208\182\208\180\209\145\208\189. \208\159\208\190\208\178\209\130\208\190\209\128\208\184\209\130\208\181 \209\130\208\190\209\130 \208\182\208\181 \208\183\208\176\208\191\209\128\208\190\209\129 \208\178 \208\191\208\176\208\189\208\181\208\187\208\184." end
end
function diceFX.open()
    diceFX.hidden=false
    if show() then diceFX.footer.text=diceFX.resultText or "\208\161\208\187\208\181\208\180\209\131\209\142\209\137\208\184\208\185 \208\177\209\128\208\190\209\129\208\190\208\186 \208\191\208\190\209\143\208\178\208\184\209\130\209\129\209\143 \208\183\208\180\208\181\209\129\209\140." end
end
function diceFX.settings()
    local parent=host() if not parent then return end
    if diceFX.settingsWindow and diceFX.settingsWindow.valid~=false then diceFX.settingsWindow:DestroySelf() end
    local panel
    local function toggle(key,title)
        return button((prefs[key] and "\208\146\208\186\208\187: " or "\208\146\209\139\208\186\208\187: ")..title,310,function() prefs[key]=not prefs[key] save() diceFX.close() diceFX.settings() end)
    end
    local children={label("\208\154\209\131\208\177\208\184\208\186\208\184 \208\184 \208\176\208\189\208\184\208\188\208\176\209\134\208\184\209\143",310,19),toggle("enabled","\208\176\208\189\208\184\208\188\208\176\209\134\208\184\209\143"),toggle("others","\208\177\209\128\208\190\209\129\208\186\208\184 \208\180\209\128\209\131\208\179\208\184\209\133"),toggle("auto","\208\176\208\178\209\130\208\190\208\177\209\128\208\190\209\129\208\190\208\186 \208\191\208\190\209\129\208\187\208\181 \208\191\208\176\209\131\208\183\209\139"),
        button("\208\159\208\176\209\131\208\183\208\176: "..prefs.idle.." \209\129",310,function() prefs.idle=prefs.idle<1.9 and prefs.idle+.1 or .5 prefs.idle=math.floor(prefs.idle*10+.5)/10 save() diceFX.settings() end),
        label("\208\166\208\178\208\181\209\130 \208\186\209\131\208\177\208\184\208\186\208\190\208\178 \208\184 \209\134\208\184\209\132\209\128",310,13)}
    for _,preset in ipairs({{"\208\145\209\131\208\188\208\176\208\179\208\176","#f6edb8","#262522"},{"\208\147\209\128\208\176\209\132\208\184\209\130","#ddd8cb","#262522"},{"\208\168\208\176\208\187\209\132\208\181\208\185","#9cc9b1","#172c21"},{"\208\160\208\190\208\183\208\176","#e9a9a4","#38201f"},{"\208\158\209\133\209\128\208\176","#dab86c","#302710"}}) do
        local p=preset children[#children+1]=button(p[1],310,function() prefs.color=p[2] prefs.ink=p[3] save() diceFX.close() end)
    end
    for _,field in ipairs({"color","ink"}) do
        local key=field
        children[#children+1]=label(key=="color" and "\208\161\208\178\208\190\208\185 \209\134\208\178\208\181\209\130 \208\186\209\131\208\177\208\184\208\186\208\190\208\178 (#RRGGBB)" or "\208\166\208\178\208\181\209\130 \209\134\208\184\209\132\209\128 (#RRGGBB)",310,12)
        children[#children+1]=gui.Input{text=prefs[key],width=310,height=32,fontSize=13,color="#f4f5f7",bgimage="panels/square.png",bgcolor="#232833",
            change=function(e) if validColor(e.text) then prefs[key]=e.text save() end end}
    end
    children[#children+1]=button("\208\160\208\176\208\183\208\188\208\181\209\128: "..prefs.size.." px",310,function() prefs.size=prefs.size>=32 and 18 or prefs.size+2 save() diceFX.close() diceFX.settings() end)
    children[#children+1]=button("\208\148\208\187\208\184\209\130\208\181\208\187\209\140\208\189\208\190\209\129\209\130\209\140: "..prefs.duration.." \209\129",310,function() prefs.duration=prefs.duration>=3.9 and 1.2 or prefs.duration+.4 prefs.duration=math.floor(prefs.duration*10+.5)/10 save() diceFX.settings() end)
    children[#children+1]=button("\208\158\209\130\208\186\209\128\209\139\209\130\209\140 \208\190\208\186\208\189\208\190 \208\177\209\128\208\190\209\129\208\186\208\190\208\178",310,diceFX.open)
    children[#children+1]=button("\208\151\208\176\208\186\209\128\209\139\209\130\209\140 \208\189\208\176\209\129\209\130\209\128\208\190\208\185\208\186\208\184",310,function() panel:DestroySelf() diceFX.settingsWindow=nil end)
    panel=gui.Panel{width=342,height=620,flow="vertical",vscroll=true,clip=true,floating=true,draggable=true,
        constrainToScreen=true,halign="center",valign="center",hpad=16,vpad=12,bgimage="panels/square.png",bgcolor="#101217",borderWidth=1,borderColor="#303642",cornerRadius=3,
        drag=function(e) e.x=e.xdrag e.y=e.ydrag end,children=children}
    diceFX.settingsWindow=panel parent:AddChild(panel)
end
if rawget(_G,"Commands") then Commands.sldice=diceFX.open end

local INTERVAL = 3
local CHAT_ENABLED = true
local HISTORY = 6

local old = rawget(_G, "SessionLabBridgeRuntime")
if old then old.active = false end
local state = {
    active = false, busy = false, run = 0, cursor = "latest",
    seen = {}, cards = {},
    rows = {}, status = nil,
}
rawset(_G, "SessionLabBridgeRuntime", state)
local handleAction, onEvent
local function personalKey()
    return connection.get(URL, PERSONAL_TOKEN)
end

local dock = rawget(_G, "DockablePanel")
local ui = gui
local W = 320
local function fmt(value)
    return type(value) == "number" and string.format("%g", value) or tostring(value or "")
end
local function label(text, width, size, color, align)
    return ui.Label{ text = tostring(text or ""), width = width, height = "auto",
        fontSize = size or 13, fontWeight = size and size>=16 and "bold" or nil, color = color or "#F4F5F7", halign = "left", valign = "top",
        textAlignment = align or "left", hmargin = 0, vmargin = 2, hpad = 0, vpad = 0 }
end
local function column(children, width, align)
    return ui.Panel{ width = width, height = "auto", flow = "vertical", halign = align or "left",
        valign = "top", hmargin = 0, vmargin = 0, hpad = 0, vpad = 0, children = children }
end
local function button(text, width, fn, disclosure, class)
    return ui.Button{ text = text, width = width, height = disclosure and 28 or 34,
        fontSize = 13, color = disclosure and "#ABA2FF" or "#FFFFFF",
        classes = {class or (disclosure and "slbc-disclosure" or "slbc-button")},
        hmargin = 0, vmargin = 3, hpad = 0, vpad = 0, halign = "left", valign = "top",
        textAlignment = disclosure and "left" or "center", press = fn }
end
local function surface(children, width, class)
    return ui.Panel{ width = width, height = "auto", flow = "vertical", halign = "left",
        valign = "top", hmargin = 0, vmargin = 5, hpad = 0, vpad = 0, classes = {class},
        children = {ui.Panel{ width = width, height = 10 }, column(children, width-20, "center"),
            ui.Panel{ width = width, height = 10 }} }
end
local function richData(ev)
    if type(ev.card) == "table" then return ev.card end
    local d = ev.display or {}
    local rich = {rows = {}, saves = {}, tags = {}, description = d.description or ""}
    local failed, passed = tostring(d.detail or ""):match("\208\159\209\128\208\190\208\178\208\176\208\187%s+(%d+)%s*\194\183%s*\209\131\209\129\208\191\208\181\209\133%s+(%d+)")
    local slot = tostring(d.detail or ""):match("\208\175\209\135\208\181\208\185\208\186\208\176%s+(%d+)")
    if slot then rich.tags[1] = "\208\175\209\135\208\181\208\185\208\186\208\176 "..slot.." \209\131\209\128." end
    if failed then
        rich.rows[1] = {label="\208\163\209\128\208\190\208\189", value=failed, tone="damage", detail=""}
        rich.saves[1] = {dc=d.secondary and d.secondary.value or "?", failed=failed, passed=passed}
    else
        for _,v in ipairs({d.primary or false,d.secondary or false}) do
            if v then
                if v.label == "\208\161\208\155 \209\129\208\191\208\176\209\129\208\177\209\128\208\190\209\129\208\186\208\176" then rich.saves[#rich.saves+1]={dc=v.value}
                else rich.rows[#rich.rows+1]={label=v.label,value=v.value,detail=d.detail or "",tone=v.label=="\208\163\209\128\208\190\208\189" and "damage" or "roll"} end
            end
        end
    end
    if #rich.rows==0 and rich.description=="" then rich.description=ev.summary or "" end
    return rich
end
local function resultRow(row, width)
    local inner = width-20
    local value = fmt(row.value)
    local missed = row.tone=="miss"
    local critical = row.tone=="critical"
    local color = critical and "#FFD66B" or row.tone=="damage" and "#F08491" or row.tone=="heal" and "#45CBA6" or "#F4F5F7"
    local textWidth = inner-110
    local heading
    if missed or critical then
        local formula = tostring(row.label or ""):gsub(" \194\183 \208\159\209\128\208\190\208\188\208\176\209\133$", "")
        local badgeText = critical and "\208\154\208\160\208\152\208\162!" or "\208\159\209\128\208\190\208\188\208\176\209\133"
        local badgeColor = critical and "#FFD66B" or "#FFD791"
        local badgeWidth, gap = 72, 6
        heading = ui.Panel{width=textWidth,height="auto",flow="horizontal",hmargin=0,vmargin=0,hpad=0,vpad=0,
            children={label(formula,textWidth-badgeWidth-gap,13),ui.Panel{width=gap,height=1},
                ui.Panel{width=badgeWidth,height="auto",flow="vertical",hmargin=0,vmargin=0,hpad=0,vpad=0,
                    classes={critical and "slbc-critical-tag" or "slbc-miss-tag"},
                    children={label(badgeText,badgeWidth,critical and 14 or 11,badgeColor,"center")}}}}
    else
        heading = label(row.label,textWidth,13)
    end
    local left = {heading}
    if row.detail and row.detail~="" then left[#left+1]=label(row.detail,textWidth,11,"#A0A6B2") end
    return surface({ui.Panel{width=inner,height="auto",flow="horizontal",hmargin=0,vmargin=0,hpad=0,vpad=0,
        children={column(left,textWidth),ui.Panel{width=8,height=1},label(value,102,#value>=8 and 20 or #value>=6 and 24 or 30,color,"right")}}},width,critical and "slbc-critical" or missed and "slbc-miss" or "slbc-result")
end
local function resultCard(ev)
    local inner = W-20
    local rich = richData(ev)
    local content
    local function children()
        local time=""
        local stamp=tonumber(rich.timestamp)
        if stamp then pcall(function() time=os.date("%H:%M",math.floor(stamp)) end) end
        local items={label(ev.title,inner,17),label(ev.actor..(time~="" and " \194\183 "..time or ""),inner,11,"#A0A6B2")}
        for _,row in ipairs(rich.rows or {}) do items[#items+1]=resultRow(row,inner) end
        for _,save in ipairs(rich.saves or {}) do
            local lines={label("\208\161\208\191\208\176\209\129\208\177\209\128\208\190\209\129\208\190\208\186"..(save.ability and save.ability~="" and ": "..save.ability or "").." \194\183 \208\161\208\155 "..fmt(save.dc),inner-20,12,"#C5BDFF")}
            if save.failed~=nil then lines[#lines+1]=label("\208\159\209\128\208\190\208\178\208\176\208\187: "..fmt(save.failed).." / \208\163\209\129\208\191\208\181\209\133: "..fmt(save.passed),inner-20,16) end
            items[#items+1]=surface(lines,inner,"slbc-notice")
        end
        local tags=rich.tags or {}
        for i=1,#tags,2 do
            local width=math.floor((inner-6)/2)
            local parts={surface({label(tags[i],width-20,10,"#BFC4D0")},width,"slbc-tag")}
            if tags[i+1] then parts[#parts+1]=ui.Panel{width=6,height=1} parts[#parts+1]=surface({label(tags[i+1],width-20,10,"#BFC4D0")},width,"slbc-tag") end
            items[#items+1]=ui.Panel{width=inner,height="auto",flow="horizontal",hmargin=0,vmargin=0,hpad=0,vpad=0,children=parts}
        end
        if rich.notice and rich.notice~="" then items[#items+1]=surface({label(rich.notice,inner-20,12,"#D8D2FF")},inner,"slbc-notice") end
        if rich.description and rich.description~="" then
            items[#items+1]=button(ev.expanded and "\208\161\208\186\209\128\209\139\209\130\209\140 \208\190\208\191\208\184\209\129\208\176\208\189\208\184\208\181" or "\208\158\208\191\208\184\209\129\208\176\208\189\208\184\208\181 \208\180\208\181\208\185\209\129\209\130\208\178\208\184\209\143 >",inner,function()
                ev.expanded=not ev.expanded
                content.children=children()
            end,true)
            if ev.expanded then items[#items+1]=label(rich.description,inner,13) end
        end
        if rich.components and rich.components~="" then items[#items+1]=label("\208\154\208\190\208\188\208\191\208\190\208\189\208\181\208\189\209\130\209\139: "..rich.components,inner,10,"#A0A6B2") end
        if #items<=2 then items[#items+1]=label(ev.summary~="" and ev.summary or "\208\161\208\188\208\190\209\130\209\128\208\184\209\130\208\181 \208\190\208\191\208\184\209\129\208\176\208\189\208\184\208\181 \208\180\208\181\208\185\209\129\209\130\208\178\208\184\209\143",inner,13,"#A0A6B2") end
        if rich.notice == nil or rich.notice == "" then
            if not rich.damage_resolved then
                items[#items+1]=label("\208\163\209\128\208\190\208\189 \208\184 \208\187\208\181\209\135\208\181\208\189\208\184\208\181 \208\191\209\128\208\184\208\188\208\181\208\189\209\143\209\142\209\130\209\129\209\143 \208\191\208\190 \209\128\208\181\209\136\208\181\208\189\208\184\209\142 \208\183\208\176 \209\129\209\130\208\190\208\187\208\190\208\188.",inner,10,"#858C9B")
            end
        end
        return items
    end
    content=column(children(),inner,"center")
    return ui.Panel{width=W,height="auto",flow="vertical",halign="center",valign="top",
        hmargin=0,vmargin=6,hpad=0,vpad=0,classes={"slbc-card"},children={ui.Panel{width=W,height=10},content,ui.Panel{width=W,height=10}}}
end
local function renderHistory()
    if not state.body then return end
    local children={}
    for _,ev in ipairs(state.cards) do children[#children+1]=resultCard(ev) end
    if #children==0 then children[1]=surface({label("\208\159\208\190\208\186\208\176 \208\189\208\181\209\130 \208\177\209\128\208\190\209\129\208\186\208\190\208\178",W-20,16),label("\208\159\208\190\208\180\208\186\208\187\209\142\209\135\208\184\209\130\208\181 \208\188\208\190\209\129\209\130 \208\184 \208\178\209\139\208\191\208\190\208\187\208\189\208\184\209\130\208\181 \208\177\209\128\208\190\209\129\208\190\208\186 \208\178 SessionLab.",W-20,12,"#A0A6B2")},W,"slbc-card") end
    state.body.children=children
end
local function updatePanel()
    if state.status then
        state.status.text=state.active and (state.connected and "\208\157\208\176 \209\129\208\178\209\143\208\183\208\184 \194\183 \208\186\208\176\208\182\208\180\209\139\208\181 3 \209\129\208\181\208\186." or "\208\159\208\190\208\180\208\186\208\187\209\142\209\135\208\181\208\189\208\184\208\181...") or "\208\156\208\190\209\129\209\130 \208\190\209\129\209\130\208\176\208\189\208\190\208\178\208\187\208\181\208\189"
    end
    if state.connectButton then state.connectButton.text=state.active and "\208\158\209\129\209\130\208\176\208\189\208\190\208\178\208\184\209\130\209\140" or "\208\159\208\190\208\180\208\186\208\187\209\142\209\135\208\184\209\130\209\140" end
end
local diceTypes={4,6,8,20,10,12,100}
state.dice={} state.diceStack={} state.visibility="public" state.modifier="0" state.autoNonce=0
local renderDice,sendDice
local function cancelAuto()
    state.autoNonce=state.autoNonce+1
end
local function autoRoll()
    cancelAuto()
    if not diceFX.options().auto then return end
    local nonce,scope,token=state.autoNonce,connection.scope(URL),personalKey()
    dmhub.Schedule(diceFX.options().idle,function()
        if rawget(_G,"SessionLabBridgeRuntime")==state and state.autoNonce==nonce
            and scope==connection.scope(URL) and token==personalKey() and state.diceHost
            and diceFX.options().auto and #state.diceStack>0
            and not state.actorMenu and not state.rollPending and not state.rollBusy then sendDice() end
    end)
end
local function diceFormula()
    local parts,seen={},{}
    for _,sides in ipairs(state.diceStack) do local count=state.dice[sides] or 0
        if count>0 and not seen[sides] then parts[#parts+1]=fmt(count).."d"..fmt(sides) seen[sides]=true end
    end
    local result=table.concat(parts,"+")
    local bonus=tonumber(state.modifier)
    if result~="" and bonus and bonus~=0 then result=result..string.format("%+g",bonus) end
    return result
end
local function updateDice()
    if state.formulaLabel then state.formulaLabel.text=diceFormula()~="" and diceFormula() or "\208\146\209\139\208\177\208\181\209\128\208\184\209\130\208\181 \208\186\209\131\208\177\208\184\208\186\208\184" end
    for sides,b in pairs(state.dieButtons or {}) do
        local count=state.dice[sides] or 0 b.text="D"..sides..(count>0 and " x"..count or "")
    end
    if state.rollButton then state.rollButton.text=state.rollBusy and "\208\145\209\128\208\190\209\129\208\190\208\186..." or state.rollPending and "\208\159\208\190\208\178\209\130\208\190\209\128\208\184\209\130\209\140 \208\183\208\176\208\191\209\128\208\190\209\129" or "\208\145\209\128\208\190\209\129\208\184\209\130\209\140" end
    if state.diceStatus then state.diceStatus.text=state.diceMessage or "" end
end
local function loadDiceContext()
    cancelAuto()
    local token, scope = personalKey(), connection.scope(URL)
    if not token then state.diceMessage="\208\159\208\190\208\180\208\186\208\187\209\142\209\135\208\184\209\130\208\181 \208\187\208\184\209\135\208\189\209\139\208\185 \208\186\208\187\209\142\209\135 \209\135\208\181\209\128\208\181\208\183 /slconnect." updateDice() return end
    local function current()
        return rawget(_G,"SessionLabBridgeRuntime")==state and scope==connection.scope(URL) and token==personalKey()
    end
    local function success(raw)
        if not current() then return end
        local ok,reply=pcall(function() return type(raw)=="table" and raw or dmhub.FromJson(raw) end)
        if not ok or type(reply)~="table" or type(reply.data)~="table" then
            state.diceMessage="\208\157\208\181 \209\131\208\180\208\176\208\187\208\190\209\129\209\140 \208\183\208\176\208\179\209\128\209\131\208\183\208\184\209\130\209\140 \208\191\208\181\209\128\209\129\208\190\208\189\208\176\208\182\208\181\208\185. \208\159\209\128\208\190\208\178\208\181\209\128\209\140\209\130\208\181 \208\187\208\184\209\135\208\189\209\139\208\185 \208\186\208\187\209\142\209\135." updateDice() return
        end
        state.context=reply.data
        local valid=state.actorId==nil and state.context.is_dm
        for _,c in ipairs(state.context.characters or {}) do if c.id==state.actorId then valid=true end end
        if not valid then state.actorId=nil if not state.context.is_dm and (state.context.characters or {})[1] then state.actorId=state.context.characters[1].id end end
        state.diceMessage="\208\154\208\176\208\188\208\191\208\176\208\189\208\184\209\143: "..tostring(state.context.campaign or "")
        renderDice()
    end
    local function failure()
        if not current() then return end
        state.context=nil state.diceMessage="\208\158\209\136\208\184\208\177\208\186\208\176 \208\183\208\176\208\179\209\128\209\131\208\183\208\186\208\184 \208\187\208\184\209\129\209\130\208\190\208\178. \208\159\209\128\208\190\208\178\208\181\209\128\209\140\209\130\208\181 \208\187\208\184\209\135\208\189\209\139\208\185 \208\186\208\187\209\142\209\135." renderDice()
    end
    local ok=pcall(function() net.Get{url=URL.."/api/integrations/dmhub/sheets/",headers={Authorization="Bearer "..token,Accept="application/json"},success=success,error=failure,failure=failure} end)
    if not ok then failure() end
end
sendDice=function()
    if state.rollBusy then return end
    cancelAuto()
    local token, scope = personalKey(), connection.scope(URL)
    if not token then connection.open(URL) return end
    if not state.context then state.diceMessage="\208\161\208\189\208\176\209\135\208\176\208\187\208\176 \208\183\208\176\208\179\209\128\209\131\208\183\208\184\209\130\208\181 \208\191\208\181\209\128\209\129\208\190\208\189\208\176\208\182\208\181\208\185." updateDice() return end
    if not state.rollPending then
        local bonus=tonumber(state.modifier)
        if not bonus or bonus~=math.floor(bonus) or math.abs(bonus)>10000 then state.diceMessage="\208\156\208\190\208\180\208\184\209\132\208\184\208\186\208\176\209\130\208\190\209\128: \209\134\208\181\208\187\208\190\208\181 \209\135\208\184\209\129\208\187\208\190 \208\190\209\130 -10000 \208\180\208\190 10000." updateDice() return end
        if diceFormula()=="" then state.diceMessage="\208\146\209\139\208\177\208\181\209\128\208\184\209\130\208\181 \209\133\208\190\209\130\209\143 \208\177\209\139 \208\190\208\180\208\184\208\189 \208\186\209\131\208\177\208\184\208\186." updateDice() return end
        if state.actorId==nil and not state.context.is_dm then state.diceMessage="\208\146\209\139\208\177\208\181\209\128\208\184\209\130\208\181 \209\129\208\178\208\190\208\181\208\179\208\190 \208\191\208\181\209\128\209\129\208\190\208\189\208\176\208\182\208\176." updateDice() return end
        state.diceSeq=(state.diceSeq or 0)+1
        state.rollPending={body={formula=diceFormula(),character=state.actorId,visibility=state.visibility},
            key="native-dice-"..os.time().."-"..state.diceSeq.."-"..math.random(100000,999999)}
    end
    local pending=state.rollPending
    state.rollBusy=true state.diceMessage="\208\158\209\130\208\191\209\128\208\176\208\178\208\186\208\176 \208\177\209\128\208\190\209\129\208\186\208\176..." updateDice()
    local finished=false
    local function current()
        return not finished and rawget(_G,"SessionLabBridgeRuntime")==state
            and state.rollPending==pending and scope==connection.scope(URL) and token==personalKey()
    end
    local function failure(reason)
        if not current() then return end
        finished=true state.rollBusy=false
        pcall(diceFX.fail)
        state.diceMessage="\208\151\208\176\208\191\209\128\208\190\209\129 \208\189\208\181 \208\191\208\190\208\180\209\130\208\178\208\181\209\128\208\182\208\180\209\145\208\189: "..tostring(reason or "\208\190\209\136\208\184\208\177\208\186\208\176 \209\129\208\181\209\130\208\184"):sub(1,150)..". \208\159\208\190\208\178\209\130\208\190\209\128 \208\184\209\129\208\191\208\190\208\187\209\140\208\183\209\131\208\181\209\130 \209\130\208\190\209\130 \208\182\208\181 \208\186\208\187\209\142\209\135."
        updateDice()
    end
    local function success(raw)
        if not current() then return end
        local ok,reply=pcall(function() return type(raw)=="table" and raw or dmhub.FromJson(raw) end)
        if not ok or type(reply)~="table" or type(reply.data)~="table" or not reply.data.id then failure("\208\189\208\181\208\178\208\181\209\128\208\189\209\139\208\185 \208\190\209\130\208\178\208\181\209\130 API") return end
        finished=true state.rollBusy=false state.rollPending=nil
        state.dice={} state.diceStack={} state.modifier="0"
        if state.modifierInput then state.modifierInput.text="0" end
        state.diceMessage=reply.data.visibility=="dm" and "\208\145\209\128\208\190\209\129\208\190\208\186 \209\129\208\190\209\133\209\128\208\176\208\189\209\145\208\189: \209\130\208\190\208\187\209\140\208\186\208\190 \208\188\208\176\209\129\209\130\208\181\209\128\209\131." or "\208\145\209\128\208\190\209\129\208\190\208\186 \209\129\208\190\209\133\209\128\208\176\208\189\209\145\208\189: \208\178\209\129\209\143 \208\186\208\190\208\188\208\189\208\176\209\130\208\176."
        onEvent(reply.data,true) updateDice()
    end
    local ok,err=pcall(function() net.Post{url=URL.."/api/integrations/dmhub/dice/",data=pending.body,
        headers={Authorization="Bearer "..token,Accept="application/json",["Content-Type"]="application/json",["Idempotency-Key"]=pending.key},success=success,error=failure,failure=failure} end)
    if not ok then failure(err) end
end
renderDice=function()
    if not state.diceHost then return end
    state.dieButtons={}
    local rows={label("\208\145\209\128\208\190\209\129\208\184\209\130\209\140 \208\186\209\131\208\177\208\184\208\186\208\184",W,16)}
    for _,range in ipairs({{1,4},{5,7}}) do
        local children={} local n=range[2]-range[1]+1 local width=math.floor((W-8*(n-1))/n)
        for i=range[1],range[2] do local sides=diceTypes[i]
            if i>range[1] then children[#children+1]=ui.Panel{width=8,height=1} end
            local b=button("D"..sides,width,function()
                if state.rollBusy or state.rollPending then return end
                if #state.diceStack>=50 then state.diceMessage="\208\156\208\176\208\186\209\129\208\184\208\188\209\131\208\188 50 \208\186\209\131\208\177\208\184\208\186\208\190\208\178 \208\183\208\176 \208\177\209\128\208\190\209\129\208\190\208\186." updateDice() return end
                state.dice[sides]=(state.dice[sides] or 0)+1 state.diceStack[#state.diceStack+1]=sides
                pcall(diceFX.previewAdd,sides) updateDice() autoRoll()
            end,false,"slbc-die")
            state.dieButtons[sides]=b children[#children+1]=b
        end
        rows[#rows+1]=ui.Panel{width=W,height="auto",flow="horizontal",hmargin=0,vmargin=0,hpad=0,vpad=0,children=children}
    end
    state.formulaLabel=label("",W,16,"#ABA2FF") rows[#rows+1]=state.formulaLabel
    local actor="\208\157\208\181 \208\178\209\139\208\177\209\128\208\176\208\189"
    if state.context then
        if state.actorId==nil and state.context.is_dm then actor="\208\156\208\176\209\129\209\130\208\181\209\128" end
        for _,c in ipairs(state.context.characters or {}) do if c.id==state.actorId then actor=c.name end end
    end
    rows[#rows+1]=label("\208\158\209\130 \208\187\208\184\209\134\208\176: "..actor,W,12)
    rows[#rows+1]=button("\208\146\209\139\208\177\209\128\208\176\209\130\209\140 \208\191\208\181\209\128\209\129\208\190\208\189\208\176\208\182\208\176 / \208\188\208\176\209\129\209\130\208\181\209\128\208\176 >",W,function() if state.rollBusy or state.rollPending then return end cancelAuto() state.actorMenu=not state.actorMenu renderDice() end,true)
    if state.actorMenu and state.context then
        if state.context.is_dm then rows[#rows+1]=button("\208\156\208\176\209\129\209\130\208\181\209\128",W,function() state.actorId=nil state.actorMenu=false renderDice() autoRoll() end) end
        local groups={}
        for _,f in ipairs(state.context.folders or {}) do groups[#groups+1]={id=tonumber(f.id),name=f.name,items={}} end
        groups[#groups+1]={id=0,name="\208\145\208\181\208\183 \208\191\208\176\208\191\208\186\208\184",items={}}
        for _,c in ipairs(state.context.characters or {}) do
            local target=groups[#groups] for _,g in ipairs(groups) do if g.id==tonumber(c.folder) then target=g break end end
            target.items[#target.items+1]=c
        end
        for _,g in ipairs(groups) do if #g.items>0 then
            rows[#rows+1]=label(g.name,W,12,"#ABA2FF")
            for _,c in ipairs(g.items) do local character=c
                rows[#rows+1]=button(c.name,W,function() state.actorId=character.id state.actorMenu=false renderDice() autoRoll() end,true)
            end
        end end
    end
    local visibilityButton
    visibilityButton=button(state.visibility=="dm" and "\208\162\208\190\208\187\209\140\208\186\208\190 \208\188\208\176\209\129\209\130\208\181\209\128" or "\208\146\209\129\209\143 \208\186\208\190\208\188\208\189\208\176\209\130\208\176",184,function()
        if state.rollBusy or state.rollPending then return end
        cancelAuto()
        state.visibility=state.visibility=="public" and "dm" or "public"
        visibilityButton.text=state.visibility=="dm" and "\208\162\208\190\208\187\209\140\208\186\208\190 \208\188\208\176\209\129\209\130\208\181\209\128" or "\208\146\209\129\209\143 \208\186\208\190\208\188\208\189\208\176\209\130\208\176"
        autoRoll()
    end,false,"slbc-die")
    local modifier=ui.Input{text=state.modifier,width=70,height=34,fontSize=13,hmargin=0,vmargin=3,hpad=0,vpad=0,
        edit=function(e) if not state.rollBusy and not state.rollPending then state.modifier=e.text updateDice() autoRoll() end end,
        change=function(e) if not state.rollBusy and not state.rollPending then state.modifier=e.text updateDice() autoRoll() end end}
    state.modifierInput=modifier
    rows[#rows+1]=ui.Panel{width=W,height="auto",flow="horizontal",hmargin=0,vmargin=0,hpad=0,vpad=0,
        children={visibilityButton,ui.Panel{width=8,height=1},label("\208\145\208\190\208\189\209\131\209\129",50,12),ui.Panel{width=8,height=1},modifier}}
    state.rollButton=button("\208\145\209\128\208\190\209\129\208\184\209\130\209\140",124,sendDice)
    rows[#rows+1]=ui.Panel{width=W,height="auto",flow="horizontal",hmargin=0,vmargin=0,hpad=0,vpad=0,children={
        button("\208\163\208\177\209\128\208\176\209\130\209\140 1",90,function()
            if state.rollBusy or state.rollPending then return end
            cancelAuto()
            local sides=table.remove(state.diceStack) if sides then state.dice[sides]=state.dice[sides]-1 end
            pcall(diceFX.cancel)
            for _,die in ipairs(state.diceStack) do pcall(diceFX.previewAdd,die) end
            updateDice() if #state.diceStack>0 then autoRoll() end
        end,false,"slbc-die"),ui.Panel{width=8,height=1},button("\208\158\209\135\208\184\209\129\209\130\208\184\209\130\209\140",90,function()
            if state.rollBusy then return end
            cancelAuto() pcall(diceFX.cancel)
            state.dice={} state.diceStack={} state.modifier="0" state.rollPending=nil
            state.diceMessage="\208\157\208\176\208\177\208\190\209\128 \208\190\209\135\208\184\209\137\208\181\208\189. \208\149\209\129\208\187\208\184 \208\177\209\139\208\187 \209\129\208\177\208\190\208\185 \208\183\208\176\208\191\209\128\208\190\209\129\208\176, \208\191\209\128\208\190\208\178\208\181\209\128\209\140\209\130\208\181 \208\182\209\131\209\128\208\189\208\176\208\187 \209\129\208\181\209\129\209\129\208\184\208\184." renderDice()
        end,false,"slbc-die"),ui.Panel{width=8,height=1},state.rollButton}}
    rows[#rows+1]=button("\208\158\208\177\208\189\208\190\208\178\208\184\209\130\209\140 \209\129\208\191\208\184\209\129\208\190\208\186 \208\191\208\181\209\128\209\129\208\190\208\189\208\176\208\182\208\181\208\185",W,loadDiceContext,true)
    rows[#rows+1]=button("\208\154\209\131\208\177\208\184\208\186\208\184: \208\190\209\132\208\190\209\128\208\188\208\187\208\181\208\189\208\184\208\181 \208\184 \208\176\208\189\208\184\208\188\208\176\209\134\208\184\209\143",W,function() cancelAuto() diceFX.settings() end,true)
    rows[#rows+1]=button("\208\158\209\130\208\186\209\128\209\139\209\130\209\140 \208\190\208\186\208\189\208\190 \208\177\209\128\208\190\209\129\208\186\208\190\208\178",W,diceFX.open,true)
    state.diceStatus=label(state.diceMessage or "",W,11,"#A0A6B2") rows[#rows+1]=state.diceStatus
    state.diceHost.children=rows updateDice()
end

if dock and ui then
    dock.Register{
        name="SessionLab \194\183 \208\177\209\128\208\190\209\129\208\186\208\184",icon="f5e035fd-f702-47d0-afea-d702ce380ca3", -- d20
        minWidth=350,maxWidth=440,vscroll=false,
        content=function()
            state.status=label("\208\156\208\190\209\129\209\130 \208\190\209\129\209\130\208\176\208\189\208\190\208\178\208\187\208\181\208\189",W,12,"#A0A6B2")
            local status=state.status
            state.connectButton=button(state.active and "\208\158\209\129\209\130\208\176\208\189\208\190\208\178\208\184\209\130\209\140" or "\208\159\208\190\208\180\208\186\208\187\209\142\209\135\208\184\209\130\209\140",W,function() handleAction(state.active and "stop" or "start") end)
            state.body=column({},W,"center")
            state.diceHost=column({},W,"center")
            local children={label("\208\160\208\181\208\183\209\131\208\187\209\140\209\130\208\176\209\130\209\139 \209\129\208\181\209\129\209\129\208\184\208\184",W,20),button("\208\158\209\132\208\190\209\128\208\188\208\187\208\181\208\189\208\184\208\181",W,sltheme.open,true),state.status,state.connectButton,state.diceHost,state.body}
            -- Own one bounded viewport: clip immediately, including at scroll position zero.
            -- Dock's auto-height content wrapper otherwise lets card backgrounds paint over the frame.
            local panel=ui.Panel{width="100%-8",height="100%-8",flow="vertical",halign="center",valign="top",hmargin=4,vmargin=4,hpad=0,vpad=0,
                vscroll=true,clip=true,clipHidden=false,hideObjectsOutOfScroll=false,
                bgimage="panels/square.png",bgcolor="#101217ff",children={ui.Panel{width=W,height=6},column(children,W,"center"),ui.Panel{width=W,height=12}},
                styles={
                    {selectors={"slbc-card"},priority=100,bgimage="panels/square.png",bgcolor="#1A1E26ff",borderWidth=1,borderColor="#303642ff",cornerRadius=9,hpad=0,vpad=0,hmargin=0},
                    {selectors={"slbc-result"},priority=100,bgimage="panels/square.png",bgcolor="#232833ff",cornerRadius=7,hpad=0,vpad=0,hmargin=0},
                    {selectors={"slbc-miss"},priority=100,bgimage="panels/square.png",bgcolor="#2A261Fff",borderWidth=1,borderColor="#665334ff",cornerRadius=7,hpad=0,vpad=0,hmargin=0},
                    {selectors={"slbc-miss-tag"},priority=100,bgimage="panels/square.png",bgcolor="#473823ff",cornerRadius=4,hpad=0,vpad=0,hmargin=0},
                    {selectors={"slbc-critical"},priority=100,bgimage="panels/square.png",bgcolor="#3A2D16ff",borderWidth=2,borderColor="#F3C653ff",cornerRadius=7,hpad=0,vpad=0,hmargin=0},
                    {selectors={"slbc-critical-tag"},priority=100,bgimage="panels/square.png",bgcolor="#614817ff",cornerRadius=4,hpad=0,vpad=0,hmargin=0},
                    {selectors={"slbc-tag"},priority=100,bgimage="panels/square.png",bgcolor="#232833ff",borderWidth=1,borderColor="#303642ff",cornerRadius=4,hpad=0,vpad=0,hmargin=0},
                    {selectors={"slbc-notice"},priority=100,bgimage="panels/square.png",bgcolor="#302A4Aff",cornerRadius=7,hpad=0,vpad=0,hmargin=0},
                    {selectors={"slbc-die"},priority=100,bgimage="panels/square.png",bgcolor="#232833ff",borderWidth=1,borderColor="#303642ff",cornerRadius=6,hpad=0,vpad=0,hmargin=0},
                    {selectors={"slbc-button"},priority=100,bgimage="panels/square.png",bgcolor="#695CF5ff",cornerRadius=6,borderWidth=0,hpad=0,vpad=0,hmargin=0},
                    {selectors={"slbc-disclosure"},priority=100,bgimage="panels/square.png",bgcolor="#1A1E26ff",borderWidth=0,hpad=0,vpad=0,hmargin=0},
                },
                destroy=function()
                    if state.status==status then state.status,state.connectButton,state.body,state.diceHost=nil,nil,nil,nil
                        cancelAuto()
                        if diceFX.phase=="preview" then pcall(diceFX.cancel) end
                        state.dieButtons={} state.formulaLabel=nil state.rollButton=nil state.diceStatus=nil state.modifierInput=nil end
                end}
            renderHistory() renderDice() updatePanel()
            if personalKey() and not state.context then loadDiceContext() end
            return panel
        end,
    }
end

onEvent=function(ev,localResult)
    if localResult then pcall(diceFX.confirm,ev) end
    local id = ev.id and fmt(ev.id)
    if id and state.seen[id] then return end
    if id then state.seen[id] = true end
    if not localResult then pcall(diceFX.event,ev) end
    local actor = tostring(ev.actor or "SessionLab")
    local title = tostring(ev.title or "\208\145\209\128\208\190\209\129\208\190\208\186")
    local summary = tostring(ev.summary or ev.text or ""):gsub("%s+", " ")
    local cardId = ev.card_of and fmt(ev.card_of) or id
    local card = {
        id = cardId,
        actor = actor, title = title, summary = summary,
        display = type(ev.display) == "table" and ev.display or nil,
        card = type(ev.card) == "table" and ev.card or nil,
        visibility = ev.visibility,
    }
    if ev.card_of then
        for index, previous in ipairs(state.cards) do
            if previous.id == cardId then
                card.expanded = previous.expanded
                state.cards[index] = card
                renderHistory()
                return
            end
        end
    end
    table.insert(state.cards, 1, card)
    while #state.cards > HISTORY do table.remove(state.cards) end
    renderHistory()
    updatePanel()
    local relay = not personalKey() or (state.context and state.context.is_dm)
    if CHAT_ENABLED and relay and not ev.card_of and ev.visibility~="dm" and type(ev.text) == "string" and ev.text ~= "" then
        pcall(chat.Send, actor .. " \194\183 " .. title
            .. (summary ~= "" and " \226\128\148 " .. summary or ""))
    end
end

local poll
poll = function(run)
    if _G.SessionLabBridgeRuntime ~= state or not state.active
        or state.run ~= run or state.busy then return end
    local token = personalKey()
    local scope = connection.scope(URL)
    if scope ~= state.scope then handleAction("stop") return end
    state.busy = true
    local finished = false
    local function finish()
        if finished then return end
        finished = true
        if _G.SessionLabBridgeRuntime ~= state or state.run ~= run then return end
        state.busy = false
        if state.active then
            dmhub.Schedule(INTERVAL, function() poll(run) end)
        end
    end
    local function success(body)
        if finished then return end
        if _G.SessionLabBridgeRuntime ~= state or state.run ~= run then return end
        if scope ~= connection.scope(URL) or token ~= personalKey() then finish() return end
        local ok, reply = pcall(function()
            if type(body) == "table" then return body end
            return dmhub.FromJson(body)
        end)
        local data = ok and type(reply) == "table" and reply.data
        if type(data) == "table" and type(data.events) == "table" then
            state.connected = true
            for _, ev in ipairs(data.events) do
                if type(ev) == "table" then
                    local sent, err = pcall(onEvent, ev)
                    if not sent then print("SessionLab event: " .. tostring(err)) end
                    if ev.id ~= nil then state.cursor = type(ev.id) == "number" and string.format("%d", ev.id) or tostring(ev.id) end
                end
            end
            if data.cursor ~= nil then state.cursor = type(data.cursor) == "number" and string.format("%d", data.cursor) or tostring(data.cursor) end
        else
            state.connected = false
            print("SessionLab API: " .. tostring(ok and type(reply) == "table" and reply.error or reply))
        end
        updatePanel()
        finish()
    end
    local function failure(reason)
        if finished or state.run ~= run or rawget(_G, "SessionLabBridgeRuntime") ~= state then return end
        state.connected = false
        updatePanel()
        print("SessionLab HTTP: " .. tostring(reason))
        finish()
    end
    local ok, err = pcall(function()
        net.Get{
            url = URL .. (token and "/api/integrations/dmhub/dice/events/?cursor=" or "/api/integrations/dmhub/events/?cursor=") .. state.cursor,
            headers = { ["Authorization"] = "Bearer " .. (token or TOKEN),
                ["Accept"] = "application/json" },
            success = success,
            error = failure, failure = failure,
        }
    end)
    if not ok then print("SessionLab HTTP: " .. tostring(err)); finish() end
end

handleAction = function(args)
    local action = tostring(args or ""):lower():match("^%s*(.-)%s*$")
    if action == "status" then
        chat.Send("[SessionLab] " .. (state.active and "ON" or "OFF")
            .. " \194\183 " .. state.cursor)
        return
    end
    if action == "stop" or action == "restart" then
        state.connected = false
        state.active, state.busy = false, false
        state.run = state.run + 1
        updatePanel()
        if action == "stop" then return end
    elseif action ~= "" and action ~= "start" then
        chat.Send("[SessionLab] /slbridge [start|stop|status|restart]")
        return
    elseif state.active then return end
    if not personalKey() and (TOKEN == "" or TOKEN:find("^PASTE_")) then
        connection.open(URL)
        return
    end
    state.active, state.busy, state.cursor = true, false, "latest"
    state.connected = false
    state.scope = connection.scope(URL)
    state.run = state.run + 1
    updatePanel()
    poll(state.run)
end
connection.onChange("bridge", URL, function()
    cancelAuto() pcall(diceFX.reset)
    state.dice={} state.diceStack={} state.modifier="0"
    state.context, state.actorId, state.rollPending, state.rollBusy = nil, nil, nil, false
    state.seen, state.cards = {}, {}
    renderHistory()
    renderDice()
    if state.diceHost then loadDiceContext() end
    if state.active then handleAction("restart") end
end)
Commands.slbridge = handleAction
-- End of SessionLab Bridge.
-- Paste guard: no executable Lua follows this line.
-- The bridge code above is complete.
-- If this comment is missing, paste the file again.
-- Keep your existing TOKEN when updating Main.lua.
-- A fresh token is needed only after rotation or revocation.
-- End.
