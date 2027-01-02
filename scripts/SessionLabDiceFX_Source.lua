-- @include SessionLabDicePhysics_Source.lua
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
    diceFX.heading=label("Бросок кубиков",w-24,16)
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
    collapseButton=button("Свернуть",88,function()
        diceFX.collapsed=not diceFX.collapsed
        stage:SetClass("collapsed",diceFX.collapsed)
        collapseButton.text=diceFX.collapsed and "Развернуть" or "Свернуть"
    end)
    local win
    win=gui.Panel{width=w,height="auto",flow="vertical",halign="center",valign="bottom",floating=true,
        x=prefs.x,y=prefs.y,hpad=12,vpad=10,draggable=true,constrainToScreen=true,captureEscape=true,
        bgimage="panels/square.png",bgcolor="#1a1e26",borderWidth=1,borderColor="#303642",cornerRadius=3,
        drag=function(e) e.x=e.xdrag e.y=e.ydrag prefs.x=e.x prefs.y=e.y save() end,
        escape=diceFX.dismiss,
        destroy=function() if diceFX.window==win then diceFX.window=nil diceFX.stage=nil diceFX.phase="idle" end end,
        children={diceFX.heading,row({button("−",28,function() resize(-40) end),button("+",28,function() resize(40) end),collapseButton,
            button("Скрыть",62,function() diceFX.dismiss() diceFX.hidden=true end),button("Закрыть",62,diceFX.dismiss)},w-24),stage,diceFX.footer}}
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
    if show() then resetNodes() diceFX.heading.text="Набор кубиков" diceFX.footer.text=diceFX.previewCount>24 and "На экране 24 кубика; полный набор указан в панели." or "Добавляйте кубики; пауза завершит выбор." diceFX.stage.thinkTime=1/30 draw() end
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
    diceFX.resultText=table.concat(results," · ")
    if show() then
        resetNodes() diceFX.heading.text=tostring(ev.actor or "").." · "..tostring(ev.title or "Бросок")
        diceFX.footer.text=visualCount>24 and "Показаны 24 кубика; все значения сохранены в панели результатов." or "Кубики в движении…"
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
    if diceFX.stage then diceFX.stage.thinkTime=nil diceFX.footer.text="Ответ не подтверждён. Повторите тот же запрос в панели." end
end
function diceFX.open()
    diceFX.hidden=false
    if show() then diceFX.footer.text=diceFX.resultText or "Следующий бросок появится здесь." end
end
function diceFX.settings()
    local parent=host() if not parent then return end
    if diceFX.settingsWindow and diceFX.settingsWindow.valid~=false then diceFX.settingsWindow:DestroySelf() end
    local panel
    local function toggle(key,title)
        return button((prefs[key] and "Вкл: " or "Выкл: ")..title,310,function() prefs[key]=not prefs[key] save() diceFX.close() diceFX.settings() end)
    end
    local children={label("Кубики и анимация",310,19),toggle("enabled","анимация"),toggle("others","броски других"),toggle("auto","автобросок после паузы"),
        button("Пауза: "..prefs.idle.." с",310,function() prefs.idle=prefs.idle<1.9 and prefs.idle+.1 or .5 prefs.idle=math.floor(prefs.idle*10+.5)/10 save() diceFX.settings() end),
        label("Цвет кубиков и цифр",310,13)}
    for _,preset in ipairs({{"Бумага","#f6edb8","#262522"},{"Графит","#ddd8cb","#262522"},{"Шалфей","#9cc9b1","#172c21"},{"Роза","#e9a9a4","#38201f"},{"Охра","#dab86c","#302710"}}) do
        local p=preset children[#children+1]=button(p[1],310,function() prefs.color=p[2] prefs.ink=p[3] save() diceFX.close() end)
    end
    for _,field in ipairs({"color","ink"}) do
        local key=field
        children[#children+1]=label(key=="color" and "Свой цвет кубиков (#RRGGBB)" or "Цвет цифр (#RRGGBB)",310,12)
        children[#children+1]=gui.Input{text=prefs[key],width=310,height=32,fontSize=13,color="#f4f5f7",bgimage="panels/square.png",bgcolor="#232833",
            change=function(e) if validColor(e.text) then prefs[key]=e.text save() end end}
    end
    children[#children+1]=button("Размер: "..prefs.size.." px",310,function() prefs.size=prefs.size>=32 and 18 or prefs.size+2 save() diceFX.close() diceFX.settings() end)
    children[#children+1]=button("Длительность: "..prefs.duration.." с",310,function() prefs.duration=prefs.duration>=3.9 and 1.2 or prefs.duration+.4 prefs.duration=math.floor(prefs.duration*10+.5)/10 save() diceFX.settings() end)
    children[#children+1]=button("Открыть окно бросков",310,diceFX.open)
    children[#children+1]=button("Закрыть настройки",310,function() panel:DestroySelf() diceFX.settingsWindow=nil end)
    panel=gui.Panel{width=342,height=620,flow="vertical",vscroll=true,clip=true,floating=true,draggable=true,
        constrainToScreen=true,halign="center",valign="center",hpad=16,vpad=12,bgimage="panels/square.png",bgcolor="#101217",borderWidth=1,borderColor="#303642",cornerRadius=3,
        drag=function(e) e.x=e.xdrag e.y=e.ydrag end,children=children}
    diceFX.settingsWindow=panel parent:AddChild(panel)
end
if rawget(_G,"Commands") then Commands.sldice=diceFX.open end
