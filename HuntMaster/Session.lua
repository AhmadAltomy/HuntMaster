local _,H=...
function H.copy(t)
    if type(t)~="table" then return t end
    local out={}
    for k,v in pairs(t) do out[k]=H.copy(v) end
    return out
end
function H.now() return GetServerTime and GetServerTime() or GetTime() end
function H.newSession()
    local d=H.db
    d.serial=d.serial+1
    local zone=GetRealZoneText and GetRealZoneText()
    if zone=="" or (issecretvalue and issecretvalue(zone)) then zone=nil end
    d.session={id=d.serial,loot={},xp=0,coins=0,start=H.now(),offset=0,zone=zone,
        ledger={},killXP=0,rested=0,skip={},nodes={},spent={},quest=0,cells={},runs={},hidden=0,rep={},timeline={},minutes={}}
    if H.resetRates then H.resetRates() end
    d.deadline=d.minutes>0 and d.minutes*60 or nil
    H.finalXP=nil
    if H.xpBegin then H.xpBegin(d.session) end
    for _,g in ipairs(d.items) do g.n=0 end
end
function H.migrate(d)
    for _,k in ipairs({"items","history","presets","records","quotes"}) do d[k]=d[k] or {} end
    d.serial=d.serial or 0
    d.rule=d.rule or "All"
    d.minutes=d.minutes or 0
    -- 2.2.0: display options moved into one settings table.
    d.settings=d.settings or {}
    local S=d.settings
    if d.noGold~=nil then S.showGold=not d.noGold d.noGold=nil end
    if d.mute~=nil then S.sound=not d.mute d.mute=nil end
    if d.lock~=nil then S.lock=d.lock d.lock=nil end
    if d.scale~=nil then S.scale=d.scale d.scale=nil end
    for k,v in pairs(H.DEFAULTS) do if S[k]==nil then S[k]=v end end
    d.layout=d.layout or {}
    -- 3.0.0: Free mode replaces Unlimited; kill ledger, names and ignore lists.
    if d.mode=="Unlimited" then d.mode="Free" end
    if d.stash and d.stash.mode=="Unlimited" then d.stash.mode="Free" end
    for _,p in pairs(d.presets) do if p.mode=="Unlimited" then p.mode="Free" end end
    for _,k in ipairs({"names","critters","ignore","mobdb"}) do d[k]=d[k] or {} end
    if d.state~="setup" and not d.session then
        H.newSession()
        d.session.partial=true
        d.session.offset=d.elapsed
    end
    local s=d.session
    if s and not s.ledger then
        s.ledger,s.killXP,s.rested,s.skip={},0,0,{}
        for _,m in ipairs(d.mobs) do
            if m.n>0 then s.ledger[m.id]={id=m.id,name=m.name,n=m.n,xp=0,rested=0,looted=0,coins=0,items={},drops={}} end
        end
    end
    if s and not s.nodes then s.nodes={} end
    -- 3.4.0: spending, quest gold and the value goal. Older hunts read these as 0.
    if s and not s.spent then s.spent,s.quest={},s.quest or 0 end
    d.valueGoal=d.valueGoal or 0
    -- 4.0.0: where the kills happen, for spots. Hunts saved before have no spot.
    if s and not s.cells then s.cells={} end
    -- 4.1.0: dungeon runs inside a hunt, and kills the game hid.
    if s and not s.runs then s.runs,s.hidden={},s.hidden or 0 end
    -- 4.2.0: the savings goal (d.savings) starts unset; chases live in HuntMasterShared.
    -- 4.3.0: reputation and the 5-minute timeline. Corpses that only dropped trade goods
    -- were counted as gathered nodes: one never looted first goes back to its mob.
    if s and not s.rep then s.rep,s.timeline={},s.timeline or {} end
    if (d.version or 0)<10 then
        local moves={}
        if s then H.repairNodes(s) end
        for _,r in ipairs(d.history) do H.repairNodes(r,moves) end
        if #moves>0 then H.repairs=moves end
    end
    -- 5.0.0: the pace of each mob, and what the Coach was last asked.
    if not d.pace then H.seedPace(d) end
    d.coach=d.coach or {minutes=60,want="Gold"}
    d.settings.alertSpot=nil
    -- 5.1.0: session.trial (a spot trial) starts unset.
    -- 5.2.0: so does session.loop (a farm loop); a hunt's positions also count visits.
    -- 5.4.0: the level goal, the log of levels and XP per kill by level. A running hunt from
    -- before counts for its level from now on.
    d.xpGoal=d.xpGoal or {kind="Level",n=0}
    d.levels,d.mobXP=d.levels or {},d.mobXP or {}
    if s and (d.version or 0)<14 and not s.lvBase then s.lvBase={e=d.elapsed or 0,k=H.allKills(s),x=s.xp or 0} end
    d.version=14
end
-- A corpse node "m<id>" whose corpses were never looted first (looted + nodes <= kills)
-- and that is no plain skinning: ore or herbs from a corpse, or items the mob also drops
-- as loot (a rock elemental's stone). An empty corpse skinned for leather stays a node.
-- Its items go back to the mob; moves lists what changed for the account-wide data
-- (H.repairShared).
local function mobLoot(x,k)
    if x.kind~="skin" then return true end
    for ik in pairs(x.items or {}) do if k.items and k.items[ik] then return true end end
end
function H.repairNodes(r,moves)
    for key,x in pairs(type(r.nodes)=="table" and r.nodes or {}) do
        local id=type(key)=="string" and key:match("^m(%d+)$")
        local k=id and type(r.ledger)=="table" and r.ledger[id]
        local n=x.n or 0
        if k and n>0 and (k.looted or 0)+n<=(k.n or 0) and mobLoot(x,k) then
            k.looted=(k.looted or 0)+n
            k.items,k.drops=k.items or {},k.drops or {}
            local items={}
            for ik,q in pairs(x.items or {}) do
                k.items[ik]=(k.items[ik] or 0)+q
                local iid=tonumber(tostring(ik):match("^(%d+)"))
                if iid then
                    k.drops[iid]=(k.drops[iid] or 0)+math.min(q,n)
                    items[iid]=(items[iid] or 0)+q
                end
            end
            r.nodes[key]=nil
            if moves then moves[#moves+1]={id=id,key=key,n=n,items=items} end
        end
    end
end
-- Active seconds of a hunt: the running one, or a saved one.
function H.activeSecs(s)
    local d=H.db
    s=s or d.session
    if not s then return 0 end
    if s==d.session and d.state~="setup" then return math.max(0,d.elapsed-(s.offset or 0)) end
    return math.max(0,(s.seconds or 0)-(s.offset or 0))
end
-- Redraw on the next frame: many kills, coins and items in one frame draw once.
function H.soon() H.pending=true end
function H.flush()
    if H.pending then H.pending=nil H.refresh() end
end
H.DEFAULTS={opacity=94,scale=100,density="Comfortable",showRate=true,showXP=true,showGold=true,
    showItems=true,flash=true,announce=true,sound=true,lock=false,minimap=true,
    topMobs=3,topLoot=3,valuation="Best",autoRest=true,autoTaxi=true,autoDead=false,idleMinutes=5,
    ignoreCritters=true,
    -- 3.1.0
    itemEta=true,mobTips="Compact",tipsHunting=false,tipDrops=3,quoteDays=7,
    priceScans=true,priceNaowh=true,priceAuctionator=true,historySize=200,
    -- 3.2.0
    alertBags=true,bagWarn=5,alertDurability=true,durWarn=30,alertStyle="Sound",alertsHunting=true,supplyMarker=true,
    autoStart="Off",autoStartAs="Free",autoDungeons=false,autoFinish=0,
    -- 3.3.0
    gather=true,gatherLine="Auto",gatherSkin=true,gatherFish=true,nodeTips=true,
    -- 3.4.0
    trackSpending=true,netValue=false,questGold=true,alertDrop=true,dropWarn=10,lootJunk=false,
    -- 4.0.0
    useDatabase=true,tipDatabase=true,mapSpots=true,mapTargets=true,mapPreview=true,
    -- 4.1.0
    runs=true,runLine="Auto",
    -- 4.2.0
    chase=true,chaseLine="Auto",chaseTips=true,alertChase=true,alertSavings=true,
    -- 4.3.0
    autoResume=true,skipShort=true,
    -- 5.0.0
    coachLine=true,moveLine="Auto",alertMove=true,deaths=true,
    -- 5.1.0
    recap=true,alertTrial=true,
    -- 5.2.0
    loopMap=true,loopMini=true,loopTune=true,
    -- 5.3.0
    chart=false,chartMeasure="Value",chartRange=30,
    -- 5.4.0
    xpPercent=true,xpBar=true,alertLevel=true}
local keys={"mobs","items","mode","goal","rule","minutes","valueGoal","xpGoal"}
function H.config()
    local out={}
    for _,k in ipairs(keys) do out[k]=H.copy(H.db[k]) end
    for _,list in ipairs({out.items,out.mobs}) do
        for _,g in ipairs(list) do g.n=0 end
    end
    return out
end
function H.loadPreset(t)
    if H.db.state~="setup" then return end
    for _,k in ipairs(keys) do H.db[k]=H.copy(t[k]) end
    H.db.valueGoal=H.db.valueGoal or 0
    H.db.xpGoal=H.db.xpGoal or {kind="Level",n=0}
end
function H.validate()
    local d=H.db
    local kills=#d.mobs>0 and d.mode~="Free"
    if d.rule=="Kills" and not kills then return "Set a fixed kill goal." end
    local value=(d.valueGoal or 0)>0 or d.xpGoal.n>0
    if d.rule=="Loot" and #d.items==0 and not value then return "Add an item goal." end
    if d.rule=="Time" and d.minutes==0 then return "Enter a time limit in minutes." end
    if #d.mobs+#d.items==0 and d.minutes==0 and d.mode~="Free" and not value then return "Add a target, item or timer, or choose Free." end
    for _,g in ipairs(d.items) do if g.goal<1 then return "Enter positive item goals." end end
    return H.xpGoalError()
end
function H.bags()
    for _,g in ipairs(H.db.items) do
        if g.bags and type(g.id)=="number" then
            local old=g.n
            g.n=C_Item.GetItemCount(g.id,false,false,false)
            if H.bumped and H.db.state~="setup" then H.bumped(g,old) end
        end
    end
end
-- A kill that lands within GRACE seconds of the timer still counts, and a goal
-- it completes outranks the timeout.
local GRACE=2
function H.tracking()
    local d=H.db
    return d.state=="running" or (d.state=="timeout" and H.timedOut~=nil and GetTime()-H.timedOut<=GRACE)
end
function H.remaining()
    local d,left=H.db,0
    if d.mode~="Free" and #d.mobs>0 then
        if d.mode=="Combined" then
            if H.stats().total<d.goal then left=left+1 end
        else for _,m in ipairs(d.mobs) do if m.n<m.goal then left=left+1 end end end
    end
    for _,g in ipairs(d.items) do if g.n<g.goal then left=left+1 end end
    for _,t in ipairs(H.extraGoals()) do if t.n<t.goal then left=left+1 end end
    return left
end
function H.evaluate(correction)
    local d=H.db
    if d.continued or d.state=="setup" then return end
    local goals,hits=0,0
    local function check(n,target)
        goals=goals+1
        if n>=target then hits=hits+1 end
    end
    if d.rule~="Loot" and d.mode~="Free" and #d.mobs>0 then
        if d.mode=="Combined" then check(H.stats().total,d.goal)
        else for _,m in ipairs(d.mobs) do check(m.n,m.goal) end end
    end
    if d.rule~="Kills" then
        for _,g in ipairs(d.items) do check(g.n,g.goal) end
        for _,t in ipairs(H.extraGoals()) do check(t.n,t.goal) end
    end
    local met=goals>0 and d.rule~="Time" and (hits==goals or (d.rule=="Any" and hits>0))
    local timeUp=d.deadline and d.elapsed>=d.deadline
    if met or (timeUp and d.rule=="Time") then
        if d.state~="complete" then H.finalXP=GetTime()+GRACE end
        d.state,d.hidden="complete",nil
    elseif timeUp then
        if d.state~="timeout" then H.timedOut=GetTime() end
        d.state,d.hidden="timeout",nil
    elseif correction and d.state=="complete" then d.state="paused"
    end
end
function H.advance(dt)
    local d=H.db
    d.elapsed=d.elapsed+dt
    if d.deadline and d.elapsed>=d.deadline then
        d.elapsed=d.deadline
        H.evaluate()
        H.refresh()
    end
end
local HOURLY=300 -- shorter hunts cannot set per-hour records
local SHORT=120
local function empty(s,d)
    local none=next(s.loot)==nil and s.coins==0 and H.stats().total==0 and H.allKills(s)==0
    -- A hunt under two minutes with no kills, loot or coins is not worth keeping either.
    return none and (s.xp==0 or (d.settings.skipShort and H.activeSecs(s)<SHORT))
end
function H.archive(skipEmpty)
    local d=H.db
    local s=d.session
    if not s or d.saved==s.id then return end
    if skipEmpty and empty(s,d) then return end
    if H.closeRun then H.closeRun(s) end
    if H.loopArchive then H.loopArchive(s) end
    local r=H.copy(s)
    local left=d.continued and 0 or H.remaining()
    r.finish,r.seconds,r.kills=H.now(),d.elapsed,H.stats().total
    r.outcome=s.died and "Died" or d.state=="complete" and "Complete" or d.state=="timeout" and "Incomplete" or "Stopped"
    r.left=left
    r.rule,r.continued=d.rule,d.continued
    r.mobs,r.items,r.config=H.copy(d.mobs),H.copy(d.items),H.config()
    r.mode=H.mode()
    r.allKills=H.allKills(s)
    r.skip,r.lastKill,r.minutes=nil,nil,nil
    H.xpArchive(s,r)
    -- Only the hunt's spot is kept, not every position.
    r.spot=H.spotOf and H.spotOf(s) or nil
    r.cells=nil
    -- An unfinished trial is no result.
    if r.trial and not r.trial.verdict then r.trial=nil end
    -- A quick Free hunt: Hunt again starts another one and leaves the New Hunt setup alone.
    r.quick=d.stash~=nil or nil
    r.value=H.value(r,true)
    table.insert(d.history,1,r)
    while #d.history>(d.settings.historySize or 200) do table.remove(d.history) end
    d.saved=s.id
    H.rank(r)
    H.absorbPace(r,H.level())
    if H.absorb then H.absorb(r) H.dropReset() end
    if H.farmsReset then H.farmsReset() end
end
-- Records come only from the value at finish. Partial (migrated) hunts never count.
function H.rank(r)
    local d=H.db
    if r.partial then return end
    local function best(k,v)
        if v>0 and (not d.records[k] or d.records[k].value<v) then
            d.records[k]={value=v,id=r.id}
        end
    end
    best("Estimated value",r.value.total)
    best("Kills",r.allKills or r.kills)
    best("Active seconds",r.seconds)
    for _,q in pairs(r.value.lines) do best("Best drop",q.net or q.price) end
    if r.seconds>=HOURLY then
        local factor=3600/r.seconds
        best("Value/hour",r.value.total*factor)
        best("XP/hour",r.xp*factor)
        best("Kills/hour",(r.allKills or r.kills)*factor)
    end
end
-- Deleting a saved hunt takes it out of the account data too (mobs, nodes, spots, dungeons)
-- and rebuilds records from what is left. The learned pace is an average and stays.
function H.forget(r)
    local d=H.db
    for i,x in ipairs(d.history) do
        if x==r then
            table.remove(d.history,i)
            if H.counted(r) then
                H.absorb(r,-1)
                H.dropReset()
                H.farmsReset()
                H.mapRefresh()
            end
            break
        end
    end
    d.records={}
    for i=#d.history,1,-1 do H.rank(d.history[i]) end
end
function H.hunt(id)
    for _,r in ipairs(H.db.history) do if r.id==id then return r end end
end
