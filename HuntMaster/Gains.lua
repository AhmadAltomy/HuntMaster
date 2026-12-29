local _,H=...
-- Personal gains ledger: items the player loots, the player's own coin share and XP.
local lastXP,lastMax
local function visible(x) return not issecretvalue or not issecretvalue(x) end

-- Global strings become anchored patterns. Positional "%1$s" is accepted.
local function pattern(fmt)
    if type(fmt)~="string" or fmt=="" then return end
    local p=fmt:gsub("%%%d%$","%%")
    p=p:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])","%%%1")
    p=p:gsub("%%%%s","(.-)"):gsub("%%%%d","(%%d+)")
    return "^"..p.."$"
end
H.pattern=pattern
local LOOT,MONEY
local function patterns()
    if LOOT then return end
    -- Multiple-count formats first: the single formats would also match them.
    -- A missing global string is skipped, never ends the list.
    local function list(...)
        local out={}
        for i=1,select("#",...) do out[#out+1]=pattern((select(i,...))) end
        return out
    end
    LOOT=list(LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.",LOOT_ITEM_SELF or "You receive loot: %s.",
        LOOT_ITEM_PUSHED_SELF_MULTIPLE or "You receive item: %sx%d.",LOOT_ITEM_PUSHED_SELF or "You receive item: %s.")
    -- Only the player's own coins: never another member's "X loots Y".
    -- Guild formats first: the plain formats would also match them.
    MONEY=list(YOU_LOOT_MONEY_GUILD,LOOT_MONEY_SPLIT_GUILD,YOU_LOOT_MONEY or "You loot %s",
        LOOT_MONEY_SPLIT or "Your share of the loot is %s.")
end
local function xp(active)
    if not UnitXP then return end
    local n,cap=UnitXP("player"),UnitXPMax("player")
    if not visible(n) or not visible(cap) or not n then return end
    local delta=lastXP and n-lastXP or 0
    -- A level-up wraps the bar: the rest of the old level plus the new progress.
    if delta<0 and lastMax then delta=delta+lastMax end
    lastXP,lastMax=n,cap
    if active and delta>0 then
        H.db.session.xp=H.db.session.xp+delta
        H.note("xp",delta)
        H.runGain("xp",delta)
        H.activity()
        -- A level goal can end the hunt without a kill or loot.
        if H.db.state=="running" and H.db.xpGoal.n>0 then
            H.evaluate()
            H.soon()
        end
    end
end
local function coin(text,fmt)
    if not fmt then return 0 end
    local pat=fmt:gsub("%%d","@"):gsub("([%(%)%.%+%-%*%?%[%]%^%$])","%%%1"):gsub("@","(%%d+)")
    return tonumber(text:match(pat)) or 0
end
local function money(text)
    patterns()
    for _,p in ipairs(MONEY) do
        local share=text:match(p)
        if share then
            return coin(share,GOLD_AMOUNT or "%d Gold")*10000+coin(share,SILVER_AMOUNT or "%d Silver")*100
                +coin(share,COPPER_AMOUNT or "%d Copper")
        end
    end
    return 0
end
local function pickup(text)
    patterns()
    for i,p in ipairs(LOOT) do
        local what,count=text:match(p)
        local link=what and what:match("|Hitem:.-|h.-|h")
        if link then return link,tonumber(count) or 1,i>2 end
    end
end

-- Purchases, mail, trades, bank moves and quest hand-ins push items into bags
-- with the same chat lines as loot. Ignore item lines while any of those windows
-- is open, and briefly after it closes.
local open,closedAt={},0
local STALE,AFTER=300,1
local legacy={MERCHANT_SHOW="merchant",MERCHANT_CLOSED="merchant",MAIL_SHOW="mail",MAIL_CLOSED="mail",
    TRADE_SHOW="trade",TRADE_CLOSED="trade",BANKFRAME_OPENED="bank",BANKFRAME_CLOSED="bank",
    GUILDBANKFRAME_OPENED="guildbank",GUILDBANKFRAME_CLOSED="guildbank",AUCTION_HOUSE_SHOW="auction",
    AUCTION_HOUSE_CLOSED="auction",QUEST_DETAIL="quest",QUEST_FINISHED="quest",QUEST_COMPLETE="quest"}
local closing={MERCHANT_CLOSED=true,MAIL_CLOSED=true,TRADE_CLOSED=true,BANKFRAME_CLOSED=true,
    GUILDBANKFRAME_CLOSED=true,AUCTION_HOUSE_CLOSED=true,QUEST_FINISHED=true}
function H.interaction(event,kind)
    local key=legacy[event] or ("pim"..tostring(kind))
    if closing[event] or event=="PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
        open[key]=nil
        closedAt=GetTime()
    else open[key]=GetTime() end
end
function H.busy()
    if GetTime()-closedAt<AFTER then return true end
    for k,t in pairs(open) do
        if GetTime()-t<STALE then return true end
        open[k]=nil
    end
    return false
end

local lines={}
local function duplicate(line)
    if not line or not visible(line) or line==0 then return false end
    if lines[line] then return true end
    lines[line]=GetTime()
    for k,t in pairs(lines) do if GetTime()-t>30 then lines[k]=nil end end
end
-- When a readable line last confirmed each item, so the loot window never counts it twice.
local seenKeys={}
-- Lines the game kept secret this session, by event (for /hm diag).
H.secretLines={}
function H.gain(event,a,line)
    local d=H.db
    local active=d.state=="running"
    if event=="PLAYER_ENTERING_WORLD" then
        open,closedAt={},0
        xp(false)
        if active or d.state=="paused" then H.bags() if active then H.evaluate() end H.refresh() end
        return
    end
    if event=="PLAYER_XP_UPDATE" then
        if a and a~="player" then return end
        -- The final kill's XP may arrive just after its credit completed the hunt.
        xp(active and d.session or (d.state=="complete" and d.session and H.finalXP and GetTime()<=H.finalXP))
        return
    end
    if event=="BAG_UPDATE_DELAYED" then
        if active and #d.items>0 then H.bags() H.evaluate() H.refresh() end
        return
    end
    if not a then return end
    -- Chases count loot with or without a hunt; everything else needs one.
    local hunting=(active or d.state=="complete") and d.session~=nil
    -- A line the game keeps secret (in boss fights) still says something was looted:
    -- the money change or the loot window fills in (Profit.lua, Ledger.lua).
    if not visible(a) then
        H.secretLines[event]=(H.secretLines[event] or 0)+1
        if event=="CHAT_MSG_LOOT" then H.lootHidden=GetTime()
        elseif event=="CHAT_MSG_MONEY" and hunting then H.coinsHidden() end
        return
    end
    if event=="CHAT_MSG_COMBAT_FACTION_CHANGE" then
        if active and d.session then H.repGain(a) end
        return
    end
    if event=="CHAT_MSG_MONEY" and not hunting then return end
    if duplicate(line) then return end
    if event=="CHAT_MSG_MONEY" then
        local amount=money(a)
        if amount==0 then return end
        H.coinsSeen()
        H.gotCoins(amount)
    else
        if H.busy() then return end
        local link,n,pushed=pickup(a)
        if not link then return end
        local key=H.variant(link)
        if key then seenKeys[key]=GetTime() end
        H.chaseLoot(link,n,pushed)
        if hunting then H.pickedUp(link,n) end
    end
end
-- Your own coins from a loot line, or from a money change when the line was secret.
function H.gotCoins(amount)
    local d=H.db
    local s=d.session
    if not s or amount<=0 then return end
    s.coins=s.coins+amount
    H.attributeCoins(amount)
    H.note("coins",amount)
    H.runGain("coins",amount)
    H.activity()
    H.valueReset()
    H.soon()
end
-- An item you looted, from its chat line or, when the line was secret, the loot window.
function H.pickedUp(link,n,fromWindow)
    local d=H.db
    local s=d.session
    local key,id,suffix=H.variant(link)
    if not s or not key then return end
    if not fromWindow then seenKeys[key]=GetTime() end
    local item=s.loot[key] or {key=key,id=id,suffix=suffix,link=link,n=0}
    item.n=item.n+n
    s.loot[key]=item
    H.attributeItem(key,n)
    H.checkDrop(key,n)
    H.note("loot",n,key)
    H.runGain("loot",n,item)
    H.activity()
    for _,g in ipairs(d.items) do
        if not g.bags and (g.id==id or (g.kind and H.gatherClass(id)==g.kind)) then
            local old=g.n
            g.n=g.n+n
            H.bumped(g,old)
        end
    end
    if d.state=="running" then H.evaluate() end
    H.valueReset()
    H.soon()
end
-- When a readable line last confirmed this item.
function H.lootSeen(key) return seenKeys[key] end

-- Reputation: "Your Timbermaw Hold reputation has increased by 25." Only the start of the
-- line is matched, so a bonus part after it is fine.
local REP
local function prefix(fmt,sign)
    if type(fmt)~="string" then return end
    local out,order,pos={"^"},{},1
    for at,kind,stop in fmt:gmatch("()%%%d*%$?([sd])()") do
        out[#out+1]=(fmt:sub(pos,at-1):gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])","%%%1"))
        out[#out+1]=kind=="s" and "(.-)" or "(%d+)"
        order[#order+1]=kind
        pos=stop
        if #order==2 then break end
    end
    if #order<2 then return end
    if order[2]=="s" then out[#out+1]=(fmt:sub(pos):match("^[^%%%(]*"):gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])","%%%1")) end
    return {p=table.concat(out),name=order[1]=="s" and 1 or 2,sign=sign}
end
function H.repGain(text)
    if not REP then
        REP={}
        for _,x in ipairs({{FACTION_STANDING_INCREASED_BONUS,1},{FACTION_STANDING_INCREASED or "Your %s reputation has increased by %d.",1},
            {FACTION_STANDING_DECREASED or "Your %s reputation has decreased by %d.",-1}}) do
            local p=prefix(x[1],x[2])
            if p then REP[#REP+1]=p end
        end
    end
    local s=H.db.session
    for _,p in ipairs(REP) do
        local a,b=text:match(p.p)
        if a then
            local name,n=a,tonumber(b)
            if p.name==2 then name,n=b,tonumber(a) end
            if not n or name=="" then return end
            s.rep=s.rep or {}
            s.rep[name]=(s.rep[name] or 0)+n*p.sign
            H.activity()
            H.dirty=H.dirty or GetTime()
            return true
        end
    end
end
-- Reputation this hunt, most first: { {name, n, perHour} }.
function H.repList(s)
    local out={}
    local secs=H.activeSecs(s)
    for name,n in pairs(s and s.rep or {}) do
        if n~=0 then out[#out+1]={name=name,n=n,perHour=secs>=60 and n*3600/secs or nil} end
    end
    table.sort(out,function(a,b)
        if math.abs(a.n)~=math.abs(b.n) then return math.abs(a.n)>math.abs(b.n) end
        return a.name<b.name
    end)
    return out
end
-- "Timbermaw Hold +250 (+300/h)" for the first factions, or nil.
function H.repText(s,limit,rates)
    local list=H.repList(s)
    if #list==0 then return end
    local parts={}
    for i=1,math.min(limit or 2,#list) do
        local x=list[i]
        parts[#parts+1]=x.name.." "..(x.n>0 and "+" or "-")..H.group(math.abs(x.n))
            ..(rates and x.perHour and ("  ("..(x.perHour>0 and "+" or "-")..H.group(math.floor(math.abs(x.perHour)+.5)).."/h)") or "")
    end
    if #list>(limit or 2) then parts[#parts+1]="+"..(#list-(limit or 2)).." more" end
    return table.concat(parts,", ")
end
H.gainEvents={CHAT_MSG_LOOT=true,CHAT_MSG_MONEY=true,PLAYER_XP_UPDATE=true,
    PLAYER_ENTERING_WORLD=true,BAG_UPDATE_DELAYED=true,CHAT_MSG_COMBAT_FACTION_CHANGE=true}
H.interactionEvents={PLAYER_INTERACTION_MANAGER_FRAME_SHOW=true,PLAYER_INTERACTION_MANAGER_FRAME_HIDE=true}
for e in pairs(legacy) do H.interactionEvents[e]=true end
H.marketEvents={AUCTION_HOUSE_SHOW=true,AUCTION_HOUSE_CLOSED=true,
    COMMODITY_SEARCH_RESULTS_UPDATED=true,ITEM_SEARCH_RESULTS_UPDATED=true}
