local _,H=...
-- Farm loops, the maths: spawns are grouped into camps, and the round trip through some of
-- them that earns the most per hour is picked. A lap shorter than the respawn time ends in
-- waiting, a longer one in walking: gain per lap / max(lap time, respawn time) weighs both.
-- No game calls here: positions are in yards, and step() is called often so that the caller
-- can spread the work over frames.
local STOPS=25         -- stops in a loop, at most
local STARTS=8         -- camps a loop is grown from
local WORTH=1.005      -- a stop must raise the gain per hour by this much
local sqrt,floor,max=math.sqrt,math.floor,math.max
local function dist(a,b) return sqrt((a.x-b.x)^2+(a.y-b.y)^2) end

---------------------------------------------------------------- Camps
-- Seconds on foot between n mobs spread over one camp (about .7 of the root of their number
-- times its area, at 7 yards a second).
function H.routeInside(n) return n>1 and 7*sqrt(n) or 0 end
-- points: {x, y, id, n (mobs there, 1 when nil), g (gain), f (seconds to kill)}, the last two
-- for all n. Returns camps {x, y, n, g, f, ids={[id]=n}}: the densest circle first, then the
-- densest of what is left.
function H.routeCamps(points,radius,step)
    local grid,r2={},radius*radius
    local function key(cx,cy) return cx*100003+cy end
    local function near(p,fn)
        local cx,cy=floor(p.x/radius),floor(p.y/radius)
        for dx=-1,1 do for dy=-1,1 do
            for _,q in ipairs(grid[key(cx+dx,cy+dy)] or {}) do
                if not q.used and (p.x-q.x)^2+(p.y-q.y)^2<=r2 then fn(q) end
            end
        end end
    end
    local all={}
    for i,p in ipairs(points) do
        local q={x=p.x,y=p.y,id=p.id,n=p.n or 1,g=p.g,f=p.f,i=i}
        all[i]=q
        local k=key(floor(q.x/radius),floor(q.y/radius))
        grid[k]=grid[k] or {}
        table.insert(grid[k],q)
    end
    for _,p in ipairs(all) do
        p.sum=0
        near(p,function(q) p.sum=p.sum+q.g end)
        step()
    end
    local out={}
    while true do
        local best
        for _,p in ipairs(all) do
            if not p.used and (not best or p.sum>best.sum+1e-9) then best=p end
        end
        if not best then break end
        local members={}
        near(best,function(q) members[#members+1]=q end)
        local c={x=0,y=0,n=0,g=0,f=0,ids={}}
        for _,q in ipairs(members) do
            q.used=true
            c.x,c.y,c.n,c.g,c.f=c.x+q.x*q.n,c.y+q.y*q.n,c.n+q.n,c.g+q.g,c.f+q.f
            if q.id then c.ids[q.id]=(c.ids[q.id] or 0)+q.n end
        end
        c.x,c.y=c.x/c.n,c.y/c.n
        c.f=c.f+H.routeInside(c.n)
        for _,q in ipairs(members) do near(q,function(p) p.sum=p.sum-q.g end) end
        out[#out+1]=c
        step()
    end
    return out
end

---------------------------------------------------------------- The order of the stops
function H.routeLength(t)
    local s=0
    for i=1,#t do s=s+dist(t[i],t[i%#t+1]) end
    return #t>1 and s or 0
end
-- 2-opt turns a piece of the round around, Or-opt moves up to three stops elsewhere, until
-- neither makes it shorter.
local function improve(t,step)
    local n=#t
    if n<4 then return end
    local better=true
    while better do
        better=false
        for i=1,n-1 do
            for j=i+2,n do
                if not (i==1 and j==n) then
                    local a,b,c,e=t[i],t[i+1],t[j],t[j%n+1]
                    if dist(a,c)+dist(b,e)<dist(a,b)+dist(c,e)-1e-6 then
                        local x,y=i+1,j
                        while x<y do t[x],t[y]=t[y],t[x] x,y=x+1,y-1 end
                        better=true
                    end
                end
            end
        end
        step()
        for size=1,math.min(3,n-3) do
            for i=1,n do
                local piece,rest={},{}
                for k=0,size-1 do piece[#piece+1]=t[(i+k-1)%n+1] end
                for k=size,n-1 do rest[#rest+1]=t[(i+k-1)%n+1] end
                local a,z=piece[1],piece[size]
                local saved=dist(rest[#rest],a)+dist(z,rest[1])-dist(rest[#rest],rest[1])
                local at,most,turned
                for k=1,#rest-1 do
                    local p,q=rest[k],rest[k+1]
                    local base=saved+dist(p,q)
                    local one,two=base-dist(p,a)-dist(z,q),base-dist(p,z)-dist(a,q)
                    if one>1e-6 and (not most or one>most) then at,most,turned=k,one,false end
                    if two>1e-6 and (not most or two>most) then at,most,turned=k,two,true end
                end
                if at then
                    local k=0
                    local function put(c) k=k+1 t[k]=c end
                    for x=1,at do put(rest[x]) end
                    for x=1,size do put(piece[turned and size+1-x or x]) end
                    for x=at+1,#rest do put(rest[x]) end
                    better=true
                end
            end
            step()
        end
    end
end

---------------------------------------------------------------- The loop
-- o: {speed (yards a second), detour (real way / straight line), respawn (seconds)}.
-- Returns the gain per hour and the seconds of a lap, fights and walking, without waiting.
function H.routeRate(t,o)
    local g,f=0,0
    for _,c in ipairs(t) do g,f=g+c.g,f+c.f end
    local lap=f+H.routeLength(t)*o.detour/o.speed
    return g*3600/max(lap,o.respawn,1),lap
end
-- Grows a round trip from camp first: each time the stop that pays best for its detour.
local function grow(camps,first,o,step,greedy)
    local t,used={first},{[first]=true}
    local rate=H.routeRate(t,o)
    while #t<STOPS do
        local g,f=0,0
        for _,c in ipairs(t) do g,f=g+c.g,f+c.f end
        local walk=H.routeLength(t)
        local best,at,top
        for _,c in ipairs(camps) do
            if not used[c] then
                local add,k
                for i=1,#t do
                    local a,b=t[i],t[i%#t+1]
                    local x=dist(a,c)+dist(c,b)-dist(a,b)
                    if not add or x<add then add,k=x,i end
                end
                local more=c.f+add*o.detour/o.speed
                local now=(g+c.g)*3600/max(f+(walk+add)*o.detour/o.speed+c.f,o.respawn,1)
                if now>rate*WORTH then
                    -- While there is time left before the first camp is back, what counts is
                    -- the gain for the time a stop takes.
                    local score=greedy and now or c.g/max(more,1)
                    if not top or score>top+1e-9 then best,at,top=c,k,score end
                end
            end
        end
        step()
        if not best then break end
        table.insert(t,at+1,best)
        used[best]=true
        improve(t,step)
        rate=H.routeRate(t,o)
    end
    return t,rate
end
-- The best loop through camps: {stops in order}, gain per hour, seconds of a lap.
function H.routePlan(camps,o,step)
    local list={}
    for i,c in ipairs(camps) do if c.g>0 then list[#list+1]=c c.order=i end end
    table.sort(list,function(a,b)
        if a.g~=b.g then return a.g>b.g end
        return a.order<b.order
    end)
    local best,top
    for i=1,math.min(STARTS,#list) do
        for _,greedy in ipairs({false,true}) do
            local t,rate=grow(list,list[i],o,step,greedy)
            if not top or rate>top+1e-9 then best,top=t,rate end
        end
    end
    if not best then return end
    local rate,lap=H.routeRate(best,o)
    return best,rate,lap
end
