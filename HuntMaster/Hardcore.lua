local _,H=...
-- Hardcore and Self-Found, and where you died: which mobs you were fighting, on every
-- character. The game never tells addons your health, so a death is all there is to learn from.
local FRESH=10  -- seconds a mob stays "in the fight" after it was last seen on you
local MOST=5    -- mobs remembered per death
local DAY=86400
local function readable(v) return v~=nil and (not issecretvalue or not issecretvalue(v)) end
local function yes(fn,...)
    if type(fn)~="function" then return false end
    local ok,v=pcall(fn,...)
    return ok and readable(v) and v==true
end

---------------------------------------------------------------- Rulesets
function H.isHardcore() return yes(C_GameRules and C_GameRules.IsHardcoreActive) end
-- Self-Found: no Auction House, so every item is worth its vendor price. Asked for every
-- item, so the answer is kept for a few seconds; a change clears the prices.
local found
function H.selfFound()
    local now=GetTime()
    if found and now-found.t<10 and now>=found.t then return found.on end
    local on=yes(C_PlayerInfo and C_PlayerInfo.IsSelfFoundActive)
    local changed=found and found.on~=on
    found={t=now,on=on}
    if changed then H.valueReset() H.worthReset() H.farmsReset() end
    return on
end
-- Hardcore below level 60: a dungeon can be entered once a day. Read from this
-- character's own hunts.
function H.dungeonLocked(name)
    local lv=H.level()
    if not H.isHardcore() or not lv or lv>=60 then return false end
    local since=H.now()-DAY
    local function ran(s)
        for _,run in ipairs(s and s.runs or {}) do
            if run.name==name and (run.start or 0)>since then return true end
        end
    end
    if ran(H.liveSession()) then return true end
    for _,r in ipairs(H.db.history) do
        if (r.finish or 0)<since then break end
        if ran(r) then return true end
    end
    return false
end

---------------------------------------------------------------- Deaths
local foes={}
local function check(unit)
    if type(UnitGUID)~="function" or type(UnitDetailedThreatSituation)~="function" then return end
    local g=UnitGUID(unit)
    local id=readable(g) and H.id(g)
    if not id then return end
    local _,_,_,_,v=UnitDetailedThreatSituation("player",unit)
    if readable(v) and type(v)=="number" and v>0 then
        foes[g]={id=id,t=GetTime()}
        H.learn(id,UnitName(unit))
    end
end
local function scan()
    check("target")
    for i=1,40 do check("nameplate"..i) end
end
local function outside()
    -- Battlegrounds and arenas: other players, not mobs.
    if not IsInInstance then return true end
    local inside,kind=IsInInstance()
    if not readable(inside) or not readable(kind) then return not inside end
    return not inside or (kind~="pvp" and kind~="arena")
end
-- Once a second, only while fighting.
function H.foeTick()
    if not H.db.settings.deaths then return end
    local now=GetTime()
    for g,x in pairs(foes) do if now-x.t>FRESH then foes[g]=nil end end
    if UnitAffectingCombat and yes(UnitAffectingCombat,"player") and outside() then scan() end
end
-- PLAYER_DEAD: notes the mobs you were fighting. On Hardcore the hunt is saved at once:
-- it is this character's last.
function H.died()
    local d=H.db
    if d.settings.deaths and H.shared and outside() then
        scan()
        local now,seen,list=GetTime(),{},{}
        for _,x in pairs(foes) do if now-x.t<=FRESH then list[#list+1]=x end end
        table.sort(list,function(a,b)
            if a.t~=b.t then return a.t>b.t end
            return a.id<b.id
        end)
        local n=0
        for _,x in ipairs(list) do
            if not seen[x.id] and n<MOST then
                seen[x.id],n=true,n+1
                local e=H.shared.deaths[x.id] or {n=0}
                H.shared.deaths[x.id]=e
                e.n,e.last,e.lv,e.name=e.n+1,H.now(),H.level(),H.nameOf(x.id)
            end
        end
        if n>0 then H.farmsReset() end
    end
    foes={}
    if H.isHardcore() and d.state~="setup" and d.session then
        d.session.died=true
        local before=d.history[1]
        H.action("stop")
        H.refresh()
        if d.history[1]~=before then
            H.say("Your last hunt is saved in Journal → History.")
            H.recap(d.history[1])
        end
        return true
    end
end
-- Times you died while fighting a mob.
function H.deathsTo(id)
    local e=H.db.settings.deaths and H.shared and H.shared.deaths[id]
    return e and e.n or 0
end
function H.deathText(n) return "you died fighting it "..(n==1 and "once" or n.." times") end
function H.deathTip(tip,id)
    local n=H.deathsTo(id)
    if n==0 then return end
    local c=H.U.C.bad
    tip:AddLine("You died fighting it "..(n==1 and "once" or n.." times"),c[1],c[2],c[3])
    return true
end
