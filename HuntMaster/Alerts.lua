local _,H=...
-- Bag space with a forecast, durability, quiet alerts, auto-start and auto-finish.
-- An alert fires once when its level is crossed, again only after things improve,
-- and never in combat: it waits for the fight to end.
local function readable(v) return v~=nil and (not issecretvalue or not issecretvalue(v)) end
local function yes(fn,...)
    if type(fn)~="function" then return false end
    local v=fn(...)
    return readable(v) and v and true or false
end
local WINDOW=900   -- forecast from the last 15 active minutes
local SOON=1800    -- bags full within 30 minutes: show the marker

---------------------------------------------------------------- Bags and durability
-- Normal bags only: the backpack and the four bag slots, not profession or reagent bags.
function H.bagSpace()
    local C=C_Container
    if not C or not C.GetContainerNumFreeSlots then return end
    local free,total=0,0
    for bag=0,(NUM_BAG_SLOTS or 4) do
        local n,kind=C.GetContainerNumFreeSlots(bag)
        local size=C.GetContainerNumSlots and C.GetContainerNumSlots(bag) or 0
        if readable(n) and readable(kind) and n and (kind or 0)==0 then
            free,total=free+n,total+(readable(size) and size or 0)
        end
    end
    return free,total
end
-- The lowest durability of any equipped item, in percent.
function H.durability()
    if type(GetInventoryItemDurability)~="function" then return end
    local low
    for slot=(INVSLOT_FIRST_EQUIPPED or 1),(INVSLOT_LAST_EQUIPPED or 19) do
        local cur,max=GetInventoryItemDurability(slot)
        if readable(cur) and readable(max) and cur and max and max>0 then
            local p=100*cur/max
            if not low or p<low then low=p end
        end
    end
    return low and math.floor(low)
end
-- Free slots sampled against active time while hunting. Freeing space starts over.
local samples,generation={},nil
local function sample(free)
    local d=H.db
    if d.state~="running" or not free then return end
    if generation~=H.generation then samples,generation={},H.generation end
    local last=samples[#samples]
    if last and free>last.free then samples={} last=nil end
    if not last or free~=last.free then samples[#samples+1]={e=d.elapsed,free=free} end
    while #samples>2 and samples[2].e<d.elapsed-WINDOW do table.remove(samples,1) end
end
-- Seconds until the bags are full at the recent pace, or nil when they are not filling.
function H.bagsFullIn(free)
    local d=H.db
    if not free or d.state=="setup" or generation~=H.generation then return end
    if free<=0 then return 0 end
    local first
    for _,x in ipairs(samples) do if x.e>=d.elapsed-WINDOW then first=x break end end
    if not first or first.free<=free then return end
    local span=d.elapsed-first.e
    if span<120 then return end
    return free*span/(first.free-free)
end
function H.supply()
    local S=H.db.settings
    local free,total=H.bagSpace()
    local out={free=free,total=total,dur=H.durability()}
    out.fullIn=H.bagsFullIn(free)
    out.bagsLow=free and (free<=S.bagWarn or (out.fullIn and out.fullIn<SOON)) or false
    out.durLow=out.dur and out.dur<=S.durWarn or false
    return out
end
local function paint(color,text) return H.U.paint(color,text) end
-- Compact marker beside the clock: only while bags or durability need attention.
function H.supplyMarker(x)
    if not H.db.settings.supplyMarker then return end
    x=x or H.supply()
    local parts={}
    if x.bagsLow then parts[#parts+1]=paint(x.free<=2 and "bad" or "warn","Bags "..x.free) end
    if x.durLow then parts[#parts+1]=paint(x.dur<=10 and "bad" or "warn",x.dur.."%") end
    if #parts>0 then return table.concat(parts," ") end
end
-- Details: one line, only while it matters.
function H.supplyLine(x)
    if not H.db.settings.supplyMarker then return end
    x=x or H.supply()
    if not x.bagsLow and not x.durLow then return end
    local parts={}
    if x.free then
        parts[#parts+1]="Bags "..x.free.." free"..(x.fullIn and x.fullIn>0 and ("  •  full in ~"..H.shortTime(x.fullIn)) or "")
    end
    if x.dur then parts[#parts+1]="durability "..x.dur.."%" end
    local bad=(x.free and x.free<=2) or (x.dur and x.dur<=10)
    return paint(bad and "bad" or "warn",table.concat(parts,"  •  "))
end
function H.supplyTip(tip)
    local x=H.supply()
    tip:SetText("Bags and durability",1,1,1)
    if x.free then
        tip:AddDoubleLine("Free bag slots",x.free.." of "..(x.total or 0),.8,.8,.8,1,1,1)
        tip:AddDoubleLine("Bags full in",x.fullIn and (x.fullIn<=0 and "full" or ("~"..H.shortTime(x.fullIn))) or "not filling",.8,.8,.8,1,1,1)
    end
    if x.dur then tip:AddDoubleLine("Lowest durability",x.dur.."%",.8,.8,.8,1,1,1) end
    tip:AddLine("Profession and reagent bags are not counted. Alerts: Settings → Alerts.",.56,.6,.66,true)
end

---------------------------------------------------------------- Alerts
-- Most severe first. "rearm": how far things must improve before it can fire again.
local RULES={
    {key="bagsFull",kind="bags",level=function() return 0 end,rearm=3},
    {key="bags",kind="bags",level=function(S) return S.bagWarn end,rearm=3},
    {key="durCrit",kind="dur",level=function() return 10 end,rearm=10},
    {key="dur",kind="dur",level=function(S) return S.durWarn end,rearm=10},
}
local fired,queued,seeded={},{},false
H.alertFired=fired
local function message(rule,x)
    if rule.key=="bagsFull" then return "Bags full: new loot stays on the corpse." end
    if rule.key=="bags" then
        return ("Bags: %d free slot%s left%s."):format(x.free,x.free==1 and "" or "s",
            x.fullIn and x.fullIn>0 and (", full in ~"..H.shortTime(x.fullIn)) or "")
    end
    if rule.key=="durCrit" then return ("Durability %d%%: repair now."):format(x.dur) end
    return ("Durability %d%%: repair soon."):format(x.dur)
end
local function show(msg)
    local S=H.db.settings
    H.say(msg)
    if S.alertStyle~="Chat" and PlaySound then
        pcall(PlaySound,SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959)
    end
    if S.alertStyle=="Screen" and RaidNotice_AddMessage and RaidWarningFrame then
        pcall(RaidNotice_AddMessage,RaidWarningFrame,"HuntMaster: "..msg,{r=1,g=.62,b=.26})
    end
end
H.alertShow=show
local function fighting() return yes(InCombatLockdown) or yes(UnitAffectingCombat,"player") end
local function active()
    local d=H.db
    return not d.settings.alertsHunting or d.state~="setup"
end
-- Checks every alert. The first check after login only notes the current state.
function H.checkAlerts()
    local d=H.db
    if not d then return end
    local S=d.settings
    local x=H.supply()
    local quiet=not seeded
    seeded=true
    if not active() then return end
    local done={}
    for _,rule in ipairs(RULES) do
        local v=rule.kind=="bags" and x.free or x.dur
        local on=rule.kind=="bags" and S.alertBags or rule.kind=="dur" and S.alertDurability
        if v and on then
            local level=rule.level(S)
            if v<=level then
                if not fired[rule.key] then
                    fired[rule.key]=true
                    -- The worse alert of a kind covers the milder one.
                    if not quiet and not done[rule.kind] then queued[rule.kind]=message(rule,x) end
                end
                done[rule.kind]=true
            elseif v>=level+rule.rearm then fired[rule.key]=nil end
        end
    end
    if not fighting() then H.flushAlerts() end
end
function H.flushAlerts()
    for _,kind in ipairs({"bags","dur"}) do
        if queued[kind] then
            local msg=queued[kind]
            queued[kind]=nil
            if active() then show(msg) end
        end
    end
    -- Big drops and savings alerts: every one shows, in the order they came.
    for _,kind in ipairs({"drop","savings"}) do
        local list=queued[kind]
        queued[kind]=nil
        for _,msg in ipairs(list or {}) do show(msg) end
    end
    -- A new level: a plain chat line, the game makes the noise.
    local ding=queued.level
    queued.level=nil
    for _,msg in ipairs(ding or {}) do H.say(msg) end
    -- A better spot: a plain chat line, only the latest, and only while it still holds.
    local move=queued.move
    queued.move=nil
    if move and H.moveHint() then H.say(move[#move]) end
    -- The result of a spot trial: a plain chat line, the latest.
    local tried=queued.trial
    queued.trial=nil
    if tried then H.say("Spot trial: "..tried[#tried]) end
    -- A chase drop is rare: always a sound and a message on screen.
    local list=queued.chase
    queued.chase=nil
    for _,msg in ipairs(list or {}) do
        H.say(msg)
        if PlaySound then pcall(PlaySound,SOUNDKIT and (SOUNDKIT.UI_EPICLOOT_TOAST or SOUNDKIT.READY_CHECK) or 8960) end
        if RaidNotice_AddMessage and RaidWarningFrame then
            pcall(RaidNotice_AddMessage,RaidWarningFrame,"HuntMaster: "..msg,{r=.4,g=.85,b=.45})
        end
    end
end
-- Event alerts (big drops) queue like the others and show once combat ends.
function H.queueAlert(kind,msg)
    queued[kind]=queued[kind] or {}
    table.insert(queued[kind],msg)
    if not fighting() then H.flushAlerts() end
end
function H.alertEvent(event)
    if event=="PLAYER_REGEN_ENABLED" then H.flushAlerts() return end
    if event=="BAG_UPDATE_DELAYED" then sample((H.bagSpace())) end
    H.checkAlerts()
end
H.alertEvents={BAG_UPDATE_DELAYED=true,UPDATE_INVENTORY_DURABILITY=true,PLAYER_REGEN_ENABLED=true,PLAYER_ENTERING_WORLD=true}

---------------------------------------------------------------- Auto-start and auto-finish
local COOLDOWN=120 -- no auto-start for 2 minutes after a manual Stop
-- Starts a hunt for the first kill or gather outside town. Returns true when it did.
function H.autoStart(trigger)
    local d=H.db
    local S=d.settings
    trigger=trigger or "Kill"
    if d.state~="setup" or not (S.autoStart==trigger or S.autoStart=="Both") then return end
    if H.stoppedAt and GetTime()-H.stoppedAt<COOLDOWN then return end
    if yes(IsResting) or yes(UnitIsDeadOrGhost,"player") or yes(UnitOnTaxi,"player") then return end
    if not S.autoDungeons and yes(IsInInstance) then return end
    local cmd=S.autoStartAs=="Setup" and "start" or "free"
    local err=H.action(cmd)
    if err and cmd=="start" then
        cmd="free"
        err=H.action(cmd)
    end
    if err or d.state~="running" then return end
    if H.setup then H.setup:Hide() end
    d.hidden=nil
    H.refresh()
    H.say((cmd=="free" and "Free hunt" or "Hunt").." started on your first "..(trigger=="Gather" and "gather" or "kill")..". /hm stop saves and ends it.")
    return true
end
-- Saves and stops a hunt that stays auto-paused for the set minutes. Checked every second.
function H.autoFinish()
    local d=H.db
    local S=d.settings
    if d.state=="paused" and d.auto then
        H.autoSince=H.autoSince or GetTime()
        local limit=(S.autoFinish or 0)*60
        if limit>0 and GetTime()-H.autoSince>=limit then
            local why=d.auto
            H.autoSince=nil
            local before=d.history[1]
            H.action("stop")
            H.stoppedAt=nil
            if H.setup then H.setup:Hide() end
            H.refresh()
            H.say(("Hunt saved after %d minutes paused (%s)."):format(S.autoFinish,why))
            if d.history[1]~=before then H.recap(d.history[1]) end
        end
    else H.autoSince=nil end
end
