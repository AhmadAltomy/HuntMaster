local _,H=...
-- Spot trial: measures the place you are at for 15 active minutes, then says whether it
-- beats your best other spot on this continent, the trip there counted. The hunt goes on.
-- session.trial = {from, coins, xp, loot (what the hunt had when it began), want, and once
-- done: at, rate, verdict ("stay", "move" or "first"), name, there, travel, map, x, y, most}.
-- Also the strip that a farm loop, this and the better spot line share (the tracker's last line).
local LENGTH=900       -- active seconds
local KNOWN=600        -- seconds another spot needs to be compared with
local BETTER=1.1       -- move only for this much more, the trip included
local KEPT=300         -- active seconds the result stays in the tracker
local ONE=.4           -- one item with this share of the value: mostly luck
local function trial()
    local s=H.db.session
    return s and H.db.state~="setup" and s.trial or nil
end
function H.trialOn()
    local t=trial()
    return t~=nil and not t.verdict
end
local function inside()
    local d=H.db
    if d.session and H.currentRun(d.session) then return true end
    if not IsInInstance then return false end
    local v=IsInInstance()
    return not (issecretvalue and issecretvalue(v)) and v and true or false
end
-- Starts a trial in the running hunt, or in a new Free hunt. Returns an error text.
function H.trialStart()
    local d=H.db
    if inside() then return "A spot trial compares places outside: it does not work in dungeons." end
    if H.trialOn() then return "A trial is running. Right-click its line in the tracker to end it." end
    if d.state=="complete" or d.state=="timeout" then return "This hunt is over. Continue it or start a new one to try a spot." end
    if d.state=="setup" then
        H.run("free")
        if d.state~="running" then return "Could not start a hunt." end
    end
    local s=d.session
    H.recapHide()
    local loot={}
    for key,item in pairs(s.loot) do loot[key]=item.n end
    s.trial={from=d.elapsed,coins=s.coins,xp=s.xp,loot=loot,want=d.coach.want=="XP" and not H.maxLevel() and "XP" or "Gold"}
    H.say("Spot trial: hunt here for 15 minutes. Pauses do not count.")
    H.refresh()
end
function H.trialStop()
    local s=H.db.session
    if not s or not s.trial then return end
    -- A result is only hidden: the recap still shows it.
    if s.trial.verdict then s.trial.hidden=true else s.trial=nil end
    H.refresh()
end
-- What the trial made so far: amount, and its most valuable item with that item's share.
local function made(t)
    local s=H.db.session
    if t.want=="XP" then return s.xp-t.xp end
    local lines=H.value(s).lines
    local total,best,key=s.coins-t.coins,0,nil
    for k,item in pairs(s.loot) do
        local line=lines[k]
        local each=line and (line.net or line.price) or 0
        local n=item.n-(t.loot[k] or 0)
        if n>0 then
            total=total+n*each
            -- One piece of it: thirty cloths are no luck.
            if each>best then best,key=each,k end
        end
    end
    return total,key,total>0 and best/total or 0
end
local function clock(t) t=math.max(0,math.ceil(t)) return ("%d:%02d"):format(math.floor(t/60),t%60) end
local function text(v,want) return H.coachAmount(v,want).."/h" end
local function finish(t)
    local d=H.db
    -- The place must be readable to measure trips: wait while it is not.
    if not H.here() then return end
    local total,key,share=made(t)
    t.at,t.rate=d.elapsed,total*3600/math.max(1,d.elapsed-t.from)
    if share and share>=ONE and t.want~="XP" then t.most=d.session.loot[key].link end
    t.loot=nil
    local top=H.betterSpot({want=t.want,known=KNOWN,time=3600})
    if top then
        t.name,t.there,t.gain,t.travel=top.name,top.rate,top.gain,top.travel
        t.zone,t.map,t.x,t.y=top.zone,top.spot.map,top.spot.x,top.spot.y
        t.verdict=top.gain>=t.rate*BETTER and top.gain>0 and "move" or "stay"
    else t.verdict="first" end
    if d.settings.alertTrial then H.queueAlert("trial",H.trialText(t)..(t.most and " Mostly one drop: "..t.most.."." or "")) end
    H.refresh()
end
-- The result as a sentence, for chat and the recap.
function H.trialText(t,short)
    local here=text(t.rate,t.want)
    if t.verdict=="stay" then return ("Stay: %s here, %s at %s with the trip."):format(here,text(t.gain,t.want),t.name) end
    if t.verdict=="move" then return ("Move: %s here, %s at %s with the trip%s."):format(here,text(t.gain,t.want),t.name,short and "" or " ("..(t.travel<60 and "right here" or H.shortTime(t.travel).." away")..")") end
    return ("%s here. You have no other spot on this continent to compare it with yet."):format(here)
end
-- Once a second.
function H.trialTick()
    local t=trial()
    if not t then return end
    if t.verdict then
        if not t.hidden and H.db.elapsed-t.at>=KEPT then t.hidden=true H.soon() end
    elseif H.db.state=="running" and H.db.elapsed-t.from>=LENGTH then finish(t) end
end
local function shown()
    local st=H.db.state
    local t=trial()
    return t and not t.hidden and (st=="running" or st=="paused") and t or nil
end

---------------------------------------------------------------- The strip
-- The loop you walk first, then the trial, else the better spot line.
function H.stripShown() return H.loopShown() or shown()~=nil or H.moveShown() end
-- The trial as one line: "Trial  9:12 left", "24g/h".
function H.trialLine()
    local t=shown()
    if not t then return end
    if not t.verdict then
        local took=H.db.elapsed-t.from
        return "Trial  "..clock(LENGTH-took).." left",took>=60 and text(made(t)*3600/took,t.want) or ""
    end
    return "Trial: "..(t.verdict=="move" and "move to "..t.name or t.verdict=="stay" and "stay here" or "first spot here"),text(t.rate,t.want)
end
-- left, right, color name, whether it is good news (a check mark).
function H.stripText()
    if H.loopShown() then return H.loopText() end
    local t=shown()
    if not t then
        local l,r=H.moveText()
        return l,r,"accent"
    end
    if not t.verdict then
        local l,r=H.trialLine()
        return l,r,"dim"
    end
    local here=text(t.rate,t.want)
    if t.verdict=="move" then return "→  "..t.name,text(t.there,t.want)..H.U.paint("dim","  •  "..(t.travel<60 and "here" or H.shortTime(t.travel))),"accent" end
    if t.verdict=="stay" then return t.rate>=t.gain and "Stay: beats your best spot" or "Stay: as good as your best",here..H.U.paint("dim"," vs "..text(t.gain,t.want)),"good",true end
    return "Trial done: first spot here",here,"good",true
end
function H.trialTip(tip)
    local t=shown()
    if not t then return end
    local function line(k,v,g) tip:AddDoubleLine(k,v,.8,.8,.8,1,g and .84 or 1,g and .3 or 1) end
    local dim={.56,.6,.66}
    if not t.verdict then
        tip:SetText("Spot trial",1,1,1)
        local took=H.db.elapsed-t.from
        line("Measured",clock(took).." of "..clock(LENGTH))
        if took>=60 then line("Here so far",text(made(t)*3600/took,t.want),true) end
        tip:AddLine("After 15 active minutes it is compared with your other spots on this continent, the trip included. Pauses do not count. Right-click ends it.",dim[1],dim[2],dim[3],true)
        return
    end
    tip:SetText(t.verdict=="move" and "Trial: a better spot of yours" or t.verdict=="stay" and "Trial: stay here" or "Trial done",1,1,1)
    line("Here, 15 minutes",text(t.rate,t.want),true)
    if t.name then
        line(t.name,t.zone or "")
        line("There",text(t.there,t.want),true)
        line("The trip",t.travel<60 and "under a minute" or "~"..H.shortTime(t.travel))
        line("There, trip included",text(t.gain,t.want),true)
    else tip:AddLine("You have no other spot on this continent to compare it with yet.",.8,.8,.8,true) end
    if t.most then tip:AddLine("Mostly one drop: "..t.most..". Try again to be sure.",1,.62,.26,true) end
    tip:AddLine((t.verdict=="move" and "Click for a waypoint. " or "").."Right-click hides this.",dim[1],dim[2],dim[3],true)
end
function H.stripTip()
    if H.loopShown() then return H.loopTip end
    if shown() then return H.trialTip end
    if H.moveHint() then return H.moveTip end
end
function H.stripClick(button,owner)
    if H.loopShown() then return H.loopClick(button,owner) end
    local t=shown()
    if not t then return H.moveClick(button) end
    if button=="RightButton" then H.trialStop()
    elseif t.verdict=="move" then H.waypoint(t.map,t.x,t.y,t.name) end
end
