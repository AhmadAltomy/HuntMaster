local addon,H=...
local f=CreateFrame("Frame")
local touched,dead,xp,deniedTap,probed={},{},{},{},{}
local tick,cleanup=0,0
local function readable(v)
    return not issecretvalue or not issecretvalue(v)
end
local function mine(guid)
    local player,pet=UnitGUID("player"),UnitGUID("pet")
    return guid and readable(guid) and ((readable(player) and guid==player) or (readable(pet) and guid==pet))
end
-- Listed mobs always count; others go into the kill ledger unless ignored.
local function eligible(g)
    local id=H.id(g)
    return id and (H.find(id) or H.countable(id)) and id
end
local function nameOf(g)
    local id=H.id(g)
    if not id then return end
    local m=H.find(id)
    return m and m.name or H.db.names[id]
end
local function count(g)
    if H.credit(g) then H.soon() end
end
-- Shared kills require a witnessed death, personal participation and a
-- matching named XP award. A party death on its own is insufficient.
local function match()
    for g,t in pairs(dead) do
        local name=eligible(g) and nameOf(g)
        if name and xp[name] and math.abs(xp[name]-t)<1.5 then
            local unique=true
            local id=H.id(g)
            for _,other in ipairs(H.db.mobs) do
                if other.id~=id and other.name==name then unique=false end
            end
            if unique then
                dead[g],xp[name]=nil,nil
                count(g)
            end
        end
    end
end
-- Health changes come many times a second: threat is read at most every PROBE seconds
-- per mob, while a death is always seen.
local PROBE=.25
local function observe(unit,health)
    local g=UnitGUID(unit)
    if not eligible(g) or H.seen[g] then return end
    local denied=UnitIsTapDenied(unit)
    if not readable(denied) or denied then
        deniedTap[g]=GetTime()
        touched[g]=nil
        return
    end
    local died=UnitIsDead(unit)
    if not readable(died) then return end
    if died then
        if touched[g] then dead[g]=dead[g] or GetTime() match() end
        return
    end
    if health then
        local t=probed[g]
        if t and GetTime()-t<PROBE then return end
        probed[g]=GetTime()
    end
    for _,who in ipairs({"player","pet"}) do
        local _,_,_,_,v=UnitDetailedThreatSituation(who,unit)
        if readable(v) and v and v>0 then touched[g]=GetTime() end
    end
end
local function clear()
    touched,dead,xp={},{},{}
end
local generation
local function sync()
    if generation~=H.generation or not H.tracking() then
        clear()
        generation=H.generation
    end
end
-- Events that only change auto-pause conditions.
local AUTO={PLAYER_UPDATE_RESTING=true,PLAYER_CONTROL_LOST=true,PLAYER_CONTROL_GAINED=true,
    PLAYER_DEAD=true,PLAYER_ALIVE=true,PLAYER_UNGHOST=true}
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent",function(self,event,a,b,...)
    if event=="ADDON_LOADED" then
        if a~=addon then return end
        self:UnregisterEvent(event)
        HuntMasterDB=HuntMasterDB or {}
        H.init(H.copy(HuntMasterDB))
        HuntMasterDB=H.db
        HuntMasterShared=H.initShared(HuntMasterShared)
        if H.repairs then H.repairShared(H.repairs) H.repairs=nil end
        H.seedShared()
        H.priceShared()
        H.pruneQuotes()
        H.moneyBaseline()
        H.resetRates()
        H.ui()
        H.loopInit()
        for _,events in ipairs({H.gainEvents,H.marketEvents,H.interactionEvents,H.profitEvents,AUTO}) do
            for e in pairs(events) do pcall(self.RegisterEvent,self,e) end
        end
        for _,e in ipairs({"PLAYER_TARGET_CHANGED","PARTY_KILL","UNIT_HEALTH","UNIT_THREAT_LIST_UPDATE","CHAT_MSG_COMBAT_XP_GAIN",
            "UPDATE_MOUSEOVER_UNIT","NAME_PLATE_UNIT_ADDED","LOOT_READY","LOOT_CLOSED","PLAYER_REGEN_DISABLED",
            "GET_ITEM_INFO_RECEIVED","UPDATE_INVENTORY_DURABILITY","PLAYER_REGEN_ENABLED",
            "ENCOUNTER_END","ZONE_CHANGED_NEW_AREA","QUEST_TURNED_IN","PLAYER_LEVEL_UP","CHAT_MSG_SYSTEM","LOOT_SLOT_CLEARED"}) do
            if not pcall(self.RegisterEvent,self,e) then print("HuntMaster unavailable event",e) end
        end
        -- The player's own casts only: gathering has a cast bar (Ledger.lua).
        for _,e in ipairs({"UNIT_SPELLCAST_START","UNIT_SPELLCAST_SUCCEEDED","UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_INTERRUPTED","UNIT_SPELLCAST_STOP"}) do
            if self.RegisterUnitEvent then pcall(self.RegisterUnitEvent,self,e,"player") else pcall(self.RegisterEvent,self,e) end
        end
        return
    end
    -- Dungeon runs (Runs.lua) and the loot window's emptied slots.
    if event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" then
        H.runCheck()
        if event=="ZONE_CHANGED_NEW_AREA" then return end
    end
    if event=="ENCOUNTER_END" then H.encounterEnd(a,b,...) return end
    if event=="QUEST_TURNED_IN" then H.questTurnedIn(b) return end
    if event=="PLAYER_LEVEL_UP" then H.levelUp(a) return end
    if event:sub(1,15)=="UNIT_SPELLCAST_" then H.spellcast(event,a,b) return end
    if event=="PARTY_KILL" then H.corpseAt(b) end
    if event=="PLAYER_REGEN_DISABLED" then H.fightStart() end
    if event=="PLAYER_REGEN_ENABLED" then H.fightEnd() H.mapAfterCombat() H.recapAfterCombat() end
    if event=="CHAT_MSG_SYSTEM" then H.runSystem(a) return end
    if event=="LOOT_SLOT_CLEARED" then H.lootSlotCleared(a) return end
    if H.interactionEvents[event] then H.interaction(event,a) end
    if H.profitEvents[event] and H.profitEvent(event) then return end
    if H.alertEvents[event] then
        H.alertEvent(event)
        if event=="UPDATE_INVENTORY_DURABILITY" or event=="PLAYER_REGEN_ENABLED" then return end
    end
    if event=="LOOT_READY" then H.lootReady() return end
    if event=="LOOT_CLOSED" then H.lootClosed() return end
    if event=="GET_ITEM_INFO_RECEIVED" then H.itemInfo() return end
    if event=="PLAYER_DEAD" and H.died() then return end
    if AUTO[event] then if H.db.state~="setup" then H.autoCheck() end return end
    if event=="PLAYER_REGEN_DISABLED" then if H.db.state=="running" or H.waking() then H.activity() end return end
    if H.gainEvents[event] then H.gain(event,a,select(9,...)) return end
    if H.marketEvents[event] then H.marketEvent(event,a) return end
    if H.interactionEvents[event] then return end
    if event=="PLAYER_TARGET_CHANGED" then H.target() a="target" end
    if event=="UPDATE_MOUSEOVER_UNIT" then a="mouseover" end
    if (event=="PLAYER_TARGET_CHANGED" or event=="UPDATE_MOUSEOVER_UNIT" or event=="NAME_PLATE_UNIT_ADDED") and readable(a) and a then
        H.see(a)
        if event~="UPDATE_MOUSEOVER_UNIT" then H.runCopy(UnitGUID(a)) end
    end
    -- Auto-start: the first personal kill outside town starts a hunt and counts.
    if event=="PARTY_KILL" and H.db.state=="setup" and mine(a) and eligible(b) and H.autoStart("Kill") then
        sync()
        count(b)
        return
    end
    sync()
    if not H.tracking() then
        -- The XP line of the final kill can arrive just after the hunt completed.
        if event=="CHAT_MSG_COMBAT_XP_GAIN" then H.xpMessage(a) end
        return
    end
    if event=="PARTY_KILL" then
        H.runKill(b)
        if H.debug then print("HuntMaster",event,H.id(b) or (readable(b) and "unknown" or "secret"),mine(a) and "personal" or "other") end
        if not eligible(b) or deniedTap[b] then return end
        if mine(a) then count(b)
        elseif touched[b] then dead[b]=GetTime() match() end
    elseif event=="CHAT_MSG_COMBAT_XP_GAIN" then
        local name=H.xpMessage(a)
        if name then
            xp[name]=GetTime()
            match()
        end
    elseif event~="UPDATE_MOUSEOVER_UNIT" and readable(a) and a and (a=="target" or a:match("^nameplate%d+$")) then
        observe(a,event=="UNIT_HEALTH")
    end
end)
f:SetScript("OnUpdate",function(_,dt)
    local d=H.db
    if not d then return end
    H.pollScan()
    H.dbStep(dt)
    H.loopStep()
    H.flush()
    if H.dirty and GetTime()-H.dirty>=.5 then H.dirty=nil H.refresh() end
    tick=tick+dt
    -- Once a second, also while paused or finished: auto-pause and live numbers.
    if tick>=1 then
        tick=0
        -- Before the tracker's numbers, which show it.
        H.loopTick()
        if d.state~="setup" then
            H.autoCheck()
            H.autoFinish()
            H.timer()
        end
        H.runCheck()
        H.levelTick()
        H.lootFallback()
        H.checkAlerts()
        H.foeTick()
        H.moveCheck()
        H.trialTick()
        H.miniTick()
        H.placeHunts()
        H.mapTick()
    end
    if d.state~="running" then
        if not H.tracking() and (next(touched) or next(dead) or next(xp)) then clear() end
        return
    end
    H.advance(dt)
    cleanup=cleanup+dt
    if cleanup>=5 then
        cleanup=0
        local now=GetTime()
        for _,set in ipairs({touched,dead,xp,H.seen,deniedTap,probed}) do
            for k,t in pairs(set) do
                if now-t>((set==dead or set==xp) and 2 or 120) then set[k]=nil end
            end
        end
    end
end)
