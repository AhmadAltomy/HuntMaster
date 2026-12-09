local H={}
local now=0
function GetTime() return now end
local units={player="Player-1-2",pet="Pet-1-2"}
function UnitGUID(u) return units[u] end
function UnitName() return "Spider" end
function UnitCanAttack() return true end
function UnitIsTapDenied() return false end
function UnitIsDead() return false end
function UnitDetailedThreatSituation() return nil,nil,nil,nil,100 end
StaticPopupDialogs,SlashCmdList,UISpecialFrames={},{},{}
local frame
local methods={}
local function make()
    return setmetatable({scripts={},x=0},{__index=methods})
end
function CreateFrame(_,name)
    local w=make()
    frame=frame or w
    if name then _G[name]=w end
    return w
end
methods.CreateFontString=make
methods.CreateTexture=make
function methods:SetScript(k,v) self.scripts[k]=v end
function methods:SetPoint(_,x) self.x=x end
function methods:GetPoint() return nil,nil,nil,self.x end
function methods:SetText(v) self.text=v end
function methods:GetText() return self.text end
function methods:GetFrameLevel() return 1 end
function methods:GetWidth() return 150 end
methods.GetHeight=methods.GetWidth
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:SetShown(v) self.shown=v end
function methods:IsShown() return self.shown end
-- Unknown CamelCase methods are no-ops; unset lowercase fields stay nil as in the client.
setmetatable(methods,{__index=function(_,k) if type(k)=="string" and k:match("^%u") then return function() end end end})
Minimap,UIParent=make(),make()
-- Load order comes from the TOC, as in the client.
for line in io.lines("HuntMaster/HuntMaster.toc") do
    local file=line:match("^([%w_]+)%.lua%s*$")
    if file then assert(loadfile("HuntMaster/"..file..".lua"))("HuntMaster",H) end
end
local function event(...) frame.scripts.OnEvent(frame,...) end
event("ADDON_LOADED","HuntMaster")
local d=H.db
local function guid(i) return "Creature-0-1-2-3-42-"..i end
units.target=guid(1)
local cmd=SlashCmdList.HUNTMASTER
cmd("add 100")
assert(H.add("42","Spider",1))
assert(not H.add("43","Wolf",50))
cmd("start")
assert(d.state=="running" and HuntMasterTracker.shown)
local a,b=unpack(d.mobs)
event("PARTY_KILL",units.player,guid(1))
event("PARTY_KILL",units.player,guid(1))
event("PARTY_KILL",units.pet,guid(2))
event("PARTY_KILL","Other",guid(3))
event("PARTY_KILL",units.player,"Player-1-3")
assert(a.n==2)
units.target=guid(3)
event("UNIT_HEALTH","target")
event("PARTY_KILL","Other",guid(3))
assert(a.n==2)
event("CHAT_MSG_COMBAT_XP_GAIN","Spider dies, you gain 50 experience.")
assert(a.n==3)
cmd("pause")
frame.scripts.OnUpdate(frame,90)
event("PARTY_KILL",units.player,guid(4))
assert(a.n==3 and d.elapsed==0)
cmd("resume")
frame.scripts.OnUpdate(frame,1200)
H.adjust(a,92)
assert(H.stats().rate==285)
H.adjust(a,5)
assert(H.stats().rate==300)
H.adjust(b,35)
local eta=H.stats().eta
H.adjust(a,10)
local s=H.stats()
assert(s.total==145 and s.progress==135 and s.goal==150 and eta==s.eta)
H.adjust(b,15)
H.refresh()
assert(d.state=="complete")
H.action("continue")
assert(H.mode()=="Free" and H.stats().total==160)
H.action("reset")
assert(H.mode()=="Individual" and a.n==0)
H.init(d)
assert(d.state=="paused")
H.action("stop")
d.mode,d.goal="Combined",2
H.start()
H.adjust(a,-1)
assert(a.n==0)
H.adjust(a,1)
H.adjust(b,1)
assert(d.state=="complete")
H.action("stop")
d.mode="Free"
for i=1,8 do H.add(tostring(i),"Mob",1) end
cmd("start")
H.adjust(a,500)
H.refresh()
assert(d.state=="running" and H.stats().goal==0)
print("PASS: Lua 5.1 engine, simulated events, UI and session lifecycle")
local t=HuntMasterTracker
assert(t.mini.shown and not t.pause.shown)
t.mini.detail.scripts.OnClick()
assert(t.pause.shown and t.fold.shown and not t.mini.shown)
cmd("compact")
assert(t.mini.shown and not t.pause.shown)
H.action("stop")
d.mode="Combined"
H.start()
H.adjust(a,d.goal)
H.refresh()
assert(t.finish.shown and not t.mini.shown)
t.more.scripts.OnClick()
assert(t.mini.shown and not t.finish.shown)
print("PASS: compact, expanded, completion and continue")
