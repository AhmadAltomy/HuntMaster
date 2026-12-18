local _,H=...
-- Chase: one rare item, tried for across hunts and characters. A try is a corpse you loot
-- of a mob that drops it, or a node or catch that yields it, with or without a hunt.
-- Each try with a known drop chance p adds −ln(1−p), so the chance you would have the item
-- by now is 1−exp(−miss). Chases live in HuntMasterShared and are written as you play: they
-- are not rebuilt from saved hunts, and clearing the mob database keeps them.
local MAXP=.99      -- no source is a sure drop
local FORGET=900    -- a corpse or node counts once for 15 minutes
local LINE=600      -- the tracker line shows for 10 minutes after a try
local PUSHED=3      -- "You receive item" counts only this soon after a loot window
local LN2=math.log(2)
local function readable(v) return v~=nil and (not issecretvalue or not issecretvalue(v)) end
local function store() return H.shared and H.shared.chases end
local function changed()
    H.dirty=H.dirty or GetTime()
    if H.redraw then H.redraw() end
end
local looted={}
local goals={}
H.chaseItem=function(x)
    if type(x)=="number" then return x end
    if type(x)~="string" then return end
    return tonumber(x:match("item:(%d+)") or x:match("^%s*(%d+)%s*$"))
end

---------------------------------------------------------------- The list
function H.chase(iid) local t=store() return t and t[iid] end
function H.chaseAdd(x)
    local t=store()
    local iid=H.chaseItem(x)
    if not t or not iid then return nil,"Name an item: shift-click it, drag it here, or give its ID." end
    local c=t[iid]
    if c and not c.done then return nil,(c.name or "That item").." is already a chase." end
    local name,link
    if C_Item and C_Item.GetItemInfo then name,link=C_Item.GetItemInfo(iid) end
    if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(iid) end
    if not link and type(x)=="string" and x:find("|Hitem:",1,true) then link=x end
    if c then
        -- Found before: chase one more.
        c.done,c.goal=nil,#c.found+1
    else
        c={id=iid,name=name or H.itemLabel(iid),link=link,added=H.now(),goal=1,tries=0,total=0,miss=0,unknown=0,
            chars={},from={},found={}}
        t[iid]=c
    end
    changed()
    return c
end
function H.chaseRemove(iid)
    local t=store()
    if t then t[iid]=nil end
    if H.lastTry and H.lastTry.id==iid then H.lastTry=nil end
    changed()
end
H.chaseAgain=H.chaseAdd
-- Active chases first, likeliest by now first; then the found ones, latest first.
function H.chases()
    local out={}
    for _,c in pairs(store() or {}) do
        c.name=c.name or H.itemLabel(c.id)
        out[#out+1]=c
    end
    local function last(c) local f=c.found[#c.found] return f and f.at or 0 end
    table.sort(out,function(a,b)
        if (a.done or false)~=(b.done or false) then return not a.done end
        if a.done then if last(a)~=last(b) then return last(a)>last(b) end
        elseif a.miss~=b.miss then return a.miss>b.miss
        elseif a.tries~=b.tries then return a.tries>b.tries end
        return a.id<b.id
    end)
    return out
end
function H.chasing()
    local t=store()
    if not t or not H.db.settings.chase then return false end
    for _,c in pairs(t) do if not c.done then return true end end
    return false
end

---------------------------------------------------------------- Sources and luck
-- Every mob, node and catch known to give the item, with your data blended with the
-- database's (Drops.lua). Cached there for a second.
function H.chaseSources(iid)
    local g=goals[iid]
    if not g then
        g={id=iid,goal=1,n=0,all=true}
        goals[iid]=g
    end
    return H.dropInfo(g)
end
-- The chance a try at this source gives the item: false when it is a source of unknown
-- chance, nil when it is not a source.
local function chanceAt(iid,mob,node)
    local info=H.chaseSources(iid)
    if node then
        for _,x in ipairs(info.nodes) do
            if x.key==node then return x.per>0 and math.min(MAXP,x.per) or false end
        end
        return
    end
    for _,x in ipairs(info.sources) do
        if x.id==mob then return x.chance>0 and math.min(MAXP,x.chance) or false end
    end
end
H.chanceAt=chanceAt
local function bestSource(iid)
    local info=H.chaseSources(iid)
    local best
    for _,x in ipairs(info.sources) do
        if x.chance>0 and (not best or x.chance>best.p) then best={id=x.id,name=x.name,p=math.min(MAXP,x.chance),src=x.src} end
    end
    for _,x in ipairs(info.nodes) do
        if x.per>0 and (not best or x.per>best.p) then best={node=x.key,name=x.name,p=math.min(MAXP,x.per)} end
    end
    return best
end
local function needed(miss,p,q)
    local per=-math.log(1-p)
    return math.max(0,math.ceil((-math.log(1-q)-miss)/per-1e-9))
end
-- chance: how likely you were to have it by now (nil before a try with a known chance).
-- best: the likeliest source; to50/to90/to99: tries left there for that chance;
-- hours50: the time for to50 at your pace for that mob (mobs only).
function H.chaseLuck(c)
    local out={}
    if c.tries>c.unknown then out.chance=1-math.exp(-c.miss) end
    local best=bestSource(c.id)
    out.best=best
    if best then
        out.to50,out.to90,out.to99=needed(c.miss,best.p,.5),needed(c.miss,best.p,.9),needed(c.miss,best.p,.99)
        out.each=math.ceil(LN2/-math.log(1-best.p)-1e-9)
        if best.id then
            local pace=H.mobPace(best.id)
            if pace and pace>0 then out.hours50=out.to50/pace end
        end
    end
    return out
end
local function pct(v) return ("%d%%"):format(math.floor(v*100+.5)) end
H.chancePct=pct
-- Corpses of its sources looted in saved hunts before the chase began, for the hover.
function H.chaseEarlier(c)
    local n=0
    local mobs=H.shared and H.shared.mobs or {}
    for _,x in ipairs(H.chaseSources(c.id).sources) do
        local m=mobs[x.id]
        if m then n=n+(m.looted or 0) end
    end
    return n
end

---------------------------------------------------------------- Tries and drops
-- H.lootReady: one corpse, node or catch in the loot window. mob is the NPC ID of a corpse
-- looted for its drops, node the gathering key (herb, vein, skinned corpse, fishing).
function H.chaseTry(guid,mob,node)
    local t=store()
    local d=H.db
    if not t or not d or not d.settings.chase or not readable(guid) or type(guid)~="string" then return end
    if not (mob or node) or not next(t) then return end
    local key=guid..":"..(node or "loot")
    local now=GetTime()
    if looted[key] then return end
    for k,at in pairs(looted) do if now-at>FORGET then looted[k]=nil end end
    looted[key]=now
    local tried
    for iid,c in pairs(t) do
        if not c.done then
            local p=chanceAt(iid,mob,node)
            if p~=nil then
                c.tries,c.total=c.tries+1,(c.total or 0)+1
                if p then c.miss=c.miss-math.log(1-p) else c.unknown=c.unknown+1 end
                local me,old=H.me()
                me=me or "?"
                -- Tries counted under the first name alone (up to 4.3.1).
                if old and c.chars[old] then c.chars[me],c.chars[old]=(c.chars[me] or 0)+c.chars[old],nil end
                c.chars[me]=(c.chars[me] or 0)+1
                local src=node or mob
                c.from[src]=(c.from[src] or 0)+1
                H.lastTry={id=iid,t=now}
                tried=true
            end
        end
    end
    if tried then changed() end
end
local function zone()
    local z=GetRealZoneText and GetRealZoneText()
    return readable(z) and z~="" and z or nil
end
-- A chased item reached your bags as loot: from its chat line, or from the loot window
-- when the line was secret. "You receive item" lines (pushed) count only right after a
-- loot window, never purchases, mail or trades (H.busy is checked by the caller).
function H.chaseLoot(link,n,pushed)
    local t=store()
    local d=H.db
    if not t or not d.settings.chase or type(link)~="string" then return end
    local _,iid=H.variant(link)
    local c=iid and t[iid]
    if not c or c.done then return end
    if pushed and not (H.lootAt and GetTime()-H.lootAt<=PUSHED) then return end
    local chance=c.tries>c.unknown and 1-math.exp(-c.miss) or nil
    local try=c.tries
    c.found[#c.found+1]={at=H.now(),try=try,char=H.me(),zone=zone(),luck=chance}
    -- Chat links come without their color: keep a colored one when known.
    c.link=c.link or link
    local s=d.session
    if s and d.state~="setup" then
        s.chased=s.chased or {}
        table.insert(s.chased,{id=iid,link=link,try=try})
    end
    c.tries,c.miss,c.unknown=0,0,0
    if #c.found>=c.goal then c.done=true end
    if H.lastTry and H.lastTry.id==iid and c.done then H.lastTry=nil end
    if d.settings.alertChase then
        H.queueAlert("chase",("Chase over: %s on try %s%s."):format(c.link,H.group(math.max(1,try)),
            chance and (" (you had a %s chance by now)"):format(pct(chance)) or ""))
    end
    changed()
end

---------------------------------------------------------------- Tracker line and hovers
function H.chaseShown(s)
    local d=H.db
    local S=d.settings
    if not S.chase or S.chaseLine=="Off" or not s or d.state=="setup" then return false end
    local x=H.lastTry
    local c=x and H.chase(x.id)
    return c~=nil and not c.done and GetTime()-x.t<=LINE
end
local function triesText(c)
    local luck=H.chaseLuck(c)
    return H.group(c.tries).." tr"..(c.tries==1 and "y" or "ies")..(luck.chance and ("  •  "..pct(luck.chance)) or "")
end
function H.chaseName(c) return (c.link and c.link:match("|h%[(.-)%]|h")) or c.name or H.itemLabel(c.id) end
-- "Chase: Hand of Edward", "213 tries • 71%".
function H.chaseText()
    local x=H.lastTry
    local c=x and H.chase(x.id)
    if not c or not H.chaseShown(H.db.session) then return "","" end
    return "Chase: "..H.chaseName(c),triesText(c)
end
-- One chase's details, for the tracker line, the Goals tab and item tooltips.
function H.chaseLines(tip,c)
    local function line(label,value,dim)
        local v=dim and .56 or .8
        tip:AddDoubleLine(label,value,v,v+.04,v+.1,1,1,1)
    end
    local luck=H.chaseLuck(c)
    line("Tries",H.group(c.tries)..((c.total or 0)>c.tries and ("  ("..H.group(c.total).." in all)") or ""))
    if luck.chance then line("Chance by now",pct(luck.chance)) end
    if c.unknown>0 then line("Tries of unknown chance",H.group(c.unknown),true) end
    if luck.best then
        line("Best source",luck.best.name.."  "..pct(luck.best.p))
        line("Tries for 50% / 90%",H.group(luck.to50).." / "..H.group(luck.to90)..(luck.hours50 and ("  (~"..H.shortTime(luck.hours50*3600).." to 50%)") or ""))
    else
        tip:AddLine("No known source yet: tries count once you loot it, or with LibForeverData.",.56,.6,.66,true)
    end
    local chars={}
    for who,n in pairs(c.chars) do chars[#chars+1]={who=who,n=n} end
    table.sort(chars,function(a,b) if a.n~=b.n then return a.n>b.n end return a.who<b.who end)
    if #chars>1 then
        for _,x in ipairs(chars) do line("   "..H.charName(x.who),H.group(x.n),true) end
    end
    for _,f in ipairs(c.found) do
        line("Found",("try %s  •  %s"):format(H.group(math.max(1,f.try)),f.at and H.ago(H.now()-f.at) or "")
            ..(f.luck and ("  •  luckier than "..pct(1-f.luck)) or ""))
    end
end
function H.chaseTip(tip)
    local list={}
    for _,c in ipairs(H.chases()) do if not c.done then list[#list+1]=c end end
    local x=H.lastTry
    local first=x and H.chase(x.id)
    if not first then return end
    tip:SetText("Chase: "..H.chaseName(first),1,.84,.3)
    H.chaseLines(tip,first)
    if #list>1 then
        tip:AddLine(" ")
        for _,c in ipairs(list) do
            if c~=first then tip:AddDoubleLine(H.chaseName(c),triesText(c),.8,.8,.8,1,1,1) end
        end
    end
    tip:AddLine("A try is a corpse you loot of a mob that drops it, or a node or catch that yields it. Journal → Goals.",.56,.6,.66,true)
end

---------------------------------------------------------------- Tooltips
local function onItem(tooltip,data)
    local d=H.db
    if not d or not d.settings.chaseTips or tooltip~=GameTooltip or (tooltip.IsForbidden and tooltip:IsForbidden()) then return end
    local id=data and data.id
    if not readable(id) or type(id)~="number" then return end
    local c=H.chase(id)
    if not c then return end
    local accent=H.U and H.U.C and H.U.C.accent or {1,.62,.26}
    if c.done then
        local f=c.found[#c.found]
        tooltip:AddDoubleLine("HuntMaster chase","found on try "..H.group(math.max(1,f and f.try or 0)),accent[1],accent[2],accent[3],1,1,1)
    else
        tooltip:AddDoubleLine("HuntMaster chase",triesText(c).." by now",accent[1],accent[2],accent[3],1,1,1)
    end
    tooltip:Show()
end
H.onItemTip=onItem
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
    pcall(TooltipDataProcessor.AddTooltipPostCall,Enum.TooltipDataType.Item,onItem)
end
-- Mob tooltips: the chases this mob drops.
function H.chaseMobTip(tip,id)
    local d=H.db
    if not d.settings.chaseTips or not H.chasing() then return end
    local good=H.U and H.U.C and H.U.C.good or {.4,.85,.45}
    local added
    for _,c in ipairs(H.chases()) do
        if not c.done then
            local p=chanceAt(c.id,id)
            if p~=nil then
                tip:AddDoubleLine("Chase: "..H.chaseName(c),(p and (pct(p).."  •  ") or "")..triesText(c),good[1],good[2],good[3],1,1,1)
                added=true
            end
        end
    end
    return added
end
