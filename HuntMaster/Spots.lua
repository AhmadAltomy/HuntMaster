local _,H=...
-- Farming spots. Each kill and gather notes where the player stood, on a grid of GRID
-- percent of the zone map (session.cells: "map:gx:gy" = {n, sumX, sumY}). A saved hunt's
-- spot is its densest patch; spots within MERGE percent on one map are one spot in
-- HuntMasterShared.spots. Also waypoints, camps from the database and the dried-up alert.
local GRID=4
local MERGE=4
local HOURLY=300 -- shorter hunts cannot become a spot's preset
local SPOT_MINUTES=20 -- active minutes before the dried-up alert can fire
local SPOT_LOW,SPOT_OK=.6,.8
local function readable(v) return v~=nil and (not issecretvalue or not issecretvalue(v)) end
local function round(v) return math.floor(v*10+.5)/10 end

---------------------------------------------------------------- Where the player is
local cache,cachedAt
-- map (uiMapID), x, y in percent, or nil in instances and wherever the game says nothing.
function H.here()
    local now=GetTime()
    if cachedAt and now-cachedAt<2 then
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
function H.notePosition(s)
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
local function mobName(id)
    if not id then return end
    local m=H.shared and H.shared.mobs[id]
    return (m and m.name) or H.db.names[id] or H.dbName(id) or ("NPC #"..id)
end
-- Adds one saved hunt to its spot (called from H.absorb).
function H.absorbSpot(r)
    local Sh=H.shared
    local p=type(r)=="table" and r.spot
    if not Sh or type(p)~="table" or not p.map or r.partial then return end
    Sh.spots=Sh.spots or {}
    local spot
    for _,x in ipairs(Sh.spots) do
        if x.map==p.map and (x.x-p.x)^2+(x.y-p.y)^2<=MERGE*MERGE then spot=x break end
    end
    if not spot then
        spot={map=p.map,x=p.x,y=p.y,w=0,hunts=0,seconds=0,value=0,xp=0,kills=0,mobs={}}
        table.insert(Sh.spots,spot)
    end
    local w=math.max(1,p.n or 1)
    spot.x,spot.y=round((spot.x*spot.w+p.x*w)/(spot.w+w)),round((spot.y*spot.w+p.y*w)/(spot.w+w))
    spot.w=spot.w+w
    local secs=r.seconds or 0
    local value=type(r.value)=="table" and r.value.total or 0
    spot.hunts=spot.hunts+1
    spot.seconds=spot.seconds+secs
    spot.value=spot.value+value
    spot.xp=spot.xp+(r.xp or 0)
    spot.kills=spot.kills+(r.allKills or r.kills or 0)
    spot.last=math.max(spot.last or 0,r.finish or r.start or 0)
    spot.zone=r.zone or spot.zone
    for id,k in pairs(r.ledger or {}) do
        if (k.n or 0)>0 then spot.mobs[id]=(spot.mobs[id] or 0)+k.n end
    end
    -- The hunt with the best value per hour here is the spot's preset.
    if secs>=HOURLY and type(r.config)=="table" then
        local rate=value*3600/secs
        if not spot.rate or rate>spot.rate then
            spot.rate,spot.config,spot.char=rate,H.copy(r.config),H.me and H.me() or nil
        end
    end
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
    return spot.value/h,spot.xp/h,spot.kills/h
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
-- The densest group of a mob's spawns: on the player's map when it lives there, else on
-- the map with the most spawns. Without the database, the best saved spot for it.
function H.camp(id)
    local m=H.dbMob(id)
    local spawns=m and m.spawns
    if spawns and next(spawns) then
        local here=H.here()
        local map=(here and spawns[here] and here) or m.map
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
    for _,spot in ipairs(H.spots()) do
        if spot.mobs and spot.mobs[id] then return {map=spot.map,x=spot.x,y=spot.y,spot=spot} end
    end
end
-- Yards from the player to a map point, when both are on the same continent.
local function world(map,x,y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local ok,continent,pos=pcall(C_Map.GetWorldPosFromMapPos,map,CreateVector2D(x/100,y/100))
    if not ok or not continent or type(pos)~="table" then return end
    local wx,wy
    if pos.GetXY then wx,wy=pos:GetXY() else wx,wy=pos.x,pos.y end
    if not readable(wx) or not readable(wy) then return end
    return continent,wx,wy
end
function H.distance(map,x,y)
    local pm,px,py=H.here()
    if not pm then return end
    local c1,x1,y1=world(pm,px,py)
    local c2,x2,y2=world(map,x,y)
    if not c1 or not c2 or c1~=c2 then return end
    return math.sqrt((x1-x2)^2+(y1-y2)^2)
end
-- The game's waypoint arrow to a map point (x, y in percent).
function H.waypoint(map,x,y,label)
    if not (map and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates) then
        H.say("Waypoints are not available.")
        return
    end
    if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(map) then
        H.say("A waypoint cannot be set on that map.")
        return
    end
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map,x/100,y/100))
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    local zone=H.mapName(map)
    H.say(("Waypoint: %s%s (%.1f, %.1f)."):format(label or "spot",zone and (", "..zone) or "",x,y))
    return true
end
-- Waypoint to where a mob lives.
function H.goTo(id,name)
    local c=H.camp(id)
    if not c then H.say("No known place for "..(name or mobName(id) or "that mob")..".") return end
    return H.waypoint(c.map,c.x,c.y,name or mobName(id))
end

---------------------------------------------------------------- Dried-up alert
-- Once a hunt is 20 active minutes old: kills/h over the last 15 minutes below 60% of the
-- hunt's average alerts once, and again only after the rate is back to 80%.
local fired,firedFor,checked
function H.spotCheck()
    local d=H.db
    local S=d.settings
    if not S.alertSpot or d.state~="running" or not d.session then return end
    local s=d.session
    -- Dungeon farming pauses kills for every reset: not a spot drying up.
    if s.runs and #s.runs>0 then return end
    if firedFor~=s.id then fired,firedFor=nil,s.id end
    local now=GetTime()
    if checked and now-checked<60 then return end
    checked=now
    local secs=d.elapsed-(s.offset or 0)
    if secs<SPOT_MINUTES*60 or not H.paceReady() then return end
    local avg=H.allKills(s)*3600/secs
    local recent=H.pace("kills")
    if not recent or avg<=0 then return end
    if recent<avg*SPOT_LOW then
        if fired then return end
        fired=true
        local msg=("Kills slowed to %d/h from %d/h: the spot may be crowded."):format(math.floor(recent+.5),math.floor(avg+.5))
        local map=H.here()
        local mine=H.shownValue and H.shownValue(s,H.value(s)) or H.value(s).total
        local rate=mine*3600/secs
        for _,spot in ipairs(map and H.spots(map) or {}) do
            local v=H.spotRates(spot)
            if v>rate*1.1 then
                msg=msg.." Your spot "..H.spotName(spot).." here made "..H.short(v).."/h."
                break
            end
        end
        H.queueAlert("spot",msg)
    elseif recent>=avg*SPOT_OK then fired=nil end
end
function H.spotCheckReset() fired,firedFor,checked=nil,nil,nil end
