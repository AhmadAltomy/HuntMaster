local _,H=...
-- The Farm Planner's numbers: where an item drops and how long a goal takes at your own
-- pace, and which mobs near your level pay best. Your own data counts first; the
-- database (LibForeverData) fills in for mobs you have not killed. Each row says which.
local OWN=20 -- looted corpses before a mob's value per kill is yours alone
local ROWS=30
local FARMS=50
local CACHE=5
local EMPTY={}

-- Expected loot value per kill and where it comes from ("you", "db" or "mixed").
function H.mobPerKill(id)
    local info=H.mobInfo(id)
    local looted=info and info.looted or 0
    local own=looted>0 and H.corpseValue(info) or nil
    if own and looted>=OWN then return own,"you" end
    local loot=H.dbLoot(id)
    if not loot then return own,own and "you" or nil end
    local v=0
    for iid,c in pairs(loot) do
        -- Items per drop from your own loot when known (cloth comes in twos).
        local x=info and info.items[iid]
        local each=(x and x.d>0) and x.q/x.d or 1
        v=v+c*each*(H.itemWorth(iid) or 0)
    end
    if not own then return v,"db" end
    local w=looted/OWN
    return own*w+v*(1-w),"mixed"
end

-- Level text, rank and place of a mob from the database.
local function about(id)
    local m=H.dbMob(id)
    if not m then return {} end
    local lv=m.min and (m.min==m.max and tostring(m.min) or (m.min.."-"..(m.max or m.min)))
    return {level=lv,min=m.min,max=m.max,rank=m.rank,rare=m.rare,elite=m.rank==1 or m.rank==2 or m.rank==3,
        dungeon=m.dungeon,map=m.map,zone=H.mapName(m.map)}
end
H.mobAbout=about

-- Every source of an item, fastest to the goal first: mobs, dungeons, and the herbs, veins,
-- pools and skinned corpses you have gathered it from. Rows:
-- {id,name,per,chance,src,level,zone,map,rare,elite,dungeon,kills,time,pace,paceSrc,valueHour,dist}.
-- A node (kind "node", id its key) has no time until you have gathered a few of them.
-- Kept for a moment: the Plan tab redraws on every kill.
local found
function H.findItem(iid,goal)
    goal=math.max(1,goal or 1)
    local now=GetTime()
    local db=H.lfd()~=nil
    if found and found.iid==iid and found.goal==goal and found.db==db and now-found.t<CACHE then return found.rows,found.pace,found.assumed end
    local info=H.dropInfo({id=iid,item=true,goal=goal,n=0,all=true})
    local pace,assumed=H.usualPace()
    local rows,dungeons={},{}
    for _,x in ipairs(info.sources) do
        local a=about(x.id)
        if a.dungeon and a.zone then
            -- Dungeon mobs become one row per dungeon, timed in runs.
            local g=dungeons[a.zone] or {}
            dungeons[a.zone]=g
            if a.min then
                g.min=math.min(g.min or a.min,a.min)
                g.max=math.max(g.max or a.max or a.min,a.max or a.min)
            end
        else
            local row={id=x.id,name=x.name,per=x.per,chance=x.chance,src=x.src,level=a.level,zone=a.zone,map=a.map,
                rare=a.rare,elite=a.elite,dungeon=a.dungeon}
            row.kills=math.ceil(goal/x.per-1e-9)
            row.pace,row.paceSrc=H.mobPace(x.id)
            row.time=row.kills*3600/row.pace
            local v=H.mobPerKill(x.id)
            row.valueHour=v and v*row.pace or nil
            rows[#rows+1]=row
        end
    end
    -- Your own dungeon runs that brought the item count too.
    for _,e in pairs(H.shared and H.shared.dungeons or EMPTY) do
        if (e.drops[iid] or 0)>0 and not dungeons[e.name] then dungeons[e.name]={} end
    end
    for name,g in pairs(dungeons) do
        local per,runs,prior=H.runDrops(name,iid)
        if per and per>0 then
            local len,lenAssumed=H.runLength(name)
            local e=H.shared and H.shared.dungeons and H.shared.dungeons[name]
            local vh=e and (H.dungeonRates(e))
            local row={kind="dungeon",id="dungeon:"..name,name=name,zone=name,dungeon=true,perRun=per,runsSeen=runs,
                src=runs==0 and "db" or (prior and runs<10) and "mixed" or "you",runLength=len,lenAssumed=lenAssumed,
                level=g.min and (g.min==g.max and tostring(g.min) or (g.min.."-"..g.max)) or nil,
                valueHour=vh and vh>0 and vh or nil,uiMap=e and e.uiMap,dungeonInfo=e}
            row.runs=math.ceil(goal/per-1e-9)
            row.time=row.runs*len
            rows[#rows+1]=row
        end
    end
    for _,x in ipairs(info.nodes) do
        local npc=x.key:match("^m(%d+)$")
        local a=npc and about(npc) or EMPTY
        local known=H.nodeInfo(x.key)
        local row={kind="node",id=x.key,name=x.name,per=x.per,src="you",level=a.level,zone=a.zone,map=a.map,min=a.min,max=a.max,npc=npc}
        row.kills=math.ceil(goal/x.per-1e-9)
        row.gathered=known and known.n or 0
        row.pace=H.nodeRate(x.key)
        if row.pace then
            row.time=row.kills*3600/row.pace
            row.valueHour=H.nodeWorth(known)*row.pace
        end
        rows[#rows+1]=row
    end
    local function late(r) return not r.time and 2 or r.rare and 1 or 0 end
    table.sort(rows,function(a,b)
        if late(a)~=late(b) then return late(a)<late(b) end
        if a.time~=b.time then return a.time<b.time end
        return a.id<b.id
    end)
    while #rows>ROWS do table.remove(rows) end
    for _,r in ipairs(rows) do
        local c=r.kind~="dungeon" and H.camp(r.id)
        if c then
            r.dist=H.distance(c.map,c.x,c.y)
            if r.kind=="node" then r.place,r.zone=c,H.mapName(c.map) end
        end
    end
    found={iid=iid,goal=goal,db=db,t=now,rows=rows,pace=pace,assumed=assumed}
    return rows,pace,assumed
end

-- Mobs worth farming. f: band "near" (your level -3 to +2) or "all", solo (normal mobs
-- only), sort "value" or "xp". Mobs you have killed, plus the database once indexed.
local cache
function H.bestFarms(f)
    f=f or {}
    local now=GetTime()
    local key=(f.band or "near")..":"..tostring(f.solo)..":"..(f.sort or "value")..":"..tostring(H.lfd()~=nil)
    if cache and cache.key==key and now-cache.t<CACHE then return cache.rows,cache.pace,cache.assumed end
    local pace,assumed=H.usualPace()
    local level=UnitLevel and UnitLevel("player")
    if type(level)~="number" or (issecretvalue and issecretvalue(level)) then level=nil end
    local seen,rows={},{}
    local function consider(id)
        if seen[id] then return end
        seen[id]=true
        local a=about(id)
        if a.dungeon or (f.solo and (a.elite or a.rare)) then return end
        if f.band~="all" then
            if not a.min or not level then return end
            if (a.max or a.min)<level-3 or a.min>level+2 then return end
        end
        local v,src=H.mobPerKill(id)
        if not v or v<=0 then return end
        local info=H.mobInfo(id)
        local xp=info and info.n>0 and info.xp>0 and info.xp/info.n or nil
        local name=(info and info.name and not info.name:find("^NPC #") and info.name) or H.dbName(id) or H.nameOf(id)
        local mine,from=H.mobPace(id)
        rows[#rows+1]={id=id,name=name,level=a.level,zone=a.zone,map=a.map,elite=a.elite,rare=a.rare,perKill=v,src=src,
            pace=mine,paceSrc=from,valueHour=v*mine,xpHour=xp and xp*mine or nil,top=H.topDrops(id,2)}
    end
    for id in pairs(H.shared and H.shared.mobs or EMPTY) do consider(id) end
    for _,id in ipairs(H.dbMobs()) do if H.dbFarmable(id) then consider(id) end end
    -- Your dungeons, by what your runs made with resets included.
    for _,e in ipairs(H.dungeons()) do
        local vh,xh,_,perRun=H.dungeonRates(e)
        if vh>0 then
            local top={}
            local best={}
            for iid,n in pairs(e.drops) do best[#best+1]={id=iid,v=n*(H.itemWorth(iid) or 0)} end
            table.sort(best,function(a,b) if a.v~=b.v then return a.v>b.v end return a.id<b.id end)
            for i=1,math.min(2,#best) do top[i]={id=best[i].id} end
            rows[#rows+1]={kind="dungeon",id="dungeon:"..e.name,name=e.name,zone=e.kind=="raid" and "raid" or "dungeon",dungeon=true,
                perRun=perRun,src="you",valueHour=vh,xpHour=xh>0 and xh or nil,top=top,uiMap=e.uiMap,dungeonInfo=e}
        end
    end
    local byXP=f.sort=="xp"
    table.sort(rows,function(a,b)
        local x,y=byXP and (a.xpHour or -1) or a.valueHour,byXP and (b.xpHour or -1) or b.valueHour
        if x~=y then return x>y end
        return a.id<b.id
    end)
    while #rows>FARMS do table.remove(rows) end
    cache={key=key,t=now,rows=rows,pace=pace,assumed=assumed}
    return rows,pace,assumed
end
-- New prices, settings or saved hunts: compute again on the next draw.
function H.farmsReset()
    cache,found=nil,nil
    H.paceReset()
    H.coachReset()
    H.spotsReset()
    H.loopReset()
end

-- A mob's most valuable drops per kill: { {id,chance,src}, ... }.
function H.topDrops(id,n)
    local list,have={},{}
    local info=H.mobInfo(id)
    if info and info.looted>0 then
        for iid,x in pairs(info.items) do
            local c=x.d/info.looted
            if c>0 then
                have[iid]=true
                list[#list+1]={id=iid,chance=c,v=c*(H.itemWorth(iid) or 0),src="you"}
            end
        end
    end
    for iid,c in pairs(H.dbLoot(id) or EMPTY) do
        if not have[iid] then list[#list+1]={id=iid,chance=c,v=c*(H.itemWorth(iid) or 0),src="db"} end
    end
    table.sort(list,function(a,b)
        if a.v~=b.v then return a.v>b.v end
        return a.id<b.id
    end)
    while #list>(n or 3) do table.remove(list) end
    return list
end
