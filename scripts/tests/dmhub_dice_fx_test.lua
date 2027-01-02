local function read(path) local f=assert(io.open(path,'rb')) local s=f:read('*a') f:close() return s end
local physics=assert(load(read('scripts/SessionLabDicePhysics_Source.lua')..'\nreturn dicePhysics'))()
for _,expected in ipairs({{4,4,6},{6,8,12},{8,6,12},{10,12,20},{12,20,30},{20,12,30}}) do
 local m=physics.mesh(expected[1]) assert(#m.vertices==expected[2] and #m.edges==expected[3],'Polyhedron topology')
end
local dice={{r=20,x=40,y=40,z=0,vx=100,vy=0,vz=0,age=0,rx=0,ry=0,rz=0},
 {r=20,x=70,y=40,z=0,vx=-100,vy=0,vz=0,age=0,rx=0,ry=0,rz=0}}
physics.step(dice,1/30,280,180)
assert(dice[1].vx<0 and dice[2].vx>0,'Collision must exchange impulses')
for i=1,180 do physics.step(dice,1/30,280,180) end
for _,d in ipairs(dice) do assert(d.x>=20 and d.x<=260 and d.y>=20 and d.y<=160 and d.z>=0) end

local saved,queue={},{}
dmhub={RegisterSetting=function(o) if saved[o.id]==nil then saved[o.id]=o.default end end,
 GetSettingValue=function(k) return saved[k] end,SetSettingValue=function(k,v) saved[k]=v end,
 Schedule=function(t,fn) queue[#queue+1]=fn end,screenDimensions={x=800,y=720}}
Commands={}
local function ctor(kind)
 return function(p)
  p.kind=kind p.valid=true p.children=p.children or {} p.data=p.data or {} p._classes={}
  p.selfStyle=setmetatable({},{__newindex=function(_,k,v) p[k]=v end,__index=function(_,k) return p[k] end})
  function p:AddChild(c) self.children[#self.children+1]=c c.parent=self end
  function p:DestroySelf() if not self.valid then return end self.valid=false if self.destroy then self.destroy(self) end for _,c in ipairs(self.children) do c:DestroySelf() end end
  function p:SetClass(name,on) self._classes[name]=on end
  return p
 end
end
gui={Panel=ctor('panel'),Label=ctor('label'),Button=ctor('button'),Input=ctor('input')}
gamehud={dialogWorldPanel=gui.Panel{}}
local themeSource=read('scripts/SessionLabTheme_Source.lua')
local theme=assert(load(themeSource..'\nreturn sltheme'))()
local fxSource=read('scripts/SessionLabDiceFX_Source.lua'):gsub('%-%- @include SessionLabDicePhysics_Source.lua',function() return read('scripts/SessionLabDicePhysics_Source.lua') end)
local fx=assert(load(themeSource..'\n'..fxSource..'\nreturn diceFX'))()
fx.previewAdd(20) assert(fx.phase=='preview' and #fx.dice==1 and fx.window.valid)
local old=fx.dice[1].rx fx.stage.think(fx.stage) assert(fx.dice[1].rx>old)
fx.previewAdd(8) assert(#fx.dice==2)
local event={id=8,actor='Hero',title='Attack',card={dice={{sides=20,value=19,kept=true},{sides=8,value=7,kept=true}},rows={{label='Атака',value=24},{label='Урон',value=7}}}}
fx.confirm(event) assert(fx.phase=='rolling')
for i=1,90 do if fx.stage.thinkTime then fx.stage.think(fx.stage) end end
assert(fx.phase=='idle' and fx.dice[1].face.text=='19' and fx.dice[2].face.text=='7')
assert(fx.footer.text:find('24',1,true) and fx.footer.text:find('7',1,true))
fx.event(event) assert(fx.phase=='idle','Duplicate feed events do not replay')
fx.confirm({id=10,actor='Hero',title='D100',card={dice={{sides=100,value=100,kept=true}},rows={{label='1d100',value=100}}}})
for i=1,90 do if fx.stage.thinkTime then fx.stage.think(fx.stage) end end
assert(#fx.dice==2 and fx.dice[1].face.text=='00' and fx.dice[2].face.text=='0','Percentile 100 is a pair of D10 showing 00 and 0')
local settings=fx.options()
settings.others=false
fx.event({id=9,card=event.card}) assert(fx.phase=='idle')
settings.enabled=false fx.previewAdd(6) assert(fx.phase=='idle')
fx.confirm(event) assert(fx.phase=='idle')
settings.enabled=true settings.others=true
fx.open() assert(fx.window.valid)
theme.set('light') assert(fx.window.bgcolor=='#fffefa' and fx.heading.color=='#262522')
theme.set('dark') assert(fx.window.bgcolor=='#252525' and fx.heading.color=='#f1eee6')
local function find(node,text)
 if node.valid and node.text==text then return node end
 for _,c in ipairs(node.children) do local f=find(c,text) if f then return f end end
end
local win=fx.window
find(win,'−').press() assert(fx.options().width==440)
find(win,'Свернуть').press() assert(fx.collapsed)
find(win,'Развернуть').press() assert(not fx.collapsed)
find(win,'Свернуть').press() assert(fx.collapsed)
find(win,'Скрыть').press() assert(fx.hidden and not fx.window and not fx.collapsed)
fx.open() assert(not fx.hidden and fx.window.valid)
assert(find(fx.window,'Свернуть') and not fx.collapsed,'Reopened window restores a drawable expanded stage')
fx.close() assert(not fx.window and fx.phase=='idle')
fx.previewAdd(6) fx.dismiss() fx.confirm(event)
assert(not fx.window,'Closing an in-flight preview must not reopen on its response')
fx.reset() fx.open()
assert(fx.resultText==nil and fx.footer.text=='Следующий бросок появится здесь.','Changing credentials must clear the prior private result')
fx.close()
fx.settings() assert(fx.settingsWindow.valid)
local themed=theme.wrap(gui)
theme.set('light')
assert(themed.Label{color='#FFD66B'}.color=='#76560f')
assert(themed.Label{color='#45CBA6'}.color=='#326349')
settings.enabled=false settings.others=false settings.auto=false
saved['sessionlab_dice_visual_v1']=settings
local reloaded=assert(load(themeSource..'\n'..fxSource..'\nreturn diceFX'))()
assert(reloaded.options().enabled==false and reloaded.options().others==false and reloaded.options().auto==false,'Disabled preferences survive reload')
print('PASS: all standard polyhedra, collisions, bounds, incremental preview, committed faces, dedupe, preferences, both themes, window controls')
