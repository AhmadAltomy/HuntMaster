local _,H=...
-- Farming spots. Each kill and gather notes where the player stood, on a grid of GRID
-- percent of the zone map (session.cells: "map:gx:gy" = {n, sumX, sumY}). A saved hunt's
-- spot is its densest patch; spots within MERGE percent on one map are one spot in
-- HuntMasterShared.spots. Also waypoints and camps from the database.
local GRID=4
local MERGE=4
local HOURLY=300 -- shorter hunts cannot become a spot's preset
local PRICED=10   -- seconds a spot's value is kept before it is priced again
local function readable(v) return v~=nil and (not issecretvalue or not issecretvalue(v)) end
local function round(v) return math.floor(v*10+.5)/10 end

---------------------------------------------------------------- Where the player is
local cache,cachedAt
-- map (uiMapID), x, y in percent, or nil in instances and wherever the game says nothing.
-- Kept for 2 seconds; fresh reads it again.
function H.here(fresh)
    local now=GetTime()
    if not fresh and cachedAt and now-cachedAt<2 then
        if cache then return cache[1],cache[2],cache[3] end
        return
    end
    cachedAt,cache=now,nil
    if IsInInstance then
        local inside=IsInInstance()
        if not readable(inside) or inside then return end
    end
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
    local map=C_Map.GetBestMapForUnit("player")
    if not readable(map) or type(map)~="number" then return end
    local pos=C_Map.GetPlayerMapPosition(map,"player")
    if type(pos)~="table" then return end
    local x,y
    if pos.GetXY then x,y=pos:GetXY() else x,y=pos.x,pos.y end
    if not readable(x) or not readable(y) or type(x)~="number" or type(y)~="number" or (x==0 and y==0) then return end
    cache={map,x*100,y*100}
    return map,x*100,y*100
end
function H.hereReset() cachedAt,cache=nil,nil end
-- For loops a cell also counts how many mobs live there: the most kills of one visit (kills
-- at most GAP seconds apart). A visit lasts at most VISIT seconds, or mobs that came back
-- would count twice. id: the mob killed; gathering has none.
local GAP,VISIT=60,240
local function noteKill(c,id,now)
    if not c.at or now-c.at>GAP or now-c.from>VISIT then c.from,c.visit=now,0 end
    c.at,c.visit,c.kills=now,c.visit+1,(c.kills or 0)+1
    c.most=math.max(c.most or 0,c.visit)
    c.ids=c.ids or {}
    c.ids[id]=(c.ids[id] or 0)+1
end
function H.notePosition(s,id)
    if not s then return end
    local map,x,y=H.here()
    if not map then return end
    s.cells=s.cells or {}
    local key=map..":"..math.floor(x/GRID)..":"..math.floor(y/GRID)
    local c=s.cells[key]
    if not c then
        c={0,0,0}
        s.cells[key]=c
    end
    c[1],c[2],c[3]=c[1]+1,c[2]+x,c[3]+y
    if id then noteKill(c,id,H.db.elapsed) end
end
-- The densest patch of a hunt (a cell and its 8 neighbors): {map,x,y,n,mob}.
function H.spotOf(s)
    local cells=s and s.cells
    if type(cells)~="table" then return end
    local best
    for key in pairs(cells) do
        local map,gx,gy=key:match("^(%d+):(%-?%d+):(%-?%d+)$")
        if map then
            gx,gy=tonumber(gx),tonumber(gy)
            local n,sx,sy=0,0,0
            for dx=-1,1 do
                for dy=-1,1 do
                    local o=cells[map..":"..(gx+dx)..":"..(gy+dy)]
                    if o then n,sx,sy=n+o[1],sx+o[2],sy+o[3] end
                end
            end
            if n>0 and (not best or n>best.n or (n==best.n and key<best.key)) then
                best={key=key,map=tonumber(map),x=sx/n,y=sy/n,n=n}
            end
        end
    end
    if not best then return end
    local top,most
    for id,k in pairs(s.ledger or {}) do
        if (k.n or 0)>(most or 0) or ((k.n or 0)==most and top and id<top) then top,most=id,k.n or 0 end
    end
    return {map=best.map,x=round(best.x),y=round(best.y),n=best.n,mob=top}
end

---------------------------------------------------------------- Spots
-- A spot's totals: hunts, seconds, xp, kills, mobs, coins and loot ({[itemID]=n}, valued at
-- today's prices). value is the old value of hunts whose loot is not known (before 5.1).
-- guess: no hunt there noted a position, so the place is its main mob's camp.
local worths=setmetatable({},{__mode="k"})
function H.spotsReset() worths=setmetatable({},{__mode="k"}) end
local function mobName(id)
    if not id then return end
    local m=H.shared and H.shared.mobs[id]
    return (m and m.name) or H.db.names[id] or H.dbName(id) or ("NPC #"..id)
end
-- The spot a hunt belongs to: within MERGE percent, or the nearest within reach.
local function spotAt(p,reach)
    local best,bd
    for _,x in ipairs(H.shared.spots or {}) do
        local dist=x.map==p.map and (x.x-p.x)^2+(x.y-p.y)^2
        if dist and dist<=reach*reach then
            if reach==MERGE then return x end
            if not bd or dist<bd then best,bd=x,dist end
        end
    end
    return best
end
-- A spot moves as hunts join it: one already counted there may be a little further off.
function H.spotOfHunt(r) return type(r.spot)=="table" and r.spot.map and H.shared and spotAt(r.spot,MERGE*2) or nil end
-- What a hunt earned goes to its spot as coins and item counts, or as its value when its
-- loot is not known.
local function earn(spot,r,sign)
    if type(r.loot)~="table" then
        spot.value=math.max(0,spot.value+sign*(type(r.value)=="table" and r.value.total or 0))
        return
    end
    spot.coins=math.max(0,(spot.coins or 0)+sign*(r.coins or 0))
    spot.loot=spot.loot or {}
    for _,item in pairs(r.loot) do
        if item.id then
            local n=(spot.loot[item.id] or 0)+sign*(item.n or 0)
            spot.loot[item.id]=n>0 and n or nil
        end
    end
end
-- The hunt with the best value per hour here is the spot's preset.
local function preset(spot,r)
    local secs=r.seconds or 0
    if secs<HOURLY or type(r.config)~="table" then return end
    local rate=(type(r.value)=="table" and r.value.total or 0)*3600/secs
    if not spot.rate or rate>spot.rate then
        spot.rate,spot.config,spot.char=rate,H.copy(r.config),H.me and H.me() or nil
    end
end
-- 5.1.0: a hunt counted by its value on the day, counted by its loot from now on.
function H.priceSpot(r)
    if r.partial or type(r.loot)~="table" or type(r.value)~="table" then return end
    local spot=H.spotOfHunt(r)
    local value=r.value.total or 0
    if not spot or value<=0 or spot.value+1<value or (r.finish or 0)>(spot.last or 0) then return end
    spot.value=spot.value-value
    if spot.value<1 then spot.value=0 end
    earn(spot,r,1)
end
-- Takes a deleted hunt out of its spot.
local function dropSpot(r)
    local spot=H.spotOfHunt(r)
    if not spot or r.partial then return end
    local p=r.spot
    earn(spot,r,-1)
    spot.hunts=spot.hunts-1
    spot.seconds=math.max(0,spot.seconds-(r.seconds or 0))
    spot.xp=math.max(0,spot.xp-(r.xp or 0))
    spot.kills=math.max(0,spot.kills-(r.allKills or r.kills or 0))
    for id,k in pairs(r.ledger or {}) do
        local n=(spot.mobs[id] or 0)-(k.n or 0)
        spot.mobs[id]=n>0 and n or nil
    end
    if spot.hunts<=0 then
        for i,x in ipairs(H.shared.spots) do if x==spot then table.remove(H.shared.spots,i) break end end
        return
    end
    local w=math.max(1,p.n or 1)
    if not p.guess and not spot.guess and spot.w>w then
        spot.x,spot.y=round((spot.x*spot.w-p.x*w)/(spot.w-w)),round((spot.y*spot.w-p.y*w)/(spot.w-w))
        spot.w=spot.w-w
    end
    -- Its last visit and its preset may have been this hunt's: look at your other hunts here.
    local rate=(type(r.value)=="table" and r.value.total or 0)*3600/math.max(1,r.seconds or 0)
    local again=spot.rate and math.abs(spot.rate-rate)<1
    if again then spot.rate,spot.config,spot.char=nil,nil,nil end
    local last
    for _,h in ipairs(H.db.history) do
        if h~=r and not h.partial and H.spotOfHunt(h)==spot then
            last=math.max(last or 0,h.finish or h.start or 0)
            if again then preset(spot,h) end
        end
    end
    if last and spot.last==(r.finish or r.start) then spot.last=last end
end
-- Adds one saved hunt to its spot (called from H.absorb); sign -1 takes it out.
function H.absorbSpot(r,sign)
    local Sh=H.shared
    local p=type(r)=="table" and r.spot
    if not Sh or type(p)~="table" or not p.map or r.partial then return end
    Sh.spots=Sh.spots or {}
    if (sign or 1)<0 then return dropSpot(r) end
    local spot=spotAt(p,MERGE)
    if not spot then
        spot={map=p.map,x=p.x,y=p.y,w=0,hunts=0,seconds=0,value=0,coins=0,loot={},xp=0,kills=0,mobs={},guess=p.guess}
        table.insert(Sh.spots,spot)
    end
    if p.guess then
        -- An estimated place never moves a spot.
    elseif spot.guess then
        spot.x,spot.y,spot.w,spot.guess=p.x,p.y,math.max(1,p.n or 1),nil
    else
        local w=math.max(1,p.n or 1)
        spot.x,spot.y=round((spot.x*spot.w+p.x*w)/(spot.w+w)),round((spot.y*spot.w+p.y*w)/(spot.w+w))
        spot.w=spot.w+w
    end
    spot.hunts=spot.hunts+1
    spot.seconds=spot.seconds+(r.seconds or 0)
    earn(spot,r,1)
    spot.xp=spot.xp+(r.xp or 0)
    spot.kills=spot.kills+(r.allKills or r.kills or 0)
    spot.last=math.max(spot.last or 0,r.finish or r.start or 0)
    spot.zone=r.zone or spot.zone
    for id,k in pairs(r.ledger or {}) do
        if (k.n or 0)>0 then spot.mobs[id]=(spot.mobs[id] or 0)+k.n end
    end
    preset(spot,r)
end
-- A spot's main mob (most kills) and display name.
function H.spotName(spot)
    local top,most
    for id,n in pairs(spot.mobs or {}) do
        if not most or n>most or (n==most and id<top) then top,most=id,n end
    end
    return mobName(top) or spot.zone or "Spot",top
end
function H.spotRates(spot)
    local h=(spot.seconds or 0)/3600
    if h<=0 then return 0,0,0 end
    local now,c=GetTime(),worths[spot]
    if not c or now-c.t>=PRICED or c.n~=spot.hunts or c.old~=spot.value then
        local v=spot.value or 0
        if v>0 and H.selfFound() then
            -- Self-Found: an old saved value may hold auction prices, so its kills are valued again.
            v=0
            for id,n in pairs(spot.mobs or {}) do v=v+n*(H.mobPerKill(id) or 0) end
        else
            v=v+(spot.coins or 0)
            for iid,n in pairs(spot.loot or {}) do v=v+n*(H.itemWorth(iid) or 0) end
        end
        c={t=now,n=spot.hunts,old=spot.value,v=v}
        worths[spot]=c
    end
    return c.v/h,spot.xp/h,spot.kills/h
end
-- Spots by value per hour; on one map when map is given.
function H.spots(map)
    local out={}
    for _,x in ipairs(H.shared and H.shared.spots or {}) do
        if not map or x.map==map then out[#out+1]=x end
    end
    table.sort(out,function(a,b)
        local ra,rb=H.spotRates(a),H.spotRates(b)
        if ra~=rb then return ra>rb end
        return (a.last or 0)>(b.last or 0)
    end)
    return out
end

---------------------------------------------------------------- Camps and waypoints
-- The densest group of spawns: on map when given, else on the player's map when it lives
-- there, else on the map with the most spawns.
local function densest(m,only)
    local spawns=m and m.spawns
    if spawns and next(spawns) then
        local here=not only and H.here()
        local map=only or (here and spawns[here] and here) or m.map
        local points=map and spawns[map]
        if points and #points>=2 then
            local cells={}
            for i=1,#points-1,2 do
                local key=math.floor(points[i]/GRID)..":"..math.floor(points[i+1]/GRID)
                cells[key]=(cells[key] or 0)+1
            end
            local best,bn
            for key in pairs(cells) do
                local gx,gy=key:match("^(%-?%d+):(%-?%d+)$")
                gx,gy=tonumber(gx),tonumber(gy)
                local n=0
                for dx=-1,1 do for dy=-1,1 do n=n+(cells[(gx+dx)..":"..(gy+dy)] or 0) end end
                if not bn or n>bn or (n==bn and key<best) then best,bn=key,n end
            end
            local gx,gy=best:match("^(%-?%d+):(%-?%d+)$")
            gx,gy=tonumber(gx),tonumber(gy)
            local n,sx,sy=0,0,0
            for i=1,#points-1,2 do
                local cx,cy=math.floor(points[i]/GRID),math.floor(points[i+1]/GRID)
                if math.abs(cx-gx)<=1 and math.abs(cy-gy)<=1 then n,sx,sy=n+1,sx+points[i],sy+points[i+1] end
            end
            return {map=map,x=round(sx/n),y=round(sy/n),n=n,total=#points/2}
        end
    end
end
-- Where to find a mob, or a node by its key ("o<objectID>", "m<npcID>" for a corpse you
-- skin). Without the database, the best saved spot for a mob. With map, only there.
function H.camp(id,map)
    local npc=tostring(id):match("^m(%d+)$")
    if npc then id=npc end
    local m=H.spawnsOf(id)
    local c=densest(m,map)
    if c or map then return c end
    for _,spot in ipairs(H.spots()) do
        if spot.mobs and spot.mobs[id] then return {map=spot.map,x=spot.x,y=spot.y,spot=spot} end
    end
end
-- 5.1.0: hunts saved without a position (before 4.0) become spots at their main mob's camp,
-- when the database knows one in the zone they were in. A few hunts a second after login.
local SHARE,A_SECOND=.4,3
local placed,at
local function place(r)
    r.placed=true
    if r.spot or r.partial or (type(r.runs)=="table" and #r.runs>0) or type(r.ledger)~="table" or not r.zone then return end
    if (r.seconds or 0)<HOURLY then return end
    local top,most,all=nil,0,0
    for id,k in pairs(r.ledger) do
        local n=k.n or 0
        all=all+n
        if n>most or (n==most and top and id<top) then top,most=id,n end
    end
    local m=top and most>=all*SHARE and H.dbMob(top)
    if not m then return end
    local map
    for id,points in pairs(m.spawns) do
        if H.mapName(id)==r.zone and not H.isDungeonMap(id) and (not map or #points>#m.spawns[map]) then map=id end
    end
    local c=map and H.camp(top,map)
    if not c then return end
    r.spot={map=c.map,x=c.x,y=c.y,n=1,mob=top,guess=true}
    if H.counted(r) then H.absorbSpot(r) return true end
end
function H.placeHunts()
    if at==0 or not H.lfd() then return end
    local h=H.db.history
    at=at or #h
    local done=0
    while at>0 and done<A_SECOND do
        local r=h[at]
        at=at-1
        if r and not r.spot and not r.placed then
            done=done+1
            placed=place(r) or placed
        end
    end
    if at==0 and placed then
        placed=nil
        H.farmsReset()
        H.mapRefresh()
        H.soon()
    end
end
-- The continent and the world position in yards of a map point: x runs north, y runs west.
function H.worldPos(map,x,y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local ok,continent,pos=pcall(C_Map.GetWorldPosFromMapPos,map,CreateVector2D(x/100,y/100))
    if not ok or not continent or type(pos)~="table" then return end
    local wx,wy
    if pos.GetXY then wx,wy=pos:GetXY() else wx,wy=pos.x,pos.y end
    if not readable(wx) or not readable(wy) then return end
    return continent,wx,wy
end
-- Yards from the player to a map point on the same continent; nil, true for another one.
function H.distance(map,x,y)
    local pm,px,py=H.here()
    if not pm then return end
    local c1,x1,y1=H.worldPos(pm,px,py)
    local c2,x2,y2=H.worldPos(map,x,y)
    if not c1 or not c2 then return end
    if c1~=c2 then return nil,true end
    return math.sqrt((x1-x2)^2+(y1-y2)^2)
end
-- The game's waypoint arrow to a map point (x, y in percent). quiet: says nothing in chat.
function H.waypoint(map,x,y,label,quiet)
    if not (map and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates) then
        if not quiet then H.say("Waypoints are not available.") end
        return
    end
    if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(map) then
        if not quiet then H.say("A waypoint cannot be set on that map.") end
        return
    end
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map,x/100,y/100))
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    if quiet then return true end
    local zone=H.mapName(map)
    H.say(("Waypoint: %s%s (%.1f, %.1f)."):format(label or "spot",zone and (", "..zone) or "",x,y))
    return true
end
-- Waypoint to where a mob lives.
function H.goTo(id,name)
    local c=H.camp(id)
    if not c then H.say("No known place for "..(name or mobName(id) or "that")..".") return end
    return H.waypoint(c.map,c.x,c.y,name or mobName(id))
end
