local _,H=...
-- The Coach: the best hunts for the time you have, from your spots, mobs near your level
-- and your dungeons, with the trip there counted. And "stay or move": a better spot of
-- yours while you hunt. Your own numbers count for more than the database's.
local TRUST={you=1,mixed=.9,db=.75}
local OPEN=180           -- minutes assumed when no time is set
local UNKNOWN=600        -- seconds for a trip of unknown length (another continent)
local DETOUR=1.3         -- roads are longer than a straight line
local SPOT_MIN=600       -- seconds at a spot before the Coach suggests it
local MOBS=15            -- mobs looked at closely, best first
local TOP=3
local CACHE=5
local EMPTY={}

---------------------------------------------------------------- Trips
-- Seconds to a place: on foot below level 40, at 60% mount speed from 40. The second
-- return is true when it is on another continent.
function H.travel(map,x,y)
    if not map then return end
    local yards,far=H.distance(map,x,y)
    if not yards then return nil,far end
    local lv=H.level()
    return yards*DETOUR/((lv and lv>=40) and 11.2 or 7)
end
function H.travelText(x)
    if x.travel then return x.travel<60 and "right here" or (H.shortTime(x.travel).." away") end
    return x.far and "another continent" or nil
end

---------------------------------------------------------------- Candidates
local function topMob(spot)
    local _,id=H.spotName(spot)
    return id
end
local function deathsAt(spot)
    local n=0
    for id in pairs(spot.mobs or EMPTY) do n=math.max(n,H.deathsTo(id)) end
    return n
end
-- Value per hour at a spot. A short visit can be one lucky drop: until an hour is spent
-- there, it blends with what its main mob is worth at your pace.
local function spotRate(spot,want)
    local v,xp=H.spotRates(spot)
    if want=="XP" then return xp end
    local id=topMob(spot)
    local w=math.min(1,(spot.seconds or 0)/3600)
    local each=id and w<1 and H.mobPerKill(id)
    if each then return w*v+(1-w)*each*H.mobPace(id) end
    return v
end
H.spotRate=spotRate
-- Too strong for you, or worth no XP any more.
local function suits(id,want)
    local lv,a=H.level(),id and H.mobAbout(id) or EMPTY
    if not lv or not a.min then return true end
    if a.min>lv+3 then return false end
    return want~="XP" or (a.max or a.min)>=lv-5
end
local function plural(n,word) return H.group(n).." "..word..(n==1 and "" or "s") end

-- f: minutes (0 = open), want "Gold", "XP" or "Item", item and goal for "Item".
-- Rows, best first, at most 3: {kind, id, name, zone, rate (an hour), total (in the time),
-- travel, far, src, basis, place, spot, loop or dungeonInfo, runs, deaths, time (for the goal)}.
local cache
function H.coachReset() cache=nil end
function H.coach(f)
    local minutes,want=f.minutes or 0,f.want or "Gold"
    if want=="XP" and H.maxLevel() then want="Gold" end
    local now=GetTime()
    local key=table.concat({minutes,want,tostring(f.item),tostring(f.goal),tostring(H.dbReady()),#H.db.history},":")
    if cache and cache.key==key and now>=cache.t and now-cache.t<CACHE then return cache.rows end
    local T=(minutes>0 and minutes or OPEN)*60
    local hardcore=H.isHardcore()
    local rows,have={},{}
    local function add(x)
        x.want=want
        if not x.rate or x.rate<=0 then return end
        -- On Hardcore a mob that killed a character of yours is never suggested.
        if hardcore and (x.deaths or 0)>0 then return end
        local trust=TRUST[x.src] or 1
        if x.kind=="dungeon" then
            if H.dungeonLocked(x.name) then return end
            local runs=math.floor(T/x.runLength+.25)
            if hardcore and (H.level() or 60)<60 then runs=math.min(runs,1) end
            if runs<1 then return end
            x.runs,x.total=runs,x.perRun*runs
        else
            if x.place then x.travel,x.far=H.travel(x.place.map,x.place.x,x.place.y) end
            local left=T-(x.travel or UNKNOWN)
            if left<=0 then return end
            x.total=x.rate*left/3600
        end
        x.score=x.total*trust
        rows[#rows+1]=x
    end
    if want=="Item" then
        if f.item then
            for i,x in ipairs((H.findItem(f.item,f.goal or 1))) do
                if i>MOBS then break end
                if x.kind=="dungeon" then
                    add({kind="dungeon",id=x.id,name=x.name,zone=x.name,rate=x.perRun*3600/x.runLength,perRun=x.perRun,runLength=x.runLength,
                        src=x.src,dungeonInfo=x.dungeonInfo,uiMap=x.uiMap,goalTime=x.time,
                        basis=(x.runsSeen>0 and ("your "..plural(x.runsSeen,"run")) or "database").."  •  "..H.perRunText(x.perRun)})
                elseif x.kind=="node" then
                    if x.pace and (not x.npc or suits(x.npc,want)) then
                        add({kind="node",id=x.id,name=x.name,zone=x.zone,rate=x.per*x.pace,pace=x.pace,src="you",place=x.place,goalTime=x.time,
                            deaths=x.npc and H.deathsTo(x.npc) or 0,basis="your "..plural(x.gathered,"node").."  •  "..H.perNodeText(x.per)})
                    end
                elseif suits(x.id,want) and not (x.rare and x.src=="db") and not (x.elite and x.src=="db") then
                    add({kind="mob",id=x.id,name=x.name,zone=x.zone,rate=x.per*x.pace,src=x.src,place=H.camp(x.id),goalTime=x.time,
                        deaths=H.deathsTo(x.id),kills=x.kills,
                        basis=(x.src=="db" and "database" or "your loot").."  •  "..H.perKillText(x.per)})
                end
            end
        end
    else
        -- A saved loop is a spot with a way through it: it takes the place of the spot.
        local looped={}
        for _,l in ipairs(H.loops()) do
            local id=topMob(l)
            if l.seconds>=SPOT_MIN and suits(id,want) then
                if id then have[id],looped[l.map..":"..id]=true,true end
                local rate=spotRate(l,want)
                add({kind="loop",id="loop"..l.id,name=l.name.." loop",zone=l.zone,rate=rate,src="you",loop=l,
                    place={map=l.map,x=l.stops[1].x,y=l.stops[1].y},deaths=deathsAt(l),
                    basis="your "..plural(l.laps,"lap").."  •  "..H.coachAmount(rate,want).."/h"})
            end
        end
        for _,spot in ipairs(H.spots()) do
            local id=topMob(spot)
            if (spot.seconds or 0)>=SPOT_MIN and suits(id,want) and not (id and looped[spot.map..":"..id]) then
                if id then have[id]=true end
                local rate=spotRate(spot,want)
                add({kind="spot",id=id,name=(H.spotName(spot)),zone=spot.zone or H.mapName(spot.map),rate=rate,src="you",spot=spot,
                    place={map=spot.map,x=spot.x,y=spot.y},deaths=deathsAt(spot),
                    basis="your "..plural(spot.hunts,"hunt").."  •  "..H.coachAmount(rate,want).."/h"})
            end
        end
        local farms=H.bestFarms({band=H.lfd() and "near" or "all",solo=true,sort=want=="XP" and "xp" or "value"})
        local n=0
        for _,x in ipairs(farms) do
            local rate
            if want=="XP" then rate=x.xpHour else rate=x.valueHour end
            if x.kind=="dungeon" then
                local e=x.dungeonInfo
                local len=H.runLength(x.name)
                local per=want=="XP" and (e.runs>0 and e.xp/e.runs or 0) or x.perRun
                add({kind="dungeon",id=x.id,name=x.name,zone=x.name,rate=rate,perRun=per,runLength=len,src="you",dungeonInfo=e,uiMap=x.uiMap,
                    basis="your "..plural(e.runs,"run").."  •  "..H.coachAmount(per,want).." a run"})
            elseif not have[x.id] and n<MOBS and rate then
                n=n+1
                local info=H.mobInfo(x.id)
                add({kind="mob",id=x.id,name=x.name,zone=x.zone,rate=rate,src=x.src,place=H.camp(x.id),deaths=H.deathsTo(x.id),
                    basis=(x.src=="db" and "database" or "your "..plural(info and info.n or 0,"kill")).."  •  "..H.coachAmount(rate,want).."/h"})
            end
        end
    end
    table.sort(rows,function(a,b)
        if a.score~=b.score then return a.score>b.score end
        return tostring(a.id)<tostring(b.id)
    end)
    while #rows>TOP do table.remove(rows) end
    cache={key=key,t=now,rows=rows}
    return rows
end
-- "28g", "42,100 XP" or "24".
function H.coachAmount(v,want)
    if want=="XP" then return H.num(v).." XP" end
    if want=="Item" then return v>=10 and H.num(v) or (("%.1f"):format(v):gsub("%.0$","")) end
    return H.short(v)
end
-- The headline: what you would have after the time you set, or per hour when it is open.
function H.coachTotal(x,minutes)
    if (minutes or 0)>0 then return "~"..H.coachAmount(x.total,x.want),"in "..H.shortTime(minutes*60) end
    return "~"..H.coachAmount(x.rate,x.want),"an hour"
end
-- What you last asked for, with the item picked in Plan.
function H.coachAsk()
    local c=H.db.coach
    return {minutes=c.minutes,want=c.want,item=c.item and c.item.id,goal=c.goal}
end
function H.coachTip(tip,x)
    local minutes=H.db.coach.minutes
    local function line(k,v,r,g,b) tip:AddDoubleLine(k,v,.8,.8,.8,r or 1,g or 1,b or 1) end
    tip:SetText(x.name,1,1,1)
    if x.zone and x.zone~=x.name then tip:AddLine(x.zone,.56,.6,.66) end
    local total,per=H.coachTotal(x,minutes)
    line("You would have",total.." "..per,1,.84,.3)
    line("Rate",H.coachAmount(x.rate,x.want).."/h")
    if x.runs then line("Runs",H.group(x.runs).."  •  "..H.shortTime(x.runLength).." each") end
    local trip=H.travelText(x)
    if trip then line("Distance",trip) end
    if x.goalTime then line("Your amount takes","~"..H.shortTime(x.goalTime)) end
    tip:AddLine(" ")
    tip:AddLine("From "..x.basis,.56,.6,.66,true)
    if x.kind=="mob" then
        local pace,src=H.mobPace(x.id)
        tip:AddLine("At "..H.num(pace).." kills/h: "..H.PACE_FROM[src]..".",.56,.6,.66,true)
    end
    if x.kind=="node" then tip:AddLine("At "..H.num(x.pace).." nodes/h, as you gather them while hunting.",.56,.6,.66,true) end
    if x.src=="db" then tip:AddLine("No drops of yours yet: the real number can differ.",1,.62,.26,true) end
    if (x.deaths or 0)>0 then tip:AddLine("Careful: "..H.deathText(x.deaths)..".",.95,.4,.35,true) end
    if x.far or (x.kind~="dungeon" and not x.place) then tip:AddLine("The trip is unknown: 10 minutes are assumed.",.56,.6,.66,true) end
    if x.spot and x.spot.guess then tip:AddLine("Place estimated from its main mob.",.56,.6,.66,true) end
end
-- Fills New Hunt with a suggestion, with your time as the timer; a loop starts right away.
-- Returns an error text.
function H.coachUse(x)
    local d=H.db
    if x.loop then return H.loopStart(x.loop,x.loop) end
    local c=d.coach
    local minutes,item=c.minutes,nil
    if x.want=="Item" and c.item then
        local name,link=C_Item.GetItemInfo(c.item.id)
        item={id=c.item.id,item=true,name=name or c.item.name or ("Item #"..c.item.id),link=link or c.item.link,goal=math.max(1,c.goal or 1),n=0,bags=false}
    end
    if d.state~="setup" then return "Stop the running hunt first, then use this suggestion." end
    local config=x.want~="Item" and (x.spot and x.spot.config or x.dungeonInfo and x.dungeonInfo.config)
    if config then
        H.loadPreset(config)
        if minutes>0 then d.minutes,d.rule=minutes,"Time" end
    else
        local items,mobs={},{}
        if item then items[1]=item end
        if x.kind~="dungeon" and x.kind~="node" and x.id then mobs[1]={id=x.id,name=x.name,goal=math.max(1,x.kills or 10),n=0} end
        local rule=x.want=="Item" and "Loot" or minutes>0 and "Time" or "All"
        H.loadPreset({mobs=mobs,items=items,mode="Free",goal=d.goal,rule=rule,minutes=minutes,valueGoal=0})
    end
end

---------------------------------------------------------------- Stay or move
-- Compares your last 15 minutes with your other spots on this continent, the trip
-- counted. Shown while a clearly better one exists; said once each time it appears.
local EARLY=1200       -- active seconds before the first comparison
local KNOWN=1800       -- seconds a spot needs before it can be recommended
local BETTER,WORSE=1.25,1.1
local EVERY=30
local HERE=8           -- percent of the map: the spot you are at
local hint,checked,hushed,gen
function H.moveReset() hint,checked,hushed,gen=nil,nil,nil,nil end
-- Hunts after a certain mob or item have their place: no hint while such a goal is open.
local function free()
    local d=H.db
    for _,g in ipairs(d.items) do if g.n<g.goal then return false end end
    return H.mode()=="Free" or #d.mobs==0
end
-- Your best other spot on this continent: {spot, name, zone, rate, gain (rate over the time
-- with the trip taken off), travel}. o: want, known (seconds it needs), time (seconds).
function H.betterSpot(o)
    local map,px,py=H.here()
    if not map then return end
    local T,top=o.time,nil
    for _,spot in ipairs(H.spots()) do
        local away=spot.map~=map or (spot.x-px)^2+(spot.y-py)^2>HERE*HERE
        if away and spot.seconds>=o.known and suits(topMob(spot),o.want) and not (H.isHardcore() and deathsAt(spot)>0) then
            local trip=H.travel(spot.map,spot.x,spot.y)
            local rate=spotRate(spot,o.want)
            local gain=trip and trip<T and rate*(T-trip)/T or 0
            if gain>0 and (not top or gain>top.gain) then
                top={spot=spot,gain=gain,rate=rate,travel=trip,want=o.want,name=(H.spotName(spot)),zone=spot.zone or H.mapName(spot.map)}
            end
        end
    end
    return top
end
local function best()
    local d=H.db
    local s=d.session
    if d.state~="running" or not s or (s.runs and #s.runs>0) then return end
    if H.activeSecs(s)<EARLY or not H.paceReady() or not free() then return end
    local want=d.coach.want=="XP" and not H.maxLevel() and "XP" or "Gold"
    local now=want=="XP" and H.pace("xp") or want=="Gold" and H.valuePace()
    if not now then return end
    local T=math.min(3600,d.deadline and d.deadline-d.elapsed or 3600)
    if T<900 then return end
    local top=H.betterSpot({want=want,known=KNOWN,time=T})
    if not top then return end
    top.now=now
    local ratio=now>0 and top.gain/now or math.huge
    -- Once shown, it stays until the difference is nearly gone, so it never flickers.
    if ratio>=(hint and WORSE or BETTER) then return top end
end
local function rateText(x) return H.coachAmount(x.rate,x.want).."/h" end
function H.moveCheck()
    local d=H.db
    local S=d.settings
    if gen~=H.generation or d.state=="setup" then
        hint,checked,hushed,gen=nil,nil,nil,H.generation
    end
    if d.state=="setup" or (S.moveLine=="Off" and not S.alertMove) then hint=nil return end
    local now=GetTime()
    if checked and now-checked<EVERY then return end
    checked=now
    -- A pause keeps the line as it is: you may be deciding.
    if d.state=="paused" then return end
    local had=hint
    hint=best()
    if hint and not had and S.alertMove and not hushed then
        H.queueAlert("move",("Your spot %s%s made %s, %s. Here: %s in the last 15 minutes.%s"):format(hint.name,
            hint.zone and (" ("..hint.zone..")") or "",rateText(hint),H.travelText(hint),H.coachAmount(hint.now,hint.want).."/h",
            S.moveLine~="Off" and not H.loopShown() and " Click the last line of the tracker for a waypoint." or ""))
    end
    if (had~=nil)~=(hint~=nil) then H.dirty=H.dirty or now end
end
function H.moveHint() return H.db.state~="setup" and not hushed and hint or nil end
function H.moveShown()
    local st=H.db.state
    return H.db.settings.moveLine~="Off" and H.moveHint()~=nil and (st=="running" or st=="paused")
end
-- "→ Jadefire Satyr", "31g/h  •  6m".
function H.moveText()
    local x=H.moveHint()
    if not x then return "","" end
    return "→  "..x.name,rateText(x)..H.U.paint("dim","  •  "..(x.travel<60 and "here" or H.shortTime(x.travel)))
end
function H.moveTip(tip)
    local x=H.moveHint()
    if not x then return end
    local function line(k,v,r,g,b) tip:AddDoubleLine(k,v,.8,.8,.8,r or 1,g or 1,b or 1) end
    tip:SetText("A better spot of yours",1,.76,.3)
    line(x.name,x.zone or "")
    line("There",rateText(x),1,.84,.3)
    line("Here, last 15 minutes",H.coachAmount(x.now,x.want).."/h")
    line("The trip",x.travel<60 and "under a minute" or ("~"..H.shortTime(x.travel)))
    line("From",H.group(x.spot.hunts).." hunt"..(x.spot.hunts==1 and "" or "s").."  •  "..H.duration(x.spot.seconds))
    if x.spot.guess then tip:AddLine("Place estimated from its main mob.",.56,.6,.66,true) end
    tip:AddLine("Click for a waypoint. Right-click to hide it for this hunt. Settings → Tracker turns it off.",.56,.6,.66,true)
end
function H.moveClick(button)
    local x=H.moveHint()
    if not x then return end
    if button=="RightButton" then
        hushed=true
        H.refresh()
    else H.waypoint(x.spot.map,x.spot.x,x.spot.y,x.name) end
end
