local _,H=...
-- Dungeon farming. While a hunt runs, each visit to a copy of a dungeon or raid is a run
-- (session.runs): its time inside, bosses, the group's kills, and your coins, XP and loot.
-- One hunt spans many runs and resets, so the hunt's value per hour includes the walk
-- out and the reset. Saved hunts add their runs to HuntMasterShared.dungeons by name.
local OUT_LIMIT=1800 -- out this long: the next entry is a new run
local GAP_CAP=600 -- time between runs counted per run, at most
local PRIOR_RUNS=3 -- the database's weight in runs, fading over the first 10 of yours
local RUN_TIME=1800 -- assumed seconds per run, resets included, before you have one
local HOURLY=300 -- shorter hunts cannot become a dungeon's preset
local EMPTY={}
local function readable(v) return v~=nil and (not issecretvalue or not issecretvalue(v)) end

---------------------------------------------------------------- Where the player is
-- {name, kind = "party" | "raid", map, difficulty, uiMap} inside a dungeon or raid, else nil.
-- Battlegrounds and arenas are not runs.
function H.instance()
    if type(GetInstanceInfo)~="function" then return end
    local name,kind,difficulty,_,_,_,_,map=GetInstanceInfo()
    if not readable(name) or not readable(kind) or type(name)~="string" or name=="" then return end
    if kind~="party" and kind~="raid" then return end
    local ui=C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not readable(ui) or type(ui)~="number" then ui=nil end
    return {name=name,kind=kind,map=readable(map) and map or nil,difficulty=readable(difficulty) and difficulty or nil,uiMap=ui}
end

---------------------------------------------------------------- Runs
local function session()
    local d=H.db
    local s=d.session
    if not s or not (d.state=="running" or d.state=="paused" or d.state=="complete") then return end
    s.runs=s.runs or {}
    return s
end
-- The run you are in: the last one, while you have not left it.
function H.currentRun(s)
    s=s or (H.db and H.db.session)
    local runs=s and s.runs
    local last=runs and runs[#runs]
    if last and not last.out then return last end
end
-- Active seconds inside a run so far.
function H.runTime(run)
    local t=run.active or 0
    if not run.out and run.enter then t=t+math.max(0,H.db.elapsed-run.enter) end
    return t
end
local function close(run)
    if run.out then return end
    run.active=H.runTime(run)
    run.enter=nil
    run.out=H.now()
end
local function open(s,here,copy)
    local run={name=here.name,kind=here.kind,map=here.map,uiMap=here.uiMap,start=H.now(),enter=H.db.elapsed,active=0,
        bosses={},kills=0,hidden=0,coins=0,xp=0,loot={},copy=copy}
    table.insert(s.runs,run)
    H.dirty=H.dirty or GetTime()
    return run
end
-- Called on loading screens, zone changes and every second: opens, reopens or closes runs.
function H.runCheck()
    local s=session()
    if not s then return end
    local run=H.currentRun(s)
    local here=H.db.settings.runs and H.instance() or nil
    if not here then
        if run then close(run) H.dirty=H.dirty or GetTime() end
        return
    end
    if run then
        if run.name==here.name then
            run.uiMap=run.uiMap or here.uiMap
            return
        end
        close(run)
    end
    -- Back after a corpse run or a repair: the same run, unless it was reset or long ago.
    local last=s.runs[#s.runs]
    if last and last.name==here.name and not last.reset and last.out and H.now()-last.out<=OUT_LIMIT then
        last.out,last.enter=nil,H.db.elapsed
        H.dirty=H.dirty or GetTime()
        return
    end
    open(s,here)
end
-- A fresh copy of the instance shows in its creatures' GUIDs (the 5th field): a new run.
function H.runCopy(guid)
    if not readable(guid) or type(guid)~="string" then return end
    local copy=guid:match("^Creature%-%d+%-%d+%-%d+%-(%d+)%-") or guid:match("^Vehicle%-%d+%-%d+%-%d+%-(%d+)%-")
    local s=copy and session()
    local run=s and H.currentRun(s)
    if not run then return end
    if not run.copy then run.copy=copy return end
    if run.copy==copy then return end
    close(run)
    open(s,{name=run.name,kind=run.kind,map=run.map,uiMap=run.uiMap},copy)
end
-- "Stratholme has been reset.": the next entry is a new run.
local RESET
function H.runSystem(text)
    if not readable(text) or type(text)~="string" then return end
    RESET=RESET or H.pattern(INSTANCE_RESET_SUCCESS or "%s has been reset.")
    local name=RESET and text:match(RESET)
    local s=name and H.db.session
    if not s or not s.runs then return end
    for i=#s.runs,1,-1 do
        local run=s.runs[i]
        if run.name==name and run.out then run.reset=true break end
    end
end
-- Boss kills: ENCOUNTER_END with success 1. Not added to the kill ledger, which counts the
-- boss itself when its GUID can be read.
function H.encounterEnd(id,name,_,_,success)
    if not readable(id) or not readable(success) or not (success==1 or success==true) then return end
    local run=H.currentRun(session())
    if not run then return end
    for _,b in ipairs(run.bosses) do if b.id==id then return end end
    run.bosses[#run.bosses+1]={id=id,name=readable(name) and type(name)=="string" and name or "Boss",at=math.floor(H.runTime(run))}
    H.dirty=H.dirty or GetTime()
end
-- Every kill by your group inside counts for the run, also when the game hides who died.
function H.runKill(guid)
    local s=session()
    if readable(guid) then H.runCopy(guid) end
    local run=H.currentRun(s)
    if not run then return end
    run.kills=run.kills+1
    if not readable(guid) then
        run.hidden=run.hidden+1
        s.hidden=(s.hidden or 0)+1
    end
end
-- Coins, XP and loot gained inside: kind "coins" (n), "xp" (n) or "loot" (n, item).
function H.runGain(kind,n,item)
    local run=H.currentRun(session())
    if not run or not n or n<=0 then return end
    if kind=="coins" then run.coins=run.coins+n
    elseif kind=="xp" then run.xp=run.xp+n
    elseif kind=="loot" and item then
        local x=run.loot[item.key]
        if not x then
            x={key=item.key,id=item.id,suffix=item.suffix,link=item.link,n=0}
            run.loot[item.key]=x
        end
        x.n=x.n+n
    end
end
-- Closes the open run before a hunt is saved.
function H.closeRun(s)
    local run=H.currentRun(s)
    if run then close(run) end
end

---------------------------------------------------------------- Numbers
-- A run's loot at today's prices, cached per run like a hunt's value.
local function worth(t)
    t.coins,t.loot=t.coins or 0,t.loot or {}
    return H.value(t)
end
function H.runValue(run) return worth(run).total end
-- value, active seconds, value per active hour inside.
function H.runStats(run)
    local v,t=H.runValue(run),H.runTime(run)
    return v,t,t>=60 and v*3600/t or nil
end
-- A hunt's runs: n, value, inside (seconds), perRun, between (seconds outside per run),
-- seconds (the hunt's active time), perHour (the hunt's value per hour), main (dungeon name).
function H.runsSummary(s)
    local runs=s and s.runs
    if not runs or #runs==0 then return end
    local out={n=#runs,value=0,inside=0,bosses=0,kills=0,hidden=0}
    local count={}
    for _,run in ipairs(runs) do
        out.value=out.value+H.runValue(run)
        out.inside=out.inside+H.runTime(run)
        out.bosses=out.bosses+#run.bosses
        out.kills=out.kills+run.kills
        out.hidden=out.hidden+run.hidden
        count[run.name]=(count[run.name] or 0)+1
        if not out.main or count[run.name]>count[out.main] then out.main=run.name end
    end
    local live=s==H.db.session
    out.seconds=(live and H.db.elapsed or s.seconds or 0)-(s.offset or 0)
    out.perRun=out.value/out.n
    out.between=math.max(0,out.seconds-out.inside)/out.n
    local total=live and (H.shownValue and H.shownValue(s,H.value(s)) or H.value(s).total) or (type(s.value)=="table" and s.value.total or 0)
    if out.seconds>=60 then out.perHour=total*3600/out.seconds end
    out.single=count[out.main]==out.n
    return out
end
-- The dungeon most of a hunt's runs were in, and how many runs there were.
function H.runsMain(s)
    local runs=s and s.runs
    if type(runs)~="table" or #runs==0 then return end
    local count,main={},nil
    for _,run in ipairs(runs) do
        count[run.name]=(count[run.name] or 0)+1
        if not main or count[run.name]>count[main] then main=run.name end
    end
    return main,#runs
end
-- "Stratholme ×3" for a hunt with runs.
function H.runsLabel(s)
    local main,n=H.runsMain(s)
    return main and (main.." ×"..n)
end

---------------------------------------------------------------- Account-wide dungeons
-- Adds a saved hunt's runs to HuntMasterShared.dungeons (called from H.absorb). A run's
-- time runs from its start to the next run's start, with at most GAP_CAP between runs,
-- so value and runs per hour include resets.
-- sign -1 takes a deleted hunt out again.
function H.absorbRuns(r,sign)
    local Sh=H.shared
    sign=sign or 1
    if sign<0 then return H.dropRuns(r) end
    local runs=type(r)=="table" and r.runs
    if not Sh or type(runs)~="table" or #runs==0 then return end
    Sh.dungeons=Sh.dungeons or {}
    local count,main={},nil
    for i,run in ipairs(runs) do
        local e=Sh.dungeons[run.name]
        if not e then
            e={name=run.name,kind=run.kind,runs=0,seconds=0,value=0,xp=0,kills=0,bosses=0,drops={}}
            Sh.dungeons[run.name]=e
        end
        local active=run.active or 0
        local nextRun=runs[i+1]
        local gap=nextRun and math.max(0,(nextRun.start or 0)-(run.start or 0)-active) or 0
        local value=worth(run).total
        run.worth=value -- what is counted here, to take the same out again
        e.runs=e.runs+1
        e.seconds=e.seconds+active+math.min(gap,GAP_CAP)
        e.value=e.value+value
        e.xp=e.xp+(run.xp or 0)
        e.kills=e.kills+(run.kills or 0)
        e.bosses=e.bosses+#(run.bosses or EMPTY)
        e.uiMap=e.uiMap or run.uiMap
        e.kind=e.kind or run.kind
        e.last=math.max(e.last or 0,run.start or 0)
        if not e.best or value>e.best.value then e.best={value=value,seconds=active} end
        for _,item in pairs(run.loot or EMPTY) do
            if item.id then e.drops[item.id]=(e.drops[item.id] or 0)+item.n end
        end
        count[run.name]=(count[run.name] or 0)+1
        if not main or count[run.name]>count[main] then main=run.name end
    end
    -- The hunt with the best value per hour in its main dungeon is that dungeon's preset.
    local e=Sh.dungeons[main]
    local secs=r.seconds or 0
    local value=type(r.value)=="table" and r.value.total or 0
    if e and secs>=HOURLY and type(r.config)=="table" then
        local rate=value*3600/secs
        if not e.rate or rate>e.rate then
            e.rate,e.config,e.char=rate,H.copy(r.config),H.me and H.me() or nil
        end
    end
end
function H.dropRuns(r)
    local Sh=H.shared
    local runs=type(r)=="table" and r.runs
    if not Sh or type(runs)~="table" then return end
    local touched={}
    for i,run in ipairs(runs) do
        local e=Sh.dungeons and Sh.dungeons[run.name]
        if e then
            local active=run.active or 0
            local nextRun=runs[i+1]
            local gap=nextRun and math.max(0,(nextRun.start or 0)-(run.start or 0)-active) or 0
            local value=run.worth or worth(run).total
            for f,v in pairs({runs=1,seconds=active+math.min(gap,GAP_CAP),value=value,xp=run.xp or 0,kills=run.kills or 0,bosses=#(run.bosses or EMPTY)}) do
                e[f]=math.max(0,(e[f] or 0)-v)
            end
            for _,item in pairs(run.loot or EMPTY) do
                local left=item.id and (e.drops[item.id] or 0)-item.n
                if left then e.drops[item.id]=left>0 and left or nil end
            end
            touched[run.name]=e
            if e.best and math.abs(e.best.value-value)<1 then e.best=nil end
        end
    end
    local secs=r.seconds or 0
    local rate=type(r.value)=="table" and secs>0 and (r.value.total or 0)*3600/secs
    for name,e in pairs(touched) do
        if e.runs<=0 then Sh.dungeons[name]=nil
        else
            -- Its best run and preset may have been this hunt's: pick again from your history.
            local again=e.rate and rate and math.abs(e.rate-rate)<1
            if again then e.rate,e.config,e.char=nil,nil,nil end
            local lost=e.best==nil
            for _,h in ipairs(H.db.history) do
                for _,run in ipairs(h.runs or EMPTY) do
                    local v=lost and run.name==name and (run.worth or worth(run).total)
                    if v and (not e.best or v>e.best.value) then e.best={value=v,seconds=run.active or 0} end
                end
                local s=h.seconds or 0
                local v=type(h.value)=="table" and h.value.total or 0
                if again and s>=HOURLY and type(h.config)=="table" and H.runsMain(h)==name and (not e.rate or v*3600/s>e.rate) then
                    e.rate,e.config,e.char=v*3600/s,H.copy(h.config),H.me and H.me() or nil
                end
            end
        end
    end
end
-- value/h, XP/h, kills/h and value per run of a dungeon, resets included.
function H.dungeonRates(e)
    local h=(e.seconds or 0)/3600
    local value=e.value
    -- Self-Found: the drops again at vendor prices (coins are not kept apart).
    if H.selfFound() then
        value=0
        for iid,n in pairs(e.drops or EMPTY) do value=value+n*(H.itemWorth(iid) or 0) end
    end
    local perRun=e.runs>0 and value/e.runs or 0
    if h<=0 then return 0,0,0,perRun end
    return value/h,e.xp/h,e.kills/h,perRun
end
-- Your dungeons, best value per hour first.
function H.dungeons()
    local out={}
    for _,e in pairs(H.shared and H.shared.dungeons or EMPTY) do out[#out+1]=e end
    table.sort(out,function(a,b)
        local x,y=H.dungeonRates(a),H.dungeonRates(b)
        if x~=y then return x>y end
        return a.name<b.name
    end)
    return out
end
-- Seconds per run with resets: your dungeon's average, this hunt's, or RUN_TIME (assumed).
function H.runLength(name)
    local e=H.shared and H.shared.dungeons and H.shared.dungeons[name]
    if e and e.runs>0 and e.seconds>0 then return e.seconds/e.runs,false end
    local live=H.liveSession()
    local sum=live and H.runsSummary(live)
    if sum and sum.main==name and sum.inside>=60 then return (sum.inside+sum.between*sum.n)/sum.n,false end
    return RUN_TIME,true
end

---------------------------------------------------------------- Drops per run
-- The database's guess: for each mob that drops the item, its chance times how many of it
-- spawn on that dungeon's maps.
local function dbPerRun(name,iid)
    local sum,any=0,false
    for _,x in ipairs(H.dbDrops(iid)) do
        local m=H.dbMob(x.id)
        if m and not m.friendly then
            local n=0
            for map,points in pairs(m.spawns) do
                if H.isDungeonMap(map) and H.mapName(map)==name then n=n+#points/2 end
            end
            if n>0 then sum,any=sum+x.chance*n,true end
        end
    end
    return any and sum or nil
end
H.dbPerRun=dbPerRun
-- Expected drops of an item per run of a dungeon, your runs (n) and the database prior.
function H.runDrops(name,iid)
    if not name or not iid then return end
    local own,runs=0,0
    local e=H.shared and H.shared.dungeons and H.shared.dungeons[name]
    if e then own,runs=e.drops[iid] or 0,e.runs end
    local live=H.liveSession()
    for _,run in ipairs(live and live.runs or EMPTY) do
        if run.name==name then
            runs=runs+1
            for _,item in pairs(run.loot) do if item.id==iid then own=own+item.n end end
        end
    end
    local prior=dbPerRun(name,iid)
    local b=prior and PRIOR_RUNS*math.max(0,1-runs/10) or 0
    if runs+b<=0 then return end
    return (own+(prior or 0)*b)/(runs+b),runs,prior
end
-- 0.3 per run reads better as "1 per 3.3 runs".
function H.perRunText(per)
    if not per or per<=0 then return "none" end
    if per>=1 then return (("%.1f per run"):format(per):gsub("%.0 "," ")) end
    return (("1 per %.1f runs"):format(1/per):gsub("%.0 "," "))
end

---------------------------------------------------------------- Tracker line
function H.runShown(s)
    local S=H.db.settings
    if not S.runs or S.runLine=="Off" then return false end
    return H.currentRun(s)~=nil
end
-- "Run 3 • 2 bosses", the run's time, and the hover.
function H.runText()
    local s=H.db.session
    local run=H.currentRun(s)
    if not run then return "","" end
    local n=#run.bosses
    return ("Run %d  •  %d boss%s"):format(#s.runs,n,n==1 and "" or "es"),H.clock(H.runTime(run))
end
function H.runTip(tip)
    local s=H.db.session
    local run=H.currentRun(s)
    if not run then return end
    local function line(label,value) tip:AddDoubleLine(label,value,.8,.8,.8,1,1,1) end
    tip:SetText(run.name..("  •  run %d"):format(#s.runs),1,1,1)
    local v,t,perHour=H.runStats(run)
    line("Time inside",H.clock(t))
    line("Value",H.short(v)..(perHour and ("  ("..H.short(perHour).."/h inside)") or ""))
    line("Kills",H.group(run.kills)..(run.hidden>0 and ("  ("..H.group(run.hidden).." the game hid)") or ""))
    for _,b in ipairs(run.bosses) do line(b.name,H.clock(b.at)) end
    local sum=H.runsSummary(s)
    if sum and sum.n>1 then
        tip:AddLine(" ")
        line("Runs this hunt",H.group(sum.n))
        line("Per run",H.short(sum.perRun))
        line("Between runs",H.clock(sum.between))
        if sum.perHour then line("This hunt per hour",H.short(sum.perHour).."  (resets included)") end
    end
    tip:AddLine("Kills count everyone in your group. Loot and coins are yours.",.56,.6,.66,true)
end
