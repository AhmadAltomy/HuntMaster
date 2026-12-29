local _,H=...
-- Kill ledger: every credited kill, with the XP, coins and items each mob gave.
-- Also mob names, critters, recent rates and auto-pause.
local function readable(v) return v~=nil and (not issecretvalue or not issecretvalue(v)) end
local function yes(fn,...)
    if type(fn)~="function" then return false end
    local v=fn(...)
    return readable(v) and v and true or false
end

---------------------------------------------------------------- Names and critters
local NAMES_MAX=3000
function H.nameOf(id)
    return H.db.names[id] or ("NPC #"..id)
end
function H.learn(id,name)
    local d=H.db
    if not id or not readable(name) or type(name)~="string" or name=="" then return end
    if d.names[id]==name then return end
    if not d.names[id] then
        d.nameCount=(d.nameCount or 0)+1
        -- Keep the saved list bounded; names of listed mobs survive.
        if d.nameCount>NAMES_MAX then
            local keep,n={},0
            for _,m in ipairs(d.mobs) do if d.names[m.id] then keep[m.id]=d.names[m.id] n=n+1 end end
            d.names,d.nameCount=keep,n+1
        end
    end
    d.names[id]=name
    local placeholder="NPC #"..id
    for _,m in ipairs(d.mobs) do if m.id==id and m.name==placeholder then m.name=name end end
    local s=d.session
    local k=s and s.ledger and s.ledger[id]
    if k and k.name==placeholder then k.name=name end
end
-- Critter and pet creature types in the client's language (8 Critter, 12 Non-combat Pet).
local critter
local function critterType(t)
    if not critter then
        critter={Critter=true,["Non-combat Pet"]=true}
        local C=C_CreatureInfo
        if C and type(C.GetCreatureTypeInfo)=="function" then
            for _,id in ipairs({8,12}) do
                local ok,info=pcall(C.GetCreatureTypeInfo,id)
                if ok and type(info)=="table" and readable(info.name) and type(info.name)=="string" then critter[info.name]=true end
            end
        end
    end
    return critter[t]==true
end
-- Called for target, mouseover, nameplate and threat units.
function H.see(unit)
    if not H.db or type(UnitGUID)~="function" then return end
    local g=UnitGUID(unit)
    if not readable(g) then return end
    local id=H.id(g)
    if not id then return end
    H.learn(id,UnitName(unit))
    if type(UnitCreatureType)=="function" then
        local t=UnitCreatureType(unit)
        if readable(t) and t then H.db.critters[id]=critterType(t) or yes(UnitIsWildBattlePet,unit) or nil end
    end
end
-- Unlisted mobs count unless ignored, removed from this hunt, or known critters.
function H.countable(id)
    local d=H.db
    if not id or d.ignore[id] then return false end
    local s=d.session
    if s and s.skip and s.skip[id] then return false end
    if d.settings.ignoreCritters and d.critters[id] then return false end
    return true
end

---------------------------------------------------------------- Ledger
function H.kill(id)
    local s=H.db.session
    local k=s.ledger[id]
    if not k then
        k={id=id,name=H.nameOf(id),n=0,xp=0,rested=0,looted=0,coins=0,items={},drops={}}
        s.ledger[id]=k
    end
    return k
end
-- Listed mobs: the ledger count follows the goal count (corrections included).
function H.syncKill(m)
    local d=H.db
    if d.state=="setup" or not d.session or not d.session.ledger then return end
    local k=H.kill(m.id)
    k.n=m.n
    if m.name and not m.name:find("^NPC #") then k.name=m.name end
end
function H.allKills(s)
    local n=0
    for _,k in pairs(s and s.ledger or {}) do n=n+k.n end
    return n
end
-- Coins plus attributed items at the session's current prices.
function H.mobValue(k,v)
    local total=k.coins or 0
    for key,n in pairs(k.items or {}) do
        local q=v and v.lines[key]
        total=total+(q and (q.net or q.price) or 0)*n
    end
    return total
end
-- Sorted ledger: listed mobs and other kills, most kills first.
function H.kills(s)
    local out={}
    for _,k in pairs(s and s.ledger or {}) do if k.n>0 or k.looted>0 then out[#out+1]=k end end
    table.sort(out,function(a,b)
        if a.n~=b.n then return a.n>b.n end
        return a.id<b.id
    end)
    return out
end

---------------------------------------------------------------- Recent rates
-- Entries are stamped with active time, so pauses never dilute "now" rates.
local WINDOW=900
local rings
local start=0
-- quest, killxp and rested are parts of xp, for the level time; the charts do not need them.
local PART={quest=true,killxp=true,rested=true}
local function empty() return {kills={},xp={},coins={},loot={},quest={},killxp={},rested={}} end
function H.resetRates()
    rings=empty()
    if H.xpReset then H.xpReset() end
    start=H.db and H.db.elapsed or 0
    H.lastActive=start
end
rings=empty()
function H.note(kind,amount,key)
    local d=H.db
    local r=rings[kind]
    r[#r+1]={e=d.elapsed,v=amount,key=key}
    if not PART[kind] then H.timelineNote(kind,amount,key) end
end
-- Gains by active time: 5-minute blocks for the Journal's Timeline, kept with the hunt, and
-- the last 60 single minutes for the tracker's chart, dropped when the hunt is saved.
H.BUCKET=300
local MINUTES=60
local function add(list,i,kind,amount,key)
    local t=list[i]
    if not t then
        t={k=0,xp=0,c=0,loot={}}
        list[i]=t
    end
    if kind=="kills" then t.k=t.k+amount
    elseif kind=="xp" then t.xp=t.xp+amount
    elseif kind=="coins" then t.c=t.c+amount
    elseif kind=="loot" and key then t.loot[key]=(t.loot[key] or 0)+amount end
end
function H.timelineNote(kind,amount,key)
    local d=H.db
    local s=d.session
    if not s or d.state=="setup" then return end
    s.timeline,s.minutes=s.timeline or {},s.minutes or {}
    local secs=H.activeSecs(s)
    add(s.timeline,math.floor(secs/H.BUCKET)+1,kind,amount,key)
    local m=math.floor(secs/60)+1
    if not s.minutes[m] then
        for i in pairs(s.minutes) do if i<=m-MINUTES then s.minutes[i]=nil end end
    end
    add(s.minutes,m,kind,amount,key)
end
function H.pace(kind)
    local d=H.db
    local s=d.session
    if not s then return end
    local window=math.min(WINDOW,d.elapsed-math.max(start,s.offset or 0))
    if window<60 then return end
    local from=d.elapsed-WINDOW
    local lines=kind=="loot" and H.value(s).lines
    local r,sum=rings[kind],0
    for i=#r,1,-1 do
        local x=r[i]
        if x.e<from then table.remove(r,i)
        elseif lines then
            local q=lines[x.key]
            sum=sum+(q and (q.net or q.price) or 0)*x.v
        else sum=sum+x.v end
    end
    return sum*3600/window
end
-- The hunt's zone is where most of its kills happen, not where it started.
function H.countZone(s)
    local z=GetRealZoneText and GetRealZoneText()
    if not s or type(z)~="string" or z=="" or (issecretvalue and issecretvalue(z)) then return end
    s.zones=s.zones or {}
    s.zones[z]=(s.zones[z] or 0)+1
    if not s.zone or s.zones[z]>(s.zones[s.zone] or 0) then s.zone=z end
end
-- True once the window holds 15 active minutes of this hunt.
function H.paceReady()
    local d=H.db
    local s=d.session
    return s and d.elapsed-math.max(start,s.offset or 0)>=WINDOW or false
end
-- The highest level, or nil when the client does not say.
function H.levelCap()
    local cap=(GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or (GetMaxPlayerLevel and GetMaxPlayerLevel())
    return type(cap)=="number" and cap or nil
end
-- No XP to track at the level cap or with XP turned off.
function H.maxLevel()
    if IsXPUserDisabled and IsXPUserDisabled() then return true end
    local need=UnitXPMax and UnitXPMax("player")
    if need==0 then return true end
    local cap=H.levelCap()
    local level=UnitLevel and UnitLevel("player")
    if not cap or type(level)~="number" then return false end
    return level>=cap
end
function H.valuePace()
    local c=H.pace("coins")
    if c then return c+(H.pace("loot") or 0) end
end

---------------------------------------------------------------- Auto-pause
H.lastActive=0
function H.activity()
    local d=H.db
    H.lastActive=d.elapsed
    if d.state=="paused" and (d.auto=="idle" or d.auto=="reload") then
        d.state,d.auto="running",nil
        if H.soon then H.soon() end
    end
end
local function reason()
    local S=H.db.settings
    if S.autoTaxi and yes(UnitOnTaxi,"player") then return "on flight" end
    if S.autoDead and yes(UnitIsDeadOrGhost,"player") then return "dead" end
    if S.autoRest and yes(IsResting) then return "in town" end
end
H.AUTO={["on flight"]="Paused on a flight. Resumes when you land.",dead="Paused while dead. Resumes when you are alive.",
    ["in town"]="Paused in town or an inn. Resumes when you leave.",idle="Paused: idle. Resumes when you fight or loot.",
    reload="Paused after a reload. Resumes when you fight or loot."}
-- Paused until the next fight or loot: idle, or waiting after a reload.
function H.waking()
    local d=H.db
    return d.state=="paused" and (d.auto=="idle" or d.auto=="reload")
end
function H.autoCheck()
    local d=H.db
    if not d or not d.session then return end
    local why=reason()
    -- A manual resume overrides one reason until it clears.
    if H.suppress and H.suppress~=why then H.suppress=nil end
    if why and why==H.suppress then why=nil end
    if d.state=="running" then
        local idle=(d.settings.idleMinutes or 0)*60
        if not why and idle>0 and not yes(UnitAffectingCombat,"player") and d.elapsed-(H.lastActive or 0)>=idle then
            -- Idle time never counts: active time goes back to the last activity.
            d.elapsed=math.max(H.lastActive or 0,d.session.offset or 0)
            why="idle"
        end
        if why then
            d.state,d.auto="paused",why
            H.refresh()
        end
    elseif d.state=="paused" and d.auto and not H.waking() then
        if why then
            if why~=d.auto then d.auto=why H.refresh() end
        else
            d.state,d.auto="running",nil
            H.activity()
            H.refresh()
        end
    end
end

---------------------------------------------------------------- Loot per mob
-- LOOT_READY tells which corpse holds each slot. The chat line that follows stays
-- the source of truth for totals; the snapshot only says whose loot it was.
local pending,expires={items={},coins={}},nil
local opened={}
local MONEY_SLOT=(Enum and Enum.LootSlotType and Enum.LootSlotType.Money) or LOOT_SLOT_MONEY or 2
local function fresh()
    if expires and GetTime()>expires then
        pending,expires={items={},coins={}},nil
    end
end
local function sources(slot)
    local out={}
    if type(GetLootSourceInfo)~="function" then return out end
    local args={GetLootSourceInfo(slot)}
    for i=1,#args,2 do
        local g,q=args[i],args[i+1]
        if readable(g) and type(g)=="string" then
            out[#out+1]={guid=g,id=H.id(g),q=readable(q) and tonumber(q) or 0}
        end
    end
    return out
end
H.sources=sources
local function counts(id) return H.find(id) or H.countable(id) end
local gathered={}
-- Reads the loot window: each slot's item or coins and the corpses or objects it comes from.
-- Gathering (herbs, ore, skinning, fishing) is told apart from mob loot here.
-- What each loot window slot holds, so an item whose chat line the game kept secret can
-- still be counted when its slot is emptied (H.lootSlotCleared, H.lootFallback).
local window,waiting={},{}
local HIDDEN=2
-- Skinning, mining and herb gathering have a cast bar; looting a corpse does not. A corpse
-- opened as such a cast ends is a gather. A cast begun before the mob died (the spell that
-- killed it) is not.
local CAST=2
local casting,castStart,castBegan,castEnd
local died={}
function H.corpseAt(guid)
    if type(guid)~="string" or not readable(guid) or died[guid] then return end
    local now=GetTime()
    for k,t in pairs(died) do if now-t>900 then died[k]=nil end end
    died[guid]=now
end
function H.spellcast(event,unit,cast)
    if unit~="player" or not readable(cast) then return end
    if event=="UNIT_SPELLCAST_START" then casting,castStart=cast,GetTime()
    elseif event=="UNIT_SPELLCAST_SUCCEEDED" and casting and cast==casting then casting,castBegan,castEnd=nil,castStart,GetTime()
    elseif cast==casting then casting=nil end
end
-- When did the cast that may have opened this corpse begin? nil: no such cast.
local function gatherCast(now)
    if casting then return castStart end -- the loot window can open before the cast reports success
    if castEnd and now-castEnd<=CAST then return castBegan end
end
local serial=0
function H.lootReady()
    local d=H.db
    local now=GetTime()
    local slots,byGuid={},{}
    window={}
    for slot=1,(type(GetNumLootItems)=="function" and GetNumLootItems() or 0) do
        local kind=type(GetLootSlotType)=="function" and GetLootSlotType(slot)
        local money=kind==MONEY_SLOT
        local link=not money and type(GetLootSlotLink)=="function" and GetLootSlotLink(slot)
        local key,itemID
        if readable(link) and type(link)=="string" then key,itemID=H.variant(link) end
        if key then
            local n=type(GetLootSlotInfo)=="function" and select(3,GetLootSlotInfo(slot))
            window[slot]={link=link,key=key,n=readable(n) and tonumber(n) or 1}
        end
        local x={money=money,key=key,itemID=itemID,src=sources(slot)}
        slots[#slots+1]=x
        for _,src in ipairs(x.src) do
            local g=byGuid[src.guid] or {classes={}}
            byGuid[src.guid]=g
            if money then g.money=true
            elseif itemID then
                local c=H.gatherClass(itemID)
                if c then g.classes[c]=true else g.other=true end
            end
        end
    end
    local fishing=d.settings.gather and d.settings.gatherFish and yes(IsFishingLoot)
    local began=gatherCast(now)
    -- Fishing loot may name no source: the whole window is one catch.
    if fishing and next(byGuid)==nil and #slots>0 then
        local guid="fishing:"..math.floor(now*10)
        byGuid[guid]={classes={}}
        for _,x in ipairs(slots) do x.src={{guid=guid,q=0}} end
    end
    local nodes,any={},false
    for guid,g in pairs(byGuid) do
        local cast=began~=nil and not (died[guid] and began<died[guid])
        nodes[guid]=H.gatherNode(guid,g,fishing,opened[guid]~=nil,cast)
        if nodes[guid] then any=true end
    end
    -- Chases count every corpse, node and catch you loot, with or without a hunt.
    H.lootAt=now
    for guid in pairs(byGuid) do
        local node=nodes[guid]
        H.chaseTry(guid,not node and H.id(guid) or nil,node and node.key or nil)
        if node then H.noteObject(node.key) end
    end
    if any and d.state=="setup" and H.autoStart then H.autoStart("Gather") end
    local s=d.session
    if not s or not (d.state=="running" or d.state=="complete" or H.waking()) then return end
    H.activity()
    fresh()
    expires=nil
    serial=serial+1
    for k,t in pairs(opened) do if now-t>900 then opened[k]=nil end end
    for k,t in pairs(gathered) do if now-t>900 then gathered[k]=nil end end
    for _,x in ipairs(slots) do
        local key,itemID,money=x.key,x.itemID,x.money
        for _,src in ipairs(x.src) do
            local node=nodes[src.guid]
            if node then
                if not gathered[src.guid] then gathered[src.guid]=now H.gathered(node) end
                if itemID then
                    local list=pending.items[key] or {}
                    pending.items[key]=list
                    list[#list+1]={node=node.key,q=src.q,w=serial}
                end
            elseif src.id and counts(src.id) then
                local k=H.kill(src.id)
                if not opened[src.guid] then opened[src.guid]=now k.looted=k.looted+1 end
                if itemID then
                    local dk=src.guid..":"..itemID
                    if not opened[dk] then opened[dk]=now k.drops[itemID]=(k.drops[itemID] or 0)+1 end
                    local list=pending.items[key] or {}
                    pending.items[key]=list
                    list[#list+1]={id=src.id,q=src.q,w=serial}
                elseif money then
                    pending.coins[#pending.coins+1]={id=src.id,q=src.q}
                end
            end
        end
    end
end
function H.lootClosed() expires=GetTime()+3 H.lootAt=GetTime() end
function H.lootSlotCleared(slot)
    local x=readable(slot) and window[slot]
    if not x then return end
    window[slot]=nil
    x.t=GetTime()
    waiting[#waiting+1]=x
end
-- Once a second: an emptied slot that no readable line confirmed, while a secret loot
-- line came in, is counted from the window.
function H.lootFallback()
    if #waiting==0 then return end
    local d=H.db
    local now=GetTime()
    local keep={}
    for _,x in ipairs(waiting) do
        if now-x.t<1 then keep[#keep+1]=x
        else
            local seen=H.lootSeen(x.key)
            local hidden=H.lootHidden
            if not (seen and seen>=x.t-HIDDEN) and hidden and hidden>=x.t-HIDDEN and not H.busy() then
                H.chaseLoot(x.link,x.n)
                if d.state=="running" or d.state=="complete" then H.pickedUp(x.link,x.n,true) end
            end
        end
    end
    waiting=keep
end
function H.attributeItem(key,n)
    fresh()
    local list=pending.items[key]
    if not list then return end
    while n>0 and #list>0 do
        -- The newest loot window first: an item left on an earlier corpse stays unclaimed.
        local i,newest=1,list[1].w or 0
        for j,y in ipairs(list) do if (y.w or 0)>newest then i,newest=j,y.w end end
        local x=list[i]
        local take=x.q>0 and math.min(n,x.q) or n
        if x.node then
            local node=H.db.session.nodes[x.node]
            if node then node.items[key]=(node.items[key] or 0)+take end
        else
            local k=H.kill(x.id)
            k.items[key]=(k.items[key] or 0)+take
        end
        n,x.q=n-take,x.q-take
        if x.q<=0 then table.remove(list,i) end
    end
    if #list==0 then pending.items[key]=nil end
end
function H.attributeCoins(amount)
    fresh()
    local list=pending.coins
    if #list==0 or amount<=0 then return end
    -- One corpse's coins: match it exactly. Otherwise split by each corpse's share.
    for i,x in ipairs(list) do
        if x.q==amount then
            local k=H.kill(x.id)
            k.coins=k.coins+amount
            table.remove(list,i)
            return
        end
    end
    local total=0
    for _,x in ipairs(list) do total=total+math.max(0,x.q) end
    local left=amount
    for i,x in ipairs(list) do
        local share=i==#list and left or (total>0 and math.floor(amount*math.max(0,x.q)/total) or math.floor(amount/#list))
        local k=H.kill(x.id)
        k.coins=k.coins+share
        left=left-share
    end
    pending.coins={}
end

---------------------------------------------------------------- Kill XP
-- "Brute dies, you gain 240 experience. (+120 exp Rested bonus)": the total
-- includes the rested bonus.
-- Patterns come from the client's own formats, so every language works. Only the start
-- of the line is matched: group and raid bonuses may follow. Positional "%2$d" is accepted.
local function esc(t) return (t:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])","%%%1")) end
local xpLine,xpOrder,restedPart
local function xpPatterns()
    if xpLine then return end
    local f=type(COMBATLOG_XPGAIN_FIRSTPERSON)=="string" and COMBATLOG_XPGAIN_FIRSTPERSON or "%s dies, you gain %d experience."
    local out,pos={"^"},1
    xpOrder={}
    for at,kind,stop in f:gmatch("()%%%d*%$?([sd])()") do
        out[#out+1]=esc(f:sub(pos,at-1))
        out[#out+1]=kind=="s" and "(.-)" or "(%d+)"
        xpOrder[#xpOrder+1]=kind
        pos=stop
        if #xpOrder==2 then break end
    end
    -- A name at the end needs the text after it to stop the match.
    if xpOrder[2]=="s" then out[#out+1]=esc(f:sub(pos):match("^[^%%%(]*") or "") end
    xpLine=table.concat(out)
    -- The rested part: "(+120 exp Rested bonus)", its number from the first placeholder.
    local e=type(COMBATLOG_XPGAIN_EXHAUSTION1)=="string" and COMBATLOG_XPGAIN_EXHAUSTION1 or "%s dies, you gain %d experience. (%s exp %s bonus)"
    for part in e:gmatch("%b()") do
        local before,after=part:match("^(.-)%%%d*%$?s(.-)%%")
        if before then restedPart=esc(before).."%+?(%d+)"..esc(after) break end
    end
end
function H.parseXP(msg)
    if not readable(msg) or type(msg)~="string" then return end
    xpPatterns()
    local a,b=msg:match(xpLine)
    if not a then return end
    local name,amount=a,b
    if xpOrder[1]=="d" then name,amount=b,a end
    if name=="" then return end
    return name,tonumber(amount),restedPart and tonumber(msg:match(restedPart)) or 0
end
local function byName(s,name)
    local best,at
    for id,k in pairs(s.ledger) do
        local t=H.last[id] or 0
        if k.name==name and (not at or t>at) then best,at=k,t end
    end
    if best then return best end
    for id,n in pairs(H.db.names) do
        if n==name and counts(id) then return H.kill(id) end
    end
end
function H.xpMessage(msg)
    local name,amount,rested=H.parseXP(msg)
    if not name then return end
    local d=H.db
    local s=d.session
    if s and (d.state=="running" or (d.state=="complete" and H.finalXP and GetTime()<=H.finalXP)) then
        s.killXP=s.killXP+amount
        s.rested=s.rested+rested
        local k=byName(s,name)
        if k then k.xp,k.rested=k.xp+amount,k.rested+rested end
        H.xpKill(k and k.id,amount,rested)
    end
    return name
end

---------------------------------------------------------------- Item info
-- Prices read 0 until the client has an item's details: refresh when they arrive.
function H.itemInfo()
    H.valueReset()
    if H.farmsReset then H.farmsReset() end
    H.dropRetry()
    H.dirty=H.dirty or GetTime()
end
