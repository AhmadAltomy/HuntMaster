local _,H=...
-- Drop-rate ETA: kills and time left for each item goal. Rates are per looted corpse:
-- this hunt counts in full, saved hunts act as a prior worth up to PRIOR corpses, so a
-- few lucky drops early on do not swing the estimate.
-- LibForeverData's chance, when installed, is a weaker third layer worth up to DB_WEIGHT
-- corpses that fades out as your own corpses reach PRIOR: it gives an estimate from the
-- first kill, and your own data takes over.
local PRIOR=30
local DB_WEIGHT=10
local DB_LISTED=8 -- database-only mobs listed per item
local REFRESH=1

local function blend(hunt,corpses,priorQty,priorCorpses,dbChance)
    local w=math.min(PRIOR,priorCorpses)
    local b=dbChance and DB_WEIGHT*math.max(0,1-(corpses+w)/PRIOR) or 0
    if corpses+w+b<=0 then return end
    return (hunt+(priorCorpses>0 and priorQty/priorCorpses or 0)*w+(dbChance or 0)*b)/(corpses+w+b)
end
local function huntQty(k,iid)
    local n=0
    for key,q in pairs(k.items or {}) do if H.itemOf(key)==iid then n=n+q end end
    return n
end

-- info: left, perKill, perHour, killsLeft, eta, found (drops seen), confidence,
-- sources (best first), best, killing (a source is being killed this hunt), other.
local cache=setmetatable({},{__mode="k"})
local function confidence(info) return info.found<3 and "rough" or info.found<=10 and "fair" or "good" end
-- Any herb, ore or leather, or a number of nodes: counted by time this hunt.
local function typed(g,s,secs)
    local info={sources={},nodes={},found=g.n or 0,corpses=0,other=0,typed=true,left=math.max(0,(g.goal or 0)-(g.n or 0))}
    if s and secs>=60 and (g.n or 0)>0 then info.perHour=g.n*3600/secs end
    if info.left>0 then
        if info.perHour then info.eta=info.left*3600/info.perHour end
    elseif s then info.eta=0 end
    info.confidence=confidence(info)
    return info
end
local function compute(g)
    local d=H.db
    local s=H.liveSession()
    local secs=s and H.activeSecs(s) or 0
    if H.isTypeGoal(g) then return typed(g,s,secs) end
    local shared=H.shared and H.shared.mobs or {}
    local iid=g.id
    local mobs,db={},{}
    for id in pairs(H.dropIndex()[iid] or {}) do mobs[id]=true end
    if s then for id in pairs(s.ledger) do mobs[id]=true end end
    -- Database mobs: all of them for the Planner, else the likeliest few plus any you know.
    local listed=0
    for _,x in ipairs(H.dbDrops(iid)) do
        db[x.id]=x.chance
        if (g.all or listed<DB_LISTED) and H.dbFarmable(x.id) then
            mobs[x.id]=true
            listed=listed+1
        end
    end
    local info={sources={},nodes={},found=0,corpses=0,other=0,left=math.max(0,(g.goal or 0)-(g.n or 0))}
    local itemsFromKills,kills,attributed=0,0,0
    for id in pairs(mobs) do
        local k=s and s.ledger[id]
        local m=shared[id]
        local x=m and m.items[iid]
        local hq,hc,hd=0,0,0
        if k then hq,hc,hd=huntQty(k,iid),k.looted or 0,(k.drops or {})[iid] or 0 end
        attributed=attributed+hq
        local pq,pd,pc=x and x.q or 0,x and x.d or 0,m and m.looted or 0
        local dc=db[id]
        local per=blend(hq,hc,pq,pc,dc)
        if per and k and (k.n or 0)>0 then
            itemsFromKills=itemsFromKills+per*k.n
            kills=kills+k.n
        end
        if per and per>0 then
            local own=hc+pc
            local name=(k and k.name and not k.name:find("^NPC #") and k.name) or (m and m.name) or H.dbName(id) or H.nameOf(id)
            info.sources[#info.sources+1]={id=id,name=name,per=per,chance=blend(hd,hc,pd,pc,dc) or 0,kills=k and k.n or 0,
                corpses=own,db=dc,src=(not dc and "you") or (own>=PRIOR and "you") or (own>0 and "mixed") or "db"}
            info.found=info.found+hd+pd
            info.corpses=info.corpses+own
            if k and (k.n or 0)>0 then info.killing=true end
        end
    end
    table.sort(info.sources,function(a,b)
        if a.per~=b.per then return a.per>b.per end
        return a.id<b.id
    end)
    -- The best mob to farm lives in the open world: dungeon mobs only when nothing else drops it.
    for _,x in ipairs(info.sources) do
        local m=x.src=="db" and H.dbMob(x.id)
        if not (m and m.dungeon) then info.best=x break end
    end
    info.best=info.best or info.sources[1]
    info.db=info.found==0 and info.best~=nil and info.best.src=="db"
    -- Herbs, veins, pools and skinned corpses: items per node, the same way.
    local sharedNodes=H.shared and H.shared.nodes or {}
    local keys={}
    for key in pairs(H.nodeIndex()[iid] or {}) do keys[key]=true end
    if s then for key in pairs(s.nodes or {}) do keys[key]=true end end
    local itemsFromNodes,nodes=0,0
    for key in pairs(keys) do
        local k=s and s.nodes and s.nodes[key]
        local m=sharedNodes[key]
        local hq,hn=0,0
        if k then hq,hn=huntQty(k,iid),k.n or 0 end
        attributed=attributed+hq
        local pq,pn=m and m.items[iid] or 0,m and m.n or 0
        local per=blend(hq,hn,pq,pn)
        if per and hn>0 then
            itemsFromNodes=itemsFromNodes+per*hn
            nodes=nodes+hn
        end
        if per and per>0 then
            info.nodes[#info.nodes+1]={key=key,name=H.nodeLabel(key,k or m),per=per,gathered=hn}
            info.found=info.found+hn+pn
            if hn>0 then info.gathering=true end
        end
    end
    table.sort(info.nodes,function(a,b)
        if a.per~=b.per then return a.per>b.per end
        return a.key<b.key
    end)
    info.bestNode=info.nodes[1]
    -- Items of this kind from chests or pushed loot: counted by time.
    if s then
        local total=0
        for _,item in pairs(s.loot) do if item.id==iid then total=total+item.n end end
        info.other=math.max(0,total-attributed)
    end
    info.found=info.found+info.other
    info.perKill=kills>0 and itemsFromKills/kills or nil
    info.perNode=nodes>0 and itemsFromNodes/nodes or nil
    if s and secs>=60 then
        local perHour=(itemsFromKills+itemsFromNodes+info.other)*3600/secs
        if perHour>0 then info.perHour=perHour end
    end
    if info.left>0 then
        -- Kills or nodes left, by where most of it comes from.
        if itemsFromNodes>itemsFromKills and info.perNode then info.nodesLeft=math.ceil(info.left/info.perNode-1e-9)
        elseif info.perKill and info.perKill>0 then info.killsLeft=math.ceil(info.left/info.perKill-1e-9) end
        if info.perHour then info.eta=info.left*3600/info.perHour end
    elseif s then info.eta=0 end
    -- Dungeon drops: per run, and the time in runs with resets. Inside a run for this
    -- dungeon, or when only dungeon mobs drop the item.
    local run=s and H.currentRun(s)
    local dungeon=run and run.name
    if not dungeon and info.best then
        local m=H.dbMob(info.best.id)
        if m and m.dungeon then dungeon=H.mapName(m.map) end
    end
    local perRun,runs,prior=H.runDrops(dungeon,iid)
    if perRun and perRun>0 then
        info.dungeon,info.perRun,info.runs,info.prior=dungeon,perRun,runs,prior
        info.runLength,info.runAssumed=H.runLength(dungeon)
        if info.left>0 then
            info.runsLeft=math.ceil(info.left/perRun-1e-9)
            info.killsLeft,info.nodesLeft=nil,nil
            info.eta=info.runsLeft*info.runLength
        end
    end
    info.confidence=confidence(info)
    return info
end
function H.dropInfo(g)
    local c=cache[g]
    local now=GetTime()
    if c and now-c.t<REFRESH and c.n==g.n and c.goal==g.goal then return c.info end
    local info=compute(g)
    cache[g]={t=now,n=g.n,goal=g.goal,info=info}
    return info
end
function H.dropReset() cache=setmetatable({},{__mode="k"}) end

-- The best mob for an item goal that is not a target yet, with the kills it needs.
function H.bestSource(g)
    local b=H.dropInfo(g).best
    if not b or H.find(b.id) then return end
    local left=math.max(1,(g.goal or 1)-(g.n or 0))
    return {id=b.id,name=b.name,per=b.per,kills=math.min(999999,math.max(1,math.ceil(left/b.per-1e-9)))}
end

---------------------------------------------------------------- Text
local function approx(info) return info.confidence=="rough" and "~" or "" end
-- 0.45 per kill reads better as "1 per 2.2 kills".
function H.perKillText(per)
    if not per or per<=0 then return "none" end
    if per>=1 then return (("%.1f per kill"):format(per):gsub("%.0 "," ")) end
    return (("1 per %.1f kills"):format(1/per):gsub("%.0 "," "))
end
-- Compact item row: the time left, if known.
function H.dropEta(g)
    if g.n>=g.goal or not H.liveSession() then return end
    local info=H.dropInfo(g)
    if info.eta and info.eta>0 then return approx(info)..H.shortTime(info.eta) end
end
-- Details item row: kills and time left.
function H.dropLeft(g)
    if g.n>=g.goal or not H.liveSession() then return end
    local info=H.dropInfo(g)
    local a,out=approx(info),{}
    if info.killsLeft then out[#out+1]=a..H.group(info.killsLeft).." kills" end
    if info.runsLeft then out[#out+1]=a..H.group(info.runsLeft).." run"..(info.runsLeft==1 and "" or "s") end
    if info.nodesLeft then out[#out+1]=a..H.group(info.nodesLeft).." nodes" end
    if info.eta and info.eta>0 then out[#out+1]=a..H.shortTime(info.eta) end
    if #out>0 then return table.concat(out,"  •  ") end
end
local function row(tip,label,value,r,g,b)
    tip:AddDoubleLine(label,value,.8,.8,.8,r or 1,g or 1,b or 1)
end
-- Hover lines for an item goal (goal=true) or any looted item: where it drops and how often.
function H.dropTip(tip,g,goal)
    local info=H.dropInfo(g)
    local live=H.liveSession()
    if not goal then
        if #info.sources==0 and #info.nodes==0 then return end
        tip:AddLine(" ")
    end
    if info.typed then
        if live and info.left>0 and info.eta then row(tip,"Time left",approx(info)..H.shortTime(info.eta)) end
        tip:AddLine(live and g.n>0 and ("Estimated from your pace this hunt: "..H.group(g.n).." so far.")
            or "The estimate starts with the first one this hunt.",.56,.6,.66,true)
        return
    end
    if goal and info.left>0 and live and info.runsLeft then
        row(tip,"Per run",approx(info)..H.perRunText(info.perRun).."  in "..info.dungeon)
        row(tip,"Runs left",approx(info)..H.group(info.runsLeft))
        row(tip,"Time left",approx(info)..H.shortTime(info.eta).."  at "..H.shortTime(info.runLength).." a run"
            ..(info.runAssumed and " (assumed)" or " (resets included)"))
    elseif goal and info.left>0 and live then
        if info.perKill and info.perKill>0 then row(tip,"Drop rate",H.perKillText(info.perKill)) end
        if info.perNode and info.perNode>0 then row(tip,"Per node",("%.1f"):format(info.perNode)) end
        if info.killsLeft then row(tip,"Kills left",approx(info)..H.group(info.killsLeft)) end
        if info.nodesLeft then row(tip,"Nodes left",approx(info)..H.group(info.nodesLeft)) end
        if info.eta then
            local count=info.nodesLeft and H.gatherStats(live).nodes or H.allKills(live)
            local per=H.activeSecs()>=60 and count*3600/H.activeSecs()
            row(tip,"Time left",approx(info)..H.shortTime(info.eta)..(per and per>0 and ("  at "..H.num(per)..(info.nodesLeft and " nodes/h" or " kills/h")) or ""))
        end
    end
    if #info.sources>0 then
        local list={}
        for i=1,math.min(3,#info.sources) do
            local x=info.sources[i]
            list[#list+1]=x.name.." "..H.pct(x.chance)..(x.src=="db" and " db" or "")
        end
        row(tip,"Drops from",table.concat(list,"  •  "),.8,.8,.8)
        local b=info.best
        if info.perRun then row(tip,"Best to farm",info.dungeon.."  ("..H.perRunText(info.perRun)..")",.4,.85,.45)
        else row(tip,"Best to farm",b.name.."  ("..H.perKillText(b.per)..")",.4,.85,.45) end
        if goal and live and not info.killing then
            tip:AddLine("None of these mobs has been killed this hunt.",.95,.6,.3,true)
        end
        if info.perRun then
            row(tip,"Based on",H.group(info.runs).." run"..(info.runs==1 and "" or "s").." of "..info.dungeon
                ..(info.prior and info.runs<10 and " and the database" or ""),.56,.6,.66)
        elseif info.db then
            row(tip,"Based on","database "..H.pct(b.db)..": no drops seen yet",.56,.6,.66)
        else
            row(tip,"Based on",H.group(info.found).." drop"..(info.found==1 and "" or "s").." in "..H.group(info.corpses).." corpses"
                ..(info.confidence~="good" and ("  ("..info.confidence..")") or ""),.56,.6,.66)
        end
    end
    if #info.nodes>0 then
        local list={}
        for i=1,math.min(3,#info.nodes) do
            local x=info.nodes[i]
            list[#list+1]=x.name..(" %.1f"):format(x.per)
        end
        row(tip,"Gathered from",table.concat(list,"  •  "),.8,.8,.8)
    end
    if #info.sources==0 and #info.nodes==0 and info.other>0 then
        row(tip,"Source","not from mobs (counted by time)",.8,.8,.8)
    elseif #info.sources==0 and #info.nodes==0 then
        tip:AddLine("No drops seen yet. The estimate starts with the first one.",.56,.6,.66,true)
    end
end

---------------------------------------------------------------- Hunt ETA
-- When the hunt should finish under its rule: All and Loot wait for the slowest goal,
-- Any for the fastest, Kills for kill goals only. Unknown while a needed goal has no rate.
function H.huntEta()
    local d=H.db
    if d.continued or d.rule=="Time" or not d.session then return end
    local etas,unknown={},false
    local function add(t) if t then etas[#etas+1]=t else unknown=true end end
    if d.rule~="Loot" and d.mode~="Free" and #d.mobs>0 then
        local st=H.stats()
        if st.goal>0 and st.progress<st.goal then add(st.eta) end
    end
    if d.rule~="Kills" then
        for _,g in ipairs(d.items) do
            if g.n<g.goal then add(H.dropInfo(g).eta) end
        end
        for _,t in ipairs(H.extraGoals()) do
            if t.n<t.goal then add((t.xp and H.xpEta or H.valueEta)(t)) end
        end
    end
    if #etas==0 then return end
    if d.rule=="Any" then return math.min(unpack(etas)) end
    if unknown then return end
    return math.max(unpack(etas))
end
