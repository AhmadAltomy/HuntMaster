local _,H=...
-- How fast you really kill each mob. Every kill in the open world is timed: the active
-- seconds since the kill before it, travel and looting included, at most GAP. Kept per
-- character (d.pace[npcID] = {n, s, lv}), because a mage and a warrior differ. fn and fs are
-- the kills and seconds of the fights alone, for loops, which count the way themselves.
local GAP=120     -- a longer wait is a break, not the time a kill takes
local OWN=20      -- timed kills before a mob's pace is yours alone
local LIKE=30     -- timed kills of similar mobs before their pace is used
local KEEP=300    -- about this many kills are remembered, so recent hunts weigh more
local OUTGROWN=5  -- levels gained since: the old pace no longer holds
local ELITE=3     -- an elite never fought is assumed to take this many times longer
local function readable(v) return v~=nil and (not issecretvalue or not issecretvalue(v)) end
function H.level()
    local lv=UnitLevel and UnitLevel("player")
    return readable(lv) and type(lv)=="number" and lv>0 and lv or nil
end

local FIGHT=.6    -- of the time a kill takes, the part that is the fight, while not measured

---------------------------------------------------------------- Timing kills
-- Active seconds in combat since the last kill.
local since,fought
function H.fightStart() since=H.db.elapsed end
function H.fightEnd()
    if since then fought,since=(fought or 0)+math.max(0,H.db.elapsed-since),nil end
end
local function fightTime(now)
    local t=(fought or 0)+(since and math.max(0,now-since) or 0)
    fought=nil
    if since then since=now end
    return t
end
function H.timeKill(id)
    local d=H.db
    local s=d.session
    if not s or not s.ledger then return end
    local from=s.lastKill or s.offset or 0
    s.lastKill=d.elapsed
    local fight=fightTime(d.elapsed)
    -- Dungeon runs have their own times, and the game hides some of those kills.
    if H.currentRun(s) then return end
    local k=H.kill(id)
    k.tn,k.ts=(k.tn or 0)+1,(k.ts or 0)+math.min(GAP,math.max(0,d.elapsed-from))
    if fight>0 then k.fn,k.fs=(k.fn or 0)+1,(k.fs or 0)+math.min(GAP,fight) end
end
local groups,usual
function H.paceReset() groups,usual=nil,nil end
local function stale(e,lv) return e.lv and lv and math.abs(lv-e.lv)>OUTGROWN end
-- Adds one saved hunt's timed kills.
function H.absorbPace(r,lv)
    local d=H.db
    if type(r)~="table" or type(r.ledger)~="table" or r.partial then return end
    d.pace=d.pace or {}
    for id,k in pairs(r.ledger) do
        if (k.tn or 0)>0 then
            k.ts=math.floor(k.ts*10+.5)/10
            local e=d.pace[id]
            if not e or stale(e,lv) then
                e={n=0,s=0}
                d.pace[id]=e
            end
            e.n,e.s,e.lv=e.n+k.tn,e.s+k.ts,lv or e.lv
            if e.n>KEEP then e.n,e.s=KEEP,e.s*KEEP/e.n end
            if (k.fn or 0)>0 then
                k.fs=math.floor(k.fs*10+.5)/10
                e.fn,e.fs=(e.fn or 0)+k.fn,(e.fs or 0)+k.fs
                if e.fn>KEEP then e.fn,e.fs=KEEP,e.fs*KEEP/e.fn end
            end
        end
    end
    H.paceReset()
end
-- 5.0.0: hunts saved before have no times: their active time is split by share of kills.
function H.seedPace(d)
    d.pace={}
    local lv=H.level()
    for i=#d.history,1,-1 do
        local r=d.history[i]
        local secs,all=(r.seconds or 0)-(r.offset or 0),0
        for _,k in pairs(type(r.ledger)=="table" and r.ledger or {}) do all=all+(k.n or 0) end
        if secs>=600 and all>0 and not r.partial and not (r.runs and #r.runs>0) then
            for id,k in pairs(r.ledger) do
                if (k.n or 0)>0 then
                    local e=d.pace[id] or {n=0,s=0,lv=lv}
                    d.pace[id]=e
                    e.n,e.s=e.n+k.n,e.s+math.min(GAP,secs/all)*k.n
                    if e.n>KEEP then e.n,e.s=KEEP,e.s*KEEP/e.n end
                end
            end
        end
    end
end

---------------------------------------------------------------- Estimates
-- Mobs alike to fight: elite or not, and below, around or above your level.
local function kind(a,lv)
    if not a.min or not lv then return end
    local diff=(a.min+(a.max or a.min))/2-lv
    return (a.elite and "elite" or "normal")..(diff>=2 and "+" or diff<=-4 and "-" or "")
end
local function similar(key)
    if not groups then
        groups={}
        for id,e in pairs(H.db.pace or {}) do
            local g=e.n>0 and kind(H.mobAbout(id),e.lv)
            if g then
                groups[g]=groups[g] or {n=0,s=0}
                groups[g].n,groups[g].s=groups[g].n+e.n,groups[g].s+e.s
            end
        end
    end
    local g=groups[key]
    return g and g.n>=LIKE and g.s>0 and g or nil
end
-- Your usual kills per hour: the median of your last 20 hunts of 10 minutes or more.
-- Returns pace, assumed (true when no hunt is long enough yet).
local PACE,PACE_MIN=120,600
function H.usualPace()
    local h=H.db.history
    if usual and usual.t==GetTime() and usual.n==#h and usual.first==h[1] then return usual.pace,usual.assumed end
    local list={}
    for _,r in ipairs(h) do
        local k=r.allKills or r.kills or 0
        if (r.seconds or 0)>=PACE_MIN and k>0 then list[#list+1]=k*3600/r.seconds end
        if #list>=20 then break end
    end
    local pace=PACE
    if #list>0 then
        table.sort(list)
        local n=#list
        pace=n%2==1 and list[(n+1)/2] or (list[n/2]+list[n/2+1])/2
    end
    usual={t=GetTime(),n=#h,first=h[1],pace=pace,assumed=#list==0}
    return pace,usual.assumed
end
-- Kills per hour to expect for one mob, and where that comes from:
-- "you" (this mob), "like" (mobs like it) or "usual" (your median, or the assumed 120).
function H.mobPace(id)
    local pace=H.usualPace()
    local each,src=3600/pace,"usual"
    local lv,a=H.level(),H.mobAbout(id)
    local key=kind(a,lv)
    local g=key and similar(key)
    if g then each,src=g.s/g.n,"like"
    elseif a.elite then each=each*ELITE end
    local e=(H.db.pace or {})[id]
    local n,s=0,0
    if e and not stale(e,lv) then n,s=e.n,e.s end
    local live=H.liveSession()
    local k=live and live.ledger[id]
    if k then n,s=n+(k.tn or 0),s+(k.ts or 0) end
    if n>0 and s>0 then
        local w=math.min(1,n/OWN)
        each=w*s/n+(1-w)*each
        if n>=OWN then src="you" end
    end
    return 3600/math.max(1,each),src
end
-- Seconds of fighting a mob takes: yours, blended with a part of its pace until OWN fights.
function H.mobFight(id)
    local each=FIGHT*3600/H.mobPace(id)
    local e=(H.db.pace or {})[id]
    local n,s=0,0
    if e and not stale(e,H.level()) then n,s=e.fn or 0,e.fs or 0 end
    local live=H.liveSession()
    local k=live and live.ledger[id]
    if k then n,s=n+(k.fn or 0),s+(k.fs or 0) end
    if n<=0 then return each end
    local w=math.min(1,n/OWN)
    return w*s/n+(1-w)*each
end
H.PACE_FROM={you="your kills of it",like="your kills of mobs like it",usual="your usual pace"}
