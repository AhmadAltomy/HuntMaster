local _,H=...
-- Mob knowledge shared by every character (HuntMasterShared): what each saved hunt
-- learned about each mob. The running hunt is added on top until it is saved, so
-- nothing is ever counted twice.
local function readable(v) return v~=nil and (not issecretvalue or not issecretvalue(v)) end
local function itemOf(key) return tonumber(tostring(key):match("^(%d+)")) end
H.itemOf=itemOf

function H.initShared(t)
    t=type(t)=="table" and t or {}
    t.mobs=t.mobs or {}
    t.seeded=t.seeded or {}
    t.nodes=t.nodes or {}
    t.nodeNames=t.nodeNames or {}
    -- 4.0.0: farming spots, from the positions of each saved hunt's kills.
    t.spots=t.spots or {}
    -- 4.1.0: dungeons from the runs of saved hunts, by name.
    t.dungeons=t.dungeons or {}
    -- 4.2.0: chases, by item ID. Written as you play, not from saved hunts.
    t.chases=t.chases or {}
    -- 5.0.0: mobs you died fighting, by NPC ID. Written as it happens.
    t.deaths=t.deaths or {}
    t.version=5
    H.shared,H.byItem,H.byNode=t,nil,nil
    return t
end
-- This character's key in the account data. Forever has no realms (the realm reads ""):
-- first name and surname together are unique there. The second return is the key up to
-- 4.3.1, "First-", which characters with the same first name shared.
local function me()
    if not UnitName then return end
    local n,surname=UnitName("player")
    local r=GetNormalizedRealmName and GetNormalizedRealmName()
    if not readable(n) or not readable(r) then return end
    if r~="" then return n.."-"..r end
    if readable(surname) and surname~="" then n=n.." "..surname end
    local first=n:match("^(%S+)%s")
    if first then return n,first.."-" end
    return n.."-"
end
H.me=me
-- A character key as players read it.
function H.charName(who) return who:match("^[^-]+") or who end
local function isSeeded(Sh,key,old) return Sh.seeded[key] or (old and Sh.seeded[old]) end
local function slot(m,id)
    local x=m.items[id]
    if not x then x={q=0,d=0} m.items[id]=x end
    return x
end
-- Adds one saved hunt's kill ledger.
function H.absorb(r)
    local Sh=H.shared
    if not Sh or type(r)~="table" or type(r.ledger)~="table" then return end
    local names={}
    for _,item in pairs(r.loot or {}) do
        if item.id and item.link then names[item.id]=item.link:match("|h%[(.-)%]|h") end
    end
    for id,k in pairs(r.ledger) do
        if (k.n or 0)>0 or (k.looted or 0)>0 then
            local m=Sh.mobs[id]
            if not m then
                m={n=0,looted=0,xp=0,coins=0,hunts=0,items={}}
                Sh.mobs[id]=m
            end
            if type(k.name)=="string" and not k.name:find("^NPC #") then m.name=k.name end
            m.n,m.looted=m.n+(k.n or 0),m.looted+(k.looted or 0)
            m.xp,m.coins=m.xp+(k.xp or 0),m.coins+(k.coins or 0)
            m.hunts=m.hunts+1
            m.last=math.max(m.last or 0,r.finish or r.start or 0)
            for key,q in pairs(k.items or {}) do
                local iid=itemOf(key)
                if iid then
                    local x=slot(m,iid)
                    x.q=x.q+q
                    x.nm=x.nm or names[iid]
                end
            end
            for iid,c in pairs(k.drops or {}) do
                iid=tonumber(iid)
                if iid then local x=slot(m,iid) x.d=x.d+c end
            end
        end
    end
    for key,x in pairs(r.nodes or {}) do
        if (x.n or 0)>0 then
            local m=Sh.nodes[key]
            if not m then
                m={kind=x.kind,n=0,hunts=0,items={}}
                Sh.nodes[key]=m
            end
            m.n,m.hunts=m.n+x.n,m.hunts+1
            for k,q in pairs(x.items or {}) do
                local iid=itemOf(k)
                if iid then m.items[iid]=(m.items[iid] or 0)+q end
            end
        end
    end
    H.byItem,H.byNode=nil,nil
    if H.absorbSpot then H.absorbSpot(r) end
    if H.absorbRuns then H.absorbRuns(r) end
end
-- Each character adds its own saved hunts once.
function H.seedShared()
    local Sh,key,old=H.shared,me()
    if not Sh or not key or isSeeded(Sh,key,old) or not H.db then return end
    local list=H.db.history or {}
    for i=#list,1,-1 do H.absorb(list[i]) end
    Sh.seeded[key]=true
end
-- 4.3.0: corpse "nodes" moved back to their mobs in this character's saved hunts
-- (H.repairNodes) are moved the same way in the account data, when those hunts are in it.
function H.repairShared(moves)
    local Sh,key,old=H.shared,me()
    if not Sh or type(moves)~="table" or not key or not isSeeded(Sh,key,old) then return end
    for _,x in ipairs(moves) do
        local node=Sh.nodes[x.key]
        if node then
            node.n=node.n-x.n
            for iid,q in pairs(x.items) do
                if node.items[iid] then
                    node.items[iid]=node.items[iid]-q
                    if node.items[iid]<=0 then node.items[iid]=nil end
                end
            end
            if node.n<=0 then Sh.nodes[x.key]=nil end
        end
        local m=Sh.mobs[x.id]
        if m then
            m.looted=m.looted+x.n
            for iid,q in pairs(x.items) do
                local it=slot(m,iid)
                it.q,it.d=it.q+q,it.d+math.min(q,x.n)
            end
        end
    end
    H.byItem,H.byNode=nil,nil
end
-- Rebuild from this character's history. Other characters add theirs at their next login.
function H.rebuildShared()
    local Sh=H.shared
    if not Sh then return end
    Sh.mobs,Sh.seeded,Sh.nodes,Sh.spots,Sh.dungeons={},{},{},{},{}
    H.byItem,H.byNode=nil,nil
    H.seedShared()
end
function H.clearShared()
    local Sh=H.shared
    if not Sh then return end
    Sh.mobs,Sh.nodes,Sh.spots,Sh.dungeons,Sh.deaths={},{},{},{},{}
    H.byItem,H.byNode=nil,nil
    local key=me()
    if key then Sh.seeded[key]=true end
end
function H.sharedCount()
    local n,nodes=0,0
    for _ in pairs(H.shared and H.shared.mobs or {}) do n=n+1 end
    for _ in pairs(H.shared and H.shared.nodes or {}) do nodes=nodes+1 end
    return n,nodes
end
-- Mobs known to drop an item: {[itemID]={[npcID]=true}}.
function H.dropIndex()
    if H.byItem then return H.byItem end
    local idx={}
    for id,m in pairs(H.shared and H.shared.mobs or {}) do
        for iid in pairs(m.items) do
            idx[iid]=idx[iid] or {}
            idx[iid][id]=true
        end
    end
    H.byItem=idx
    return idx
end
-- The running hunt while it is not saved yet.
function H.liveSession()
    local d=H.db
    local s=d and d.session
    if s and s.ledger and d.state~="setup" and d.saved~=s.id then return s end
end
-- Everything known about a mob: saved hunts plus the running one.
function H.mobInfo(id)
    local m=H.shared and H.shared.mobs[id]
    local s=H.liveSession()
    local k=s and s.ledger[id]
    if not m and not k then return end
    local out={id=id,n=0,looted=0,xp=0,coins=0,hunts=0,items={}}
    out.name=(k and k.name and not k.name:find("^NPC #") and k.name) or (m and m.name) or H.nameOf(id)
    if m then
        out.n,out.looted,out.xp,out.coins,out.hunts=m.n,m.looted,m.xp,m.coins,m.hunts
        for iid,x in pairs(m.items) do out.items[iid]={q=x.q,d=x.d,nm=x.nm} end
    end
    if k then
        out.n,out.looted=out.n+(k.n or 0),out.looted+(k.looted or 0)
        out.xp,out.coins=out.xp+(k.xp or 0),out.coins+(k.coins or 0)
        for key,q in pairs(k.items or {}) do
            local iid=itemOf(key)
            if iid then local x=slot(out,iid) x.q=x.q+q end
        end
        for iid,c in pairs(k.drops or {}) do
            local x=slot(out,iid)
            x.d=x.d+c
        end
    end
    return out
end
function H.itemLabel(iid,fallback)
    local name=C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(iid)
    if readable(name) and name then return name end
    return fallback or ("Item #"..iid)
end
-- Loot value per looted corpse: coins plus items at today's prices.
function H.corpseValue(info)
    if not info or info.looted<=0 then return end
    local total=info.coins
    for iid,x in pairs(info.items) do total=total+x.q*(H.itemWorth(iid) or 0) end
    return total/info.looted
end
local function pct(c)
    if c<=0 then return "0%" end
    if c<.01 then return "<1%" end
    return math.floor(c*100+.5).."%"
end
H.pct=pct
-- Drops sorted with item goals first, then by drop chance.
function H.mobDrops(info)
    local goals={}
    for _,g in ipairs(H.db.items) do goals[g.id]=true end
    local list={}
    if info.looted>0 then
        for iid,x in pairs(info.items) do
            local c=x.d>0 and x.d/info.looted or 0
            if c>0 or x.q>0 then list[#list+1]={id=iid,chance=c,each=x.q/info.looted,goal=goals[iid],nm=x.nm} end
        end
    end
    table.sort(list,function(a,b)
        if (a.goal and 1 or 0)~=(b.goal and 1 or 0) then return a.goal and true or false end
        if a.chance~=b.chance then return a.chance>b.chance end
        return a.id<b.id
    end)
    return list
end

---------------------------------------------------------------- Mob tooltips
local ACCENT={1,.8,.4}
function H.mobTip(tip,id,full)
    local d=H.db
    local S=d.settings
    local info=H.mobInfo(id)
    local hunting=d.state~="setup"
    local goal=hunting and H.find(id)
    if not info and not goal then return H.dbTip(tip,id,full) end
    local parts={}
    if info and info.n>0 then parts[#parts+1]=H.group(info.n).." kill"..(info.n==1 and "" or "s") end
    local per=H.corpseValue(info)
    if per and per>0 then parts[#parts+1]=H.short(per).."/kill" end
    if info and info.xp>0 and info.n>0 then parts[#parts+1]=H.group(math.floor(info.xp/info.n+.5)).." XP" end
    tip:AddDoubleLine("HuntMaster",table.concat(parts,"  •  "),ACCENT[1],ACCENT[2],ACCENT[3],1,1,1)
    if goal and (H.mode()=="Individual") then
        tip:AddDoubleLine("Target",H.group(goal.n).." / "..H.group(goal.goal),ACCENT[1],ACCENT[2],ACCENT[3],1,1,1)
    elseif goal then
        tip:AddDoubleLine("This hunt",H.group(goal.n).." kill"..(goal.n==1 and "" or "s"),ACCENT[1],ACCENT[2],ACCENT[3],1,1,1)
    end
    local drops=info and H.mobDrops(info) or {}
    local limit=full and 6 or (S.tipDrops or 3)
    local good=H.U and H.U.C and H.U.C.good or {.4,.85,.45}
    if full then
        for i=1,math.min(limit,#drops) do
            local x=drops[i]
            local c=x.goal and good or {.8,.8,.8}
            tip:AddDoubleLine((x.goal and "Goal: " or "")..H.itemLabel(x.id,x.nm),pct(x.chance)..("  •  %.1f each"):format(x.each),c[1],c[2],c[3],1,1,1)
        end
        if info and info.looted>0 then
            tip:AddDoubleLine("Looted",H.group(info.looted).." of "..H.group(info.n),.56,.6,.66,.8,.8,.8)
            if info.coins>0 then tip:AddDoubleLine("Coins per corpse",H.short(info.coins/info.looted),.56,.6,.66,.8,.8,.8) end
        end
        if info and info.hunts>0 then tip:AddDoubleLine("Saved hunts",H.group(info.hunts),.56,.6,.66,.8,.8,.8) end
    elseif limit>0 and #drops>0 then
        local out={}
        for i=1,math.min(limit,#drops) do
            local x=drops[i]
            local text=H.itemLabel(x.id,x.nm).." "..pct(x.chance)
            out[#out+1]=x.goal and ("|cff61db7aGoal: "..text.."|r") or text
        end
        tip:AddLine(table.concat(out,"  •  "),.8,.8,.8)
    end
    return true
end
local function onUnit(tooltip,data)
    local d=H.db
    if not d or tooltip~=GameTooltip or (tooltip.IsForbidden and tooltip:IsForbidden()) then return end
    local S=d.settings
    if S.mobTips=="Off" or (S.tipsHunting and d.state=="setup") then return end
    local g=data and data.guid
    if not readable(g) or type(g)~="string" then return end
    local id=H.id(g)
    if not id then return end
    local shift=IsShiftKeyDown and IsShiftKeyDown()
    local shown=H.mobTip(tooltip,id,S.mobTips=="Full" or (readable(shift) and shift))
    local died=H.deathTip(tooltip,id)
    if H.chaseMobTip(tooltip,id) or shown or died then tooltip:Show() end
end
H.onUnitTip=onUnit
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    pcall(TooltipDataProcessor.AddTooltipPostCall,Enum.TooltipDataType.Unit,onUnit)
end
