local _,H=...
-- Farm loops: plans a round trip through a mob's camps (or the best mobs of a zone, or the
-- places of this hunt) that takes about as long as the mobs need to come back, guides you
-- from stop to stop with the game's waypoint, and learns from your laps. Route.lua does the
-- maths, the tracker's strip (Trial.lua) shows it, Map.lua and MiniPins.lua draw it.
-- session.loop = {kind ("mob", "zone", "hunt"), id, want, name, map, zone, stops, i (the stop
-- you are sent to), dir, plan {lap, kills, respawn, src}, laps, best, last, tot, ...}. A stop
-- is {x, y (percent), n (mobs there), ids {[npcID]=n}, id, name (its main mob)}.
local RADIUS=40        -- yards: one camp, and being there
local NEAR=25          -- yards: in another stop
local STAY=6           -- seconds there, or a kill: you chose it, you are not just passing
local GONE=80          -- yards: left without finishing
local QUIET=8          -- seconds without a fight, kill or loot: nothing left here
local AFTER=2          -- seconds after the last kill before the next stop is set
local RESPAWN=300      -- seconds until a mob is back, while yours are not known
local VISITS,ENOUGH=12,5
local DETOUR=1.3       -- the real way is longer than a straight line
local FOOT,RIDE=7,9    -- yards a second; short legs do not reach full mount speed
local LOOT=3           -- seconds to loot
local BETTER=1.1       -- a new plan is offered for this much more
local BUDGET=4         -- milliseconds of planning a frame
local function readable(v) return v~=nil and (not issecretvalue or not issecretvalue(v)) end
local function fighting() return InCombatLockdown and InCombatLockdown() and true or false end
local function running()
    local s=H.db and H.db.session
    return s and H.db.state~="setup" and s.loop or nil
end
function H.loopOn() return running()~=nil end

---------------------------------------------------------------- Jobs: planning spread over frames
local jobs={}
local began,calls
local function step()
    calls=calls+1
    if debugprofilestop then
        if debugprofilestop()-began>=BUDGET then coroutine.yield() end
    elseif calls>=100 then coroutine.yield() end
end
-- fn runs a little each frame; then done gets what it returned. A new job takes the place of
-- an unfinished one with the same key.
local function job(key,fn,done)
    for i=#jobs,1,-1 do if jobs[i].key==key then table.remove(jobs,i) end end
    jobs[#jobs+1]={key=key,co=coroutine.create(fn),done=done}
end
function H.loopStep()
    local j=jobs[1]
    if not j then return end
    began,calls=debugprofilestop and debugprofilestop(),0
    local ok,a,b=coroutine.resume(j.co)
    if ok and coroutine.status(j.co)~="dead" then return end
    for i,x in ipairs(jobs) do if x==j then table.remove(jobs,i) break end end
    if not ok then error(a,0) end
    j.done(a,b)
end

---------------------------------------------------------------- Respawn times
-- Account-wide: H.shared.respawn["map:npc"] = {seconds away, percent of the camp that was
-- back, ...}, the last VISITS visits.
local function back(away,r) return math.max(0,math.min(1,(away-.85*r)/(.15*r))) end
local function fit(list)
    local best,miss
    for r=60,1800,30 do
        local e=0
        -- Plain differences, not squares: one visit another player spoiled must not decide.
        for i=1,#list,2 do e=e+math.abs(back(list[i],r)-list[i+1]/100) end
        if not miss or e<miss-1e-6 or (e<miss+1e-6 and math.abs(r-RESPAWN)<math.abs(best-RESPAWN)) then best,miss=r,e end
    end
    return best
end
-- Seconds until a mob is back, and "visits" (yours) or "assumed".
function H.respawnOf(map,id)
    local e=H.shared and H.shared.respawn[map..":"..id]
    if e and #e>=ENOUGH*2 then return fit(e),"visits",#e/2 end
    return RESPAWN,"assumed",e and #e/2 or 0
end
local function visited(map,id,away,share)
    if not id or away<30 or away>3600 then return end
    local all=H.shared.respawn
    local key=map..":"..id
    local e=all[key] or {}
    all[key]=e
    e[#e+1],e[#e+2]=math.floor(away+.5),math.floor(share*100+.5)
    while #e>VISITS*2 do table.remove(e,1) end
end

---------------------------------------------------------------- Planning
-- The width and height of a zone map in yards.
local function size(map)
    if C_Map and C_Map.GetMapWorldSize then
        local w,h=C_Map.GetMapWorldSize(map)
        if readable(w) and readable(h) and type(w)=="number" and type(h)=="number" and w>0 and h>0 then return w,h end
    end
    local c,x1,y1=H.worldPos(map,0,0)
    local _,x2,y2=H.worldPos(map,100,100)
    if c and x2 then
        -- The world's x runs north: it is the map's height.
        local w,h=math.abs(y2-y1),math.abs(x2-x1)
        if w>0 and h>0 then return w,h end
    end
end
local function fight(id) return H.mobFight(id)+LOOT end
local function nameOf(id) return id and (H.nameOf(id):find("^NPC #") and H.dbName(id) or H.nameOf(id)) or "Stop" end
-- What one kill is worth for a loop: 1 when only kills count, else its loot value or XP.
local function gain(id,want)
    if want=="Kills" then return 1 end
    if want=="XP" then
        local info=H.mobInfo(id)
        return info and (info.n or 0)>0 and (info.xp or 0)/info.n or 0
    end
    return H.mobPerKill(id) or 0
end
-- Mobs of a zone worth a loop: the ones Best farms shows near your level, without elites.
local function zoneMobs(map)
    local out,level={},H.level()
    local hardcore=H.isHardcore()
    for _,id in ipairs(H.dbMobs()) do
        local m=H.dbMob(id)
        if m and m.spawns[map] and H.dbFarmable(id) and not H.db.ignore[id] then
            local a=H.mobAbout(id)
            if not a.dungeon and not a.elite and not a.rare and a.min and level and (a.max or a.min)>=level-3 and a.min<=level+2
                and not (hardcore and H.deathsTo(id)>0) then out[#out+1]=id end
        end
        step()
    end
    return out
end
-- The places of the running hunt, as {x, y (percent), n, ids}: the most kills made in one
-- visit tell how many mobs live there.
local function huntPlaces()
    local s=H.db.session
    local maps={}
    for key,c in pairs(s and H.db.state~="setup" and s.cells or {}) do
        local map=tonumber(key:match("^(%d+):"))
        if map and c.most then
            local m=maps[map] or {n=0}
            maps[map]=m
            m.n=m.n+c.kills
            m[#m+1]={x=c[2]/c[1],y=c[3]/c[1],n=c.most,ids=c.ids,key=key}
        end
    end
    local best
    for map,m in pairs(maps) do
        m.map=map
        if not best or m.n>best.n or (m.n==best.n and map<best.map) then best=m end
    end
    if best then table.sort(best,function(a,b) return a.key<b.key end) end
    return best
end
function H.loopPlaces() local p=huntPlaces() return p and #p or 0 end
-- Stops as Route.lua wants them, with today's gains and fight times.
local function weigh(stops,want,w,h)
    local out={}
    for i,s in ipairs(stops) do
        local c={x=s.x*w/100,y=s.y*h/100,n=s.n,g=0,f=H.routeInside(s.n),stop=s}
        for id,n in pairs(s.ids) do c.g,c.f=c.g+n*gain(id,want),c.f+n*fight(id) end
        out[i]=c
    end
    return out
end
-- The time the camps of a plan need to fill again: the average of their mobs.
local function refill(map,ids)
    local t,n,own=0,0,0
    for id,k in pairs(ids) do
        local r,src=H.respawnOf(map,id)
        t,n=t+r*k,n+k
        if src=="visits" then own=own+k end
    end
    return n>0 and t/n or RESPAWN,own>n/2 and "visits" or "assumed"
end
local function speed() local lv=H.level() return lv and lv>=40 and RIDE or FOOT end
-- Kills, value and XP an hour of a round through stops.
local function rates(stops,seconds)
    local k,v,x=0,0,0
    for _,s in ipairs(stops) do
        for id,n in pairs(s.ids) do k,v,x=k+n,v+n*gain(id,"Gold"),x+n*gain(id,"XP") end
    end
    local per=3600/math.max(1,seconds)
    return k*per,v*per,x*per
end
-- o: {kind, id (kind "mob"), map, want ("Gold" or "XP", kind "zone"), skip (dropped places),
-- detour}. Returns a plan, or nil and why not.
local function make(o)
    local map,want=o.map,o.kind=="zone" and (o.want or "Gold") or "Kills"
    local ids,points,all={},{},{}
    if o.kind=="hunt" then
        local places=huntPlaces()
        if not places or #places<3 then return nil,"Kill in 3 places first: a loop is made from where you hunt." end
        map=places.map
        local w,h=size(map)
        if not w then return nil,"The size of this zone is not known." end
        for _,p in ipairs(places) do
            local id,most,total
            total=0
            for k,n in pairs(p.ids) do total=total+n if not most or n>most or (n==most and k<id) then id,most=k,n end end
            local f=0
            for k,n in pairs(p.ids) do f=f+fight(k)*n/total end
            points[#points+1]={x=p.x*w/100,y=p.y*h/100,id=id,n=p.n,g=p.n,f=f*p.n}
            all[id]=(all[id] or 0)+p.n
        end
    else
        if not H.lfd() then return nil,"Planning a loop needs LibForeverData (Polestar). While you hunt, a loop can be made from your kills: Journal → Plan → Loops." end
        if o.kind=="mob" then
            local c=not map and H.camp(o.id)
            map=map or c and c.map
            ids[1]=o.id
        else
            if not H.dbReady() then return nil,"Reading the database… Try again in a moment." end
            ids=zoneMobs(map)
        end
        local w,h
        if map then w,h=size(map) end
        if not w then return nil,"No known place for "..(o.kind=="mob" and nameOf(o.id) or "a loop").."." end
        for _,id in ipairs(ids) do
            local m=H.dbMob(id)
            local at=m and m.spawns[map] or {}
            local g,f=gain(id,want),fight(id)
            if g>0 then
                for i=1,#at-1,2 do
                    points[#points+1]={x=at[i]*w/100,y=at[i+1]*h/100,id=id,n=1,g=g,f=f}
                    all[id]=(all[id] or 0)+1
                end
            end
            step()
        end
    end
    local w,h=size(map)
    local kept={}
    for _,p in ipairs(points) do
        local out
        for _,x in ipairs(o.skip or {}) do
            if (p.x-x[1]*w/100)^2+(p.y-x[2]*h/100)^2<=RADIUS*RADIUS then out=true end
        end
        if not out then kept[#kept+1]=p end
    end
    if #kept==0 then
        return nil,want=="XP" and "No mob near your level here that you have killed: XP is only known for those."
            or o.kind=="zone" and "No mob near your level is known in this zone." or "No known place for "..nameOf(o.id).."."
    end
    local camps=H.routeCamps(kept,RADIUS,step)
    local respawn,src=refill(map,all)
    local way={speed=speed(),detour=o.detour or DETOUR,respawn=respawn}
    local route,_,lap=H.routePlan(camps,way,step)
    if not route or #route<2 then
        return nil,"One camp is enough for "..(o.kind=="mob" and nameOf(o.id) or "the best mobs here")..": a loop would only add walking."
    end
    local stops,total={},{}
    for i,c in ipairs(route) do
        local id,most
        for k,n in pairs(c.ids) do
            if not most or n>most or (n==most and k<id) then id,most=k,n end
            total[k]=(total[k] or 0)+n
        end
        stops[i]={x=math.floor(c.x*10000/w+.5)/100,y=math.floor(c.y*10000/h+.5)/100,n=c.n,ids=c.ids,id=id,name=nameOf(id)}
    end
    -- The mobs on this round may come back at another pace than the zone's average.
    respawn,src=refill(map,total)
    local seconds=math.max(lap,respawn)
    local k,v,x=rates(stops,seconds)
    local main,most
    for id,n in pairs(total) do if not most or n>most or (n==most and id<main) then main,most=id,n end end
    local zone=H.mapName(map)
    return {kind=o.kind,id=o.kind=="mob" and o.id or main,want=want,map=map,zone=zone,name=o.kind=="zone" and zone or nameOf(main),stops=stops,
        plan={lap=seconds,kills=k,value=v,xp=x,respawn=respawn,src=src}}
end
function H.loopPlan(o,done) job(o.key or "plan",function() return make(o) end,done) end
-- The best loop of the zone you are in, for the Planner. Returns the plan, or nil and why.
local zone={}
function H.zoneLoop(want)
    local map=H.here()
    if not map then return nil,"Loops work outside, in the zone you are in." end
    if want=="XP" and H.maxLevel() then want="Gold" end
    local key=table.concat({map,want,tostring(H.level()),tostring(H.dbReady()),#H.db.history},":")
    if zone.key~=key then
        zone={key=key,why="Planning…"}
        local mine=zone
        H.loopPlan({key="zone",kind="zone",map=map,want=want},function(p,why)
            mine.plan,mine.why=p,why
            if zone==mine and H.redraw then H.redraw() end
        end)
    end
    return zone.plan,zone.why
end
function H.loopReset() zone={} end

---------------------------------------------------------------- What a loop made
local function totals() return {secs=0,kills=0,xp=0,coins=0,loot={}} end
local function now()
    local d=H.db
    local s=d.session
    local t={secs=d.elapsed,kills=H.allKills(s),xp=s.xp,coins=s.coins,loot={}}
    for _,item in pairs(s.loot) do if item.id then t.loot[item.id]=(t.loot[item.id] or 0)+item.n end end
    return t
end
local function add(to,a,b)
    to.secs,to.kills,to.xp,to.coins=to.secs+a.secs-b.secs,to.kills+math.max(0,a.kills-b.kills),to.xp+a.xp-b.xp,to.coins+a.coins-b.coins
    for iid,n in pairs(a.loot) do
        local more=n-(b.loot[iid] or 0)
        if more>0 then to.loot[iid]=(to.loot[iid] or 0)+more end
    end
end
local function saved(id)
    for i,x in ipairs(H.shared and H.shared.loops or {}) do if x.id==id then return x,i end end
end
-- A saved loop has the fields of a spot, so H.spotRates prices it at today's prices.
local function credit(rec,t)
    -- Counts bookings: each prices the loop again.
    rec.hunts=(rec.hunts or 0)+1
    rec.seconds,rec.kills,rec.xp,rec.coins=rec.seconds+t.secs,rec.kills+t.kills,rec.xp+t.xp,rec.coins+t.coins
    for iid,n in pairs(t.loot) do rec.loot[iid]=(rec.loot[iid] or 0)+n end
    rec.last=H.now()
end
-- Books what was made since the last time to the loop, and to its saved copy.
local function settle(l)
    if not l.base then return end
    local t,part=now(),totals()
    add(part,t,l.base)
    if part.secs<=0 and part.kills==0 then return end
    l.base=t
    local zero=totals()
    add(l.tot,part,zero)
    local rec=l.saved and saved(l.saved)
    if rec then credit(rec,part) end
end
local function worth(t)
    local v=t.coins
    for iid,n in pairs(t.loot) do v=v+n*(H.itemWorth(iid) or 0) end
    return v
end
local function lapText(secs) return ("%d:%02d"):format(math.floor(secs/60),math.floor(secs%60)) end
H.lapText=lapText
local function summary(l)
    return {name=l.name,laps=l.laps,best=l.best,secs=l.tot.secs,kills=l.tot.kills,stops=#l.stops,saved=l.saved}
end
-- "5 laps, best 6:10, 142 kills/h".
function H.loopSummary(x)
    local out={x.laps.." lap"..(x.laps==1 and "" or "s")}
    if x.best then out[#out+1]="best "..lapText(x.best) end
    if x.secs>=60 then out[#out+1]=H.num(x.kills*3600/x.secs).." kills/h" end
    return table.concat(out,", ")
end

---------------------------------------------------------------- Saved loops
local function bare(stops)
    local out={}
    for i,s in ipairs(stops) do out[i]={x=s.x,y=s.y,n=s.n,ids=H.copy(s.ids),id=s.id,name=s.name,full=s.full} end
    return out
end
-- The mobs of a loop, for its name and for the Coach, as a spot has them.
local function mobs(stops)
    local out={}
    for _,s in ipairs(stops) do for id,n in pairs(s.ids) do out[id]=(out[id] or 0)+n end end
    return out
end
local function keep(l)
    local Sh=H.shared
    Sh.loopSerial=(Sh.loopSerial or 0)+1
    local rec={id=Sh.loopSerial,kind=l.kind,mob=l.id,want=l.want,name=l.name,map=l.map,zone=l.zone,stops=bare(l.stops),skip=H.copy(l.skip),
        plan=H.copy(l.plan),laps=l.laps,best=l.best,hunts=0,seconds=0,value=0,coins=0,loot={},xp=0,kills=0,mobs=mobs(l.stops),created=H.now(),char=H.me and H.me() or nil}
    credit(rec,l.tot)
    table.insert(Sh.loops,rec)
    l.saved=rec.id
    return rec
end
-- Keeps the running loop, or the one of the hunt that just ended (from its recap).
local ended
function H.loopSave()
    local l=running() or ended
    if not l then return "No loop is running." end
    if l.saved and saved(l.saved) then return "This loop is saved already: Journal → Plan → Loops." end
    if running() then settle(l) end
    keep(l)
    H.say("Loop saved: "..l.name.." ("..#l.stops.." stops). Journal → Plan → Loops starts it again.")
    H.farmsReset()
    H.refresh()
end
function H.loopUnsaved(r) return ended~=nil and r~=nil and ended.hunt==r.id and not (ended.saved and saved(ended.saved)) end
function H.loopDelete(rec)
    local _,i=saved(rec.id)
    if i then table.remove(H.shared.loops,i) end
    H.farmsReset()
end
-- Saved loops, best value per hour first.
function H.loops()
    local out={}
    for _,x in ipairs(H.shared and H.shared.loops or {}) do out[#out+1]=x end
    table.sort(out,function(a,b)
        local x,y=H.spotRates(a),H.spotRates(b)
        if x~=y then return x>y end
        return a.id<b.id
    end)
    return out
end

---------------------------------------------------------------- Following
local world=setmetatable({},{__mode="k"})
local aimed,ours -- the stop the waypoint is on; true while the waypoint being set is the loop's
local function yards(l,s,c,x,y)
    local w=world[s]
    if not w then
        w={H.worldPos(l.map,s.x,s.y)}
        if not w[1] then return end
        world[s]=w
    end
    if w[1]~=c then return end
    return math.sqrt((w[2]-x)^2+(w[3]-y)^2)
end
local function player()
    local map,x,y=H.here(true)
    if map then return H.worldPos(map,x,y) end
end
function H.loopWorld(l,s) yards(l,s,0,0,0) return world[s] end
local function unaim()
    if aimed and C_Map and C_Map.ClearUserWaypoint then
        ours=true
        C_Map.ClearUserWaypoint()
        ours=nil
    end
    aimed=nil
end
local function aim(l)
    local s=l.stops[l.i]
    if l.held or aimed==s then return end
    ours=true
    H.waypoint(l.map,s.x,s.y,s.name,true)
    ours,aimed=nil,s
end
-- A waypoint set by you or another addon is respected until you click the strip.
function H.loopInit()
    if hooksecurefunc and C_Map and C_Map.SetUserWaypoint then
        hooksecurefunc(C_Map,"SetUserWaypoint",function()
            local l=running()
            if l and not ours and not l.held then l.held,aimed=true,nil H.soon() end
        end)
    end
end
local function after(l,i) return (i-1+l.dir)%#l.stops+1 end
local function fresh(l)
    l.passed,l.lapAt,l.at,l.prev,l.walk,l.stray=0,nil,nil,nil,0,nil
    for _,s in ipairs(l.stops) do s.seen=nil end
end
local function nearest(l)
    local c,x,y=player()
    local best,bd
    for i,s in ipairs(l.stops) do
        local far=c and yards(l,s,c,x,y)
        if far and (not bd or far<bd) then best,bd=i,far end
    end
    return best or 1
end
local function advance(l,i,left)
    l.passed=l.passed+((i-l.i)*l.dir)%#l.stops
    l.prev=left and l.stops[l.i] or nil
    l.i,l.at,l.walk,l.stray=i,nil,0,nil
end
-- A new plan with what your laps have shown, offered when it is clearly better.
local function tune(l)
    if l.kind=="hunt" or not H.db.settings.loopTune or l.refused or l.offer then return end
    local detour=l.way.yards>=500 and math.max(1,math.min(3,l.way.secs*speed()/l.way.yards)) or nil
    job("tune",function() return make({kind=l.kind,id=l.kind=="mob" and l.id or nil,map=l.map,want=l.want,skip=l.skip,detour=detour}) end,function(p)
        if not p or running()~=l then return end
        local w,h=size(l.map)
        local o={speed=speed(),detour=detour or DETOUR,respawn=p.plan.respawn}
        local old,new=H.routeRate(weigh(l.stops,l.want,w,h),o),H.routeRate(weigh(p.stops,l.want,w,h),o)
        if old>0 and new>=old*BETTER then l.found={stops=p.stops,plan=p.plan,more=new/old-1} end
    end)
end
local function lap(l,t)
    local seen=0
    for _,s in ipairs(l.stops) do if s.seen then seen=seen+1 end s.seen=nil end
    -- A round with most stops skipped is no lap.
    if l.lapAt and seen>=#l.stops*.6 then
        l.laps,l.last=l.laps+1,t-l.lapAt
        l.best=math.min(l.best or l.last,l.last)
        local rec=l.saved and saved(l.saved)
        if rec then rec.laps,rec.best=(rec.laps or 0)+1,math.min(rec.best or l.last,l.last) end
        settle(l)
        tune(l)
    end
    l.passed,l.lapAt=0,t
end
local function arrive(l,t)
    local s=l.stops[l.i]
    if l.prev and l.walk>0 then
        local a,b=world[l.prev],world[s]
        if a and b then l.way.secs,l.way.yards=l.way.secs+l.walk,l.way.yards+math.sqrt((a[2]-b[2])^2+(a[3]-b[3])^2) end
    end
    if not l.base then l.base=now() end
    if not l.lapAt or l.passed>=#l.stops then lap(l,t) end
    l.at,l.act,l.got,l.came,l.walk=t,t,0,H.now(),0
    s.seen=true
end
-- empty: nothing was left here, so what you found tells how much had come back.
local function leave(l,empty)
    local s=l.stops[l.i]
    if empty then
        local full=s.full or s.n
        if s.cleared then visited(l.map,s.id,l.came-s.cleared,math.min(1,l.got/full)) end
        -- Counted from the visit that killed at least half of them.
        if l.got>=full/2 then s.cleared=H.now() end
        if l.got>0 then s.full=math.max(s.full or 0,l.got) end
    else s.cleared=nil end
    advance(l,after(l,l.i),empty)
end
-- A kill, from H.credit.
function H.loopKill(id)
    local l=running()
    if not l then return end
    if not l.at then
        if l.stray then l.stray.killed=true end
    elseif l.stops[l.i].ids[id] then l.got=l.got+1 end
end
-- Once a second.
function H.loopTick()
    local l=running()
    local d=H.db
    if not l then
        if aimed then unaim() end
        return
    end
    if d.state~="running" then return end
    local t,war=d.elapsed,fighting()
    local c,x,y=player()
    local was=l.tick or t
    l.tick=t
    if not c then l.dist=nil return end
    local s=l.stops[l.i]
    local far=yards(l,s,c,x,y)
    if not l.at then
        if not war then l.walk=l.walk+math.max(0,t-was) end
        -- You went to another stop: go on from there.
        local other,od
        for i,o in ipairs(l.stops) do
            if i~=l.i and o~=l.prev and (not o.seen or l.passed>=#l.stops) then
                local f=yards(l,o,c,x,y)
                if f and f<=NEAR and (not far or f<far) and (not od or f<od) then other,od=i,f end
            end
        end
        if not other then l.stray=nil
        elseif not l.stray or l.stray.i~=other then l.stray={i=other,t=t}
        elseif l.stray.killed or t-l.stray.t>=STAY then
            advance(l,other)
            s,far=l.stops[other],od
        end
        if far and far<=RADIUS then arrive(l,t) end
    else
        local quiet=t-math.max(l.act,H.lastActive or 0)
        if war then l.act=t
        elseif not far or far>GONE then leave(l,false)
        elseif quiet>=QUIET or (l.got>=s.n and quiet>=AFTER) then leave(l,true) end
        s=l.stops[l.i]
        far=yards(l,s,c,x,y)
    end
    l.dist=far
    if war then return end
    if l.found then l.offer,l.found=l.found,nil end
    aim(l)
end

---------------------------------------------------------------- Starting and ending
local function inside()
    if not IsInInstance then return false end
    local v=IsInInstance()
    return readable(v) and v and true or false
end
local function say(p)
    local x=p.plan
    H.say(("Loop: %s, %d stops, ~%s a lap, about %s kills/h%s. Click the tracker's last line to skip a stop, right-click it for more."):format(p.name,#p.stops,
        H.shortTime(x.lap),H.num(x.kills),x.src=="assumed" and " (estimated)" or ""))
end
-- Starts following a plan, or a saved loop (rec), in this hunt or a new Free hunt. Returns
-- an error text.
function H.loopStart(p,rec)
    local d=H.db
    if inside() then return "Loops work outside, not in dungeons." end
    if d.state=="complete" or d.state=="timeout" then return "This hunt is over. Continue it or start a new one to walk a loop." end
    if running() then H.loopEnd(true) end
    if d.state=="setup" then
        H.run("free")
        if d.state=="setup" then return "Could not start a hunt." end
    end
    local l={kind=p.kind,id=p.mob or p.id,want=p.want,name=p.name,map=p.map,zone=p.zone,stops=bare(p.stops),skip=H.copy(p.skip) or {},plan=H.copy(p.plan),
        dir=1,i=1,laps=0,tot=totals(),way={secs=0,yards=0},saved=rec and rec.id or nil,hunt=d.session.id}
    fresh(l)
    l.i=nearest(l)
    d.session.loop=l
    H.recapHide()
    H.setLoopPreview(nil)
    say(l)
    H.loopTick()
    H.mapRefresh()
    H.refresh()
end
-- Plans and starts: o as for H.loopPlan.
function H.loopGo(o)
    H.say("Planning a loop…")
    H.loopPlan(o,function(p,why)
        local err=why
        if p then err=H.loopStart(p) end
        if err then H.say(err) end
    end)
end
-- The best loop of this zone, or the end of the running one.
function H.loopHere()
    if running() then H.loopEnd() return end
    local map=H.here()
    if not map or inside() then H.say("Loops work outside, not in dungeons.") return end
    H.dbStart()
    H.loopGo({kind="zone",map=map,want=H.db.coach.want=="XP" and not H.maxLevel() and "XP" or "Gold"})
end
local function finish(l)
    settle(l)
    local s=H.db.session
    s.looped=summary(l)
    l.hunt=s.id
    ended=l
    s.loop=nil
    unaim()
end
function H.loopEnd(quiet)
    local l=running()
    if not l then return end
    finish(l)
    if not quiet then H.say("Loop ended: "..H.loopSummary(summary(l))..".") end
    H.mapRefresh()
    H.refresh()
end
-- The hunt is being saved: its loop ends with it (from H.archive).
function H.loopArchive(s) if s.loop then finish(s.loop) end end
function H.loopSkip()
    local l=running()
    if not l then return "No loop is running." end
    l.stops[l.i].cleared=nil
    advance(l,after(l,l.i))
    if not fighting() then aim(l) end
    H.loopTick()
    H.mapRefresh()
    H.refresh()
end
function H.loopTo(i)
    local l=running()
    if not l or not l.stops[i] or i==l.i then return end
    advance(l,i)
    l.held=nil
    if not fighting() then aim(l) end
    H.mapRefresh()
    H.refresh()
end
function H.loopReverse()
    local l=running()
    if not l then return "No loop is running." end
    l.dir=-l.dir
    if not l.at then l.i=after(l,l.i) end
    local at,act=l.at,l.act
    fresh(l)
    -- The round starts again here.
    l.at,l.act=at,act
    if at then l.lapAt,l.stops[l.i].seen=at,true end
    if not fighting() then aim(l) end
    H.mapRefresh()
    H.refresh()
end
-- Takes a stop out: also when the loop is planned again.
function H.loopDrop(i)
    local l=running()
    if not l then return "No loop is running." end
    i=i or l.i
    if #l.stops<=2 then return "A loop needs 2 stops. End it instead." end
    local s=table.remove(l.stops,i)
    l.skip[#l.skip+1]={s.x,s.y}
    if i<l.i then l.i=l.i-1
    elseif i==l.i then
        l.at,l.prev,l.walk=nil,nil,0
        l.i=l.dir>0 and (i>#l.stops and 1 or i) or (i>1 and i-1 or #l.stops)
    end
    local rec=l.saved and saved(l.saved)
    if rec then rec.stops,rec.skip,rec.mobs=bare(l.stops),H.copy(l.skip),mobs(l.stops) end
    if not fighting() then aim(l) end
    H.mapRefresh()
    H.refresh()
end
local function accept(l)
    local x=l.offer
    local old=l.stops
    l.stops,l.plan,l.offer,l.best=bare(x.stops),x.plan,nil,nil
    -- What you know about a camp stays with it.
    for _,s in ipairs(l.stops) do
        local w=H.loopWorld(l,s)
        for _,o in ipairs(old) do
            local v=world[o]
            if w and v and v[1]==w[1] and (v[2]-w[2])^2+(v[3]-w[3])^2<=RADIUS*RADIUS/4 then s.cleared,s.full=o.cleared,o.full end
        end
    end
    fresh(l)
    l.i=nearest(l)
    local rec=l.saved and saved(l.saved)
    if rec then rec.stops,rec.plan,rec.mobs,rec.best=bare(l.stops),H.copy(l.plan),mobs(l.stops),nil end
    if not fighting() then aim(l) end
    H.mapRefresh()
end

---------------------------------------------------------------- The strip, its hover and menu
function H.loopShown()
    local st=H.db.state
    return running()~=nil and (st=="running" or st=="paused")
end
function H.loopText()
    local l=running()
    if l.offer then
        local n=#l.offer.stops-#l.stops
        return "Loop: "..(n==0 and "other stops" or (n>0 and "+" or "-")..math.abs(n).." stop"..(math.abs(n)==1 and "" or "s"))
            ..", about +"..math.floor(l.offer.more*100+.5).."%","click","accent"
    end
    if l.held then return "Loop: click to go on","your waypoint","dim" end
    local s=l.stops[l.i]
    local right="—"
    if l.at then right=s.n>l.got and (s.n-l.got).." left" or "done"
    elseif l.dist then right=H.group(math.floor(l.dist/5+.5)*5).." yd" end
    return "Loop "..l.i.."/"..#l.stops.."  "..s.name,right,"dim"
end
function H.loopTip(tip)
    local l=running()
    if not l then return end
    local d=H.db
    local function line(k,v,g) tip:AddDoubleLine(k,v,.8,.8,.8,1,g and .84 or 1,g and .3 or 1) end
    local function note(t) tip:AddLine(t,.56,.6,.66,true) end
    tip:SetText(l.name.." loop",1,1,1)
    if l.offer then
        line("New plan",#l.offer.stops.." stops  •  ~"..H.shortTime(l.offer.plan.lap))
        line("Yours",#l.stops.." stops")
        note("Planned again with your fight and walking times, and how fast mobs come back here. Click to take it, right-click to keep yours.")
        return
    end
    settle(l)
    line("This lap",l.lapAt and lapText(d.elapsed-l.lapAt) or "starts at the first stop")
    line("Planned","~"..lapText(l.plan.lap))
    if l.laps>0 then line("Laps",l.laps.."  •  last "..lapText(l.last).."  •  best "..(l.best and lapText(l.best) or "—")) end
    if l.tot.secs>=60 then
        local h=l.tot.secs/3600
        line("In this loop",H.num(l.tot.kills/h).." kills/h  •  "..H.short(worth(l.tot)/h).."/h",true)
    end
    tip:AddLine(" ")
    local i=l.i
    for k=1,math.min(3,#l.stops) do
        local s=l.stops[i]
        line((k==1 and (l.at and "Here" or "Next") or "Then").."  "..i,s.name.."  ×"..s.n)
        i=after(l,i)
    end
    local s=l.stops[l.i]
    local r,src,n=H.respawnOf(l.map,s.id)
    line("Back after","~"..H.shortTime(r)..(src=="visits" and "  (your "..n.." visits)" or "  (assumed)"))
    if H.trialOn() or (d.session.trial and not d.session.trial.hidden) then
        local left,right=H.trialLine()
        if left then line(left,right) end
    end
    local move=H.moveHint()
    if move then line("Better spot",move.name.."  "..select(2,H.moveText())) end
    note(l.held and "You set your own waypoint. Click to go on with the loop." or "Click: skip this stop. Right-click: more.")
end
local function menu(owner)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then H.loopEnd() return end
    local function act(fn) return function() local err=fn() if err then H.say(err) end end end
    MenuUtil.CreateContextMenu(owner,function(_,root)
        local l=running()
        if not l then return end
        root:CreateTitle(l.name.." loop")
        root:CreateButton("Reverse",act(H.loopReverse))
        root:CreateButton("Drop this stop",act(function() return H.loopDrop() end))
        root:CreateButton("Show on map",act(function() H.openMap(l.map) end))
        if not (l.saved and saved(l.saved)) then root:CreateButton("Save loop",act(H.loopSave)) end
        root:CreateButton("End loop",act(function() H.loopEnd() end))
    end)
end
function H.loopClick(button,owner)
    local l=running()
    if not l then return end
    if l.offer then
        if button=="RightButton" then l.offer,l.refused=nil,true else accept(l) end
        H.refresh()
    elseif button=="RightButton" then menu(owner)
    elseif l.held then
        l.held,aimed=nil,nil
        if not fighting() then aim(l) end
        H.refresh()
    else H.loopSkip() end
end

---------------------------------------------------------------- For the maps
-- The loop to draw: the running one, else the one picked in the Planner.
local preview
function H.setLoopPreview(p)
    preview=p
    if p then H.preview=nil end
    H.mapRefresh()
end
function H.loopDrawn() return running() or preview end
