local _,H=...
-- Profit: spending and quest gold from changes in the player's money, net value,
-- the big-drop alert and the value goal.
local function readable(v) return v~=nil and (not issecretvalue or not issecretvalue(v)) end

---------------------------------------------------------------- Spending and quest gold
-- A money change is booked by the window it happens at. The change can land just
-- after the window closes (a flight is paid as the map closes), so a closed window
-- still counts for GRACE seconds. Loot coins come from chat (Gains.lua), never from here.
local GRACE=3
local HIDDEN=2
local gained,hiddenAt,seenAt
local OPENS={MERCHANT_SHOW="merchant",TAXIMAP_OPENED="taxi",QUEST_COMPLETE="quest"}
local CLOSES={MERCHANT_CLOSED="merchant",TAXIMAP_CLOSED="taxi",QUEST_FINISHED="quest"}
local place,placeEnds,last
-- Purchases waiting for their money change; any other drop at a merchant is a repair.
local buys={}
local function here()
    if place and (not placeEnds or GetTime()<=placeEnds) then return place end
end
local function baseline()
    local m=type(GetMoney)=="function" and GetMoney()
    if readable(m) and type(m)=="number" then last=m end
end
local function bought() buys[#buys+1]=GetTime() end
if type(hooksecurefunc)=="function" then
    for _,fn in ipairs({"BuyMerchantItem","BuybackItem"}) do
        if type(_G[fn])=="function" then hooksecurefunc(fn,bought) end
    end
end
H.SPENT={{"repair","Repairs"},{"vendor","Vendor purchases"},{"travel","Flights"}}
function H.spentTotal(s)
    local n=0
    for _,x in pairs(s and s.spent or {}) do n=n+x end
    return n
end
-- Net: the estimate plus quest gold, minus what was spent.
function H.net(s,v)
    return (v or H.value(s)).total+(s.quest or 0)-H.spentTotal(s)
end
-- The value the tracker, the per-hour rate and the value goal use.
function H.shownValue(s,v)
    v=v or H.value(s)
    if H.db.settings.netValue then return H.net(s,v) end
    return v.total
end
local function money()
    local m=type(GetMoney)=="function" and GetMoney()
    if not readable(m) or type(m)~="number" then return end
    local delta=last and m-last or 0
    last=m
    local d=H.db
    local s=d.session
    if delta==0 or not s or d.state=="setup" then return end
    local S,at=d.settings,here()
    if delta<0 then
        if not S.trackSpending then return end
        local kind
        if at=="merchant" then
            while buys[1] and GetTime()-buys[1]>10 do table.remove(buys,1) end
            kind=table.remove(buys,1) and "vendor" or "repair"
        elseif at=="taxi" then kind="travel" end
        if not kind then return end
        s.spent=s.spent or {}
        s.spent[kind]=(s.spent[kind] or 0)-delta
    elseif at=="quest" and S.questGold then
        s.quest=(s.quest or 0)+delta
    elseif not at and (d.state=="running" or d.state=="complete") then
        -- Coins looted while the game kept the chat line secret: the line and this
        -- change arrive in either order, so each waits HIDDEN seconds for the other.
        if hiddenAt and GetTime()-hiddenAt<=HIDDEN then
            hiddenAt=nil
            H.gotCoins(delta)
        elseif seenAt and GetTime()-seenAt<=HIDDEN then seenAt=nil
        else gained={n=delta,t=GetTime()} end
        return
    else return end
    H.dirty=H.dirty or GetTime()
end
-- A secret coin line: book the money change it belongs to.
function H.coinsHidden()
    if gained and GetTime()-gained.t<=HIDDEN then
        local n=gained.n
        gained=nil
        H.gotCoins(n)
    else hiddenAt=GetTime() end
end
-- A readable coin line accounts for one money change itself: the one before it, or the next.
function H.coinsSeen()
    if gained then gained=nil else seenAt=GetTime() end
end
-- Returns true for events only this file handles.
function H.profitEvent(event)
    if event=="PLAYER_MONEY" then money() H.checkSavings() return true end
    if event=="PLAYER_ENTERING_WORLD" then baseline() return end
    if OPENS[event] then
        place,placeEnds=OPENS[event],nil
        if place=="merchant" then buys={} end
    elseif CLOSES[event]==place then placeEnds=GetTime()+GRACE end
    return event=="TAXIMAP_OPENED" or event=="TAXIMAP_CLOSED"
end
H.profitEvents={PLAYER_MONEY=true,PLAYER_ENTERING_WORLD=true}
for e in pairs(OPENS) do H.profitEvents[e]=true end
for e in pairs(CLOSES) do H.profitEvents[e]=true end
H.moneyBaseline=baseline

---------------------------------------------------------------- Big drops
-- One alert per looted item worth at least the set amount each. A price still
-- loading is checked again when the item's details arrive.
local waiting={}
local WAIT=10
function H.checkDrop(key,n)
    local d=H.db
    local S,s=d.settings,d.session
    local item=s and s.loot[key]
    if not S.alertDrop or not item then waiting[key]=nil return end
    local each=H.itemNet(item)
    if not each then
        local w=waiting[key]
        waiting[key]={n=(w and w.n or 0)+n,t=w and w.t or GetTime()}
        return
    end
    -- Earlier stacks that waited for the price count together with this one.
    if waiting[key] then n=n+waiting[key].n waiting[key]=nil end
    if each<=0 or each<(S.dropWarn or 10)*10000 then return end
    s.big=s.big or {}
    table.insert(s.big,{key=key,link=item.link,each=each,n=n})
    H.queueAlert("drop",("Big drop: %s%s, ~%s."):format(item.link or "?",n>1 and ("x"..n) or "",H.short(each*n)))
end
function H.dropRetry()
    for key,w in pairs(waiting) do
        if GetTime()-w.t>WAIT then waiting[key]=nil
        else
            local n=w.n
            waiting[key]=nil
            H.checkDrop(key,n)
        end
    end
end

---------------------------------------------------------------- Value goal
-- "Earn 50g": a goal row in whole gold, counted from the value the tracker shows.
local target={item=true,worth=true,name="Value",label="Value goal"}
function H.valueTarget()
    local d=H.db
    local s=d.session
    if (d.valueGoal or 0)<=0 or not s or d.state=="setup" then return end
    local old=target.hunt==s.id and target.n or nil
    target.hunt,target.goal=s.id,d.valueGoal
    target.n=math.max(0,math.floor(H.shownValue(s)/10000))
    if old and not d.continued then H.bumped(target,old) end
    return target
end
-- Seconds until the value goal at this hunt's average value per active hour.
function H.valueEta(t)
    local d=H.db
    local s=d.session
    local secs=d.elapsed-(s.offset or 0)
    local have=H.shownValue(s)
    if t.n>=t.goal then return 0 end
    if secs<60 or have<=0 then return end
    return (t.goal*10000-have)*secs/have
end

---------------------------------------------------------------- Savings goal
-- "Epic mount: 1000g": the gold on this character against a target, and the hunting hours
-- it still takes at your net per hour over your last saved hunts of 10 minutes or more.
local RECENT,LONG,REARM=10,600,.95
function H.setSavings(name,gold)
    local d=H.db
    gold=math.floor(tonumber(gold) or 0)
    if gold<=0 then d.savings=nil return end
    name=type(name)=="string" and name:gsub("^%s+",""):gsub("%s+$","") or ""
    d.savings={name=name~="" and name or "Savings",goal=gold*10000,set=H.now()}
    local x=H.savings()
    -- Already there: no alert for a goal you set below your gold.
    d.savings.reached=x.have>=x.goal or nil
end
-- Net per hour over the last hunts (nil without one), and how many hunts that is.
function H.savingsRate()
    local net,secs,n=0,0,0
    for _,r in ipairs(H.db.history) do
        local t=(r.seconds or 0)-(r.offset or 0)
        if t>=LONG and r.value then
            net,secs,n=net+H.net(r,r.value),secs+t,n+1
            if n>=RECENT then break end
        end
    end
    if n==0 then return nil,0 end
    return net*3600/secs,n
end
function H.savings()
    local sv=H.db.savings
    if not sv then return end
    local m=type(GetMoney)=="function" and GetMoney()
    local have=readable(m) and type(m)=="number" and m or 0
    local x={name=sv.name,goal=sv.goal,have=have,left=math.max(0,sv.goal-have)}
    x.rate,x.hunts=H.savingsRate()
    if x.left>0 and x.rate and x.rate>0 then x.hours=x.left/x.rate end
    return x
end
-- Once when your gold reaches the goal; again only after it falls below 95% of it.
function H.checkSavings()
    local d=H.db
    local x=d and H.savings()
    if not x then return end
    local sv=d.savings
    if x.have>=x.goal then
        if not sv.reached then
            sv.reached=true
            if d.settings.alertSavings then
                H.queueAlert("savings",("Savings goal reached: %s (%s)."):format(sv.name,H.short(sv.goal)))
            end
        end
    elseif x.have<x.goal*REARM then sv.reached=nil end
    if H.redraw then H.redraw() end
end
