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
            children={g.Label{text="Оформление SessionLab",fontSize=19,width=308,height="auto",color="#f4f5f7",vmargin=6},
                g.Label{text="Одна тема для всех модов на этом устройстве.",fontSize=12,width=308,height="auto",color="#a0a6b2",vmargin=6},
                g.Button{text="Светлая · бумага",width=308,height=38,color="#f4f5f7",bgimage="panels/square.png",bgcolor="#232833",vmargin=4,press=function() sltheme.set("light") end},
                g.Button{text="Тёмная · графит",width=308,height=38,color="#f4f5f7",bgimage="panels/square.png",bgcolor="#232833",vmargin=4,press=function() sltheme.set("dark") end},
                g.Button{text="Закрыть",width=308,height=34,color="#f4f5f7",bgimage="panels/square.png",bgcolor="#695cf5",vmargin=4,press=close}}}
        sltheme.window=panel host:AddChild(panel)
    end
    if rawget(_G,"Commands") then Commands.slappearance=sltheme.open end
end
local gui = sltheme.wrap(rawget(_G, "gui"))
