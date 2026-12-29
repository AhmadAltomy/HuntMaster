-- Feature simulation (2.0 onward): saved-game fixtures, gains, completion rules, timers,
-- pricing boundaries, Auction House scans, history and records.
local now,server=1000,1765000000
function GetTime() return now end
function GetServerTime() return server end
local function wait(dt) now,server=now+dt,server+dt end
date=os.date
unpack=unpack or table.unpack
local units={player="Player-1-2",pet="Pet-1-2"}
function UnitGUID(u) return units[u] end
function UnitName() return "Brute" end
function UnitCanAttack() return true end
function UnitIsTapDenied() return false end
function UnitIsDead() return false end
function UnitDetailedThreatSituation() return nil,nil,nil,nil,100 end
function UnitFactionGroup() return "Horde" end
function GetNormalizedRealmName() return "Realm" end
local xpNow,xpMax=0,1000
function UnitXP() return xpNow end
function UnitXPMax() return xpMax end
StaticPopupDialogs,SlashCmdList,UISpecialFrames={},{},{}
function hooksecurefunc() end
NUM_BAG_SLOTS=4

-- enUS global strings, as the client defines them.
LOOT_ITEM_SELF="You receive loot: %s."
LOOT_ITEM_SELF_MULTIPLE="You receive loot: %sx%d."
LOOT_ITEM_PUSHED_SELF="You receive item: %s."
LOOT_ITEM_PUSHED_SELF_MULTIPLE="You receive item: %sx%d."
YOU_LOOT_MONEY="You loot %s"
LOOT_MONEY_SPLIT="Your share of the loot is %s."
YOU_LOOT_MONEY_GUILD="You loot %s (%s deposited to guild bank)"
GOLD_AMOUNT,SILVER_AMOUNT,COPPER_AMOUNT="%d Gold","%d Silver","%d Copper"

-- Items: name, vendor price, bind type, stack size, quality (default 1; 0 is gray).
local items={
    [4306]={"Silk Cloth",150,0,200},
    [2589]={"Linen Cloth",13,0,200},
    [9999]={"Soulbound Ring",500,1,1},
    [7777]={"Unsellable Trinket",0,0,1},
    [1234]={"Sword",1000,2,1},
    [3300]={"Broken Fang",25,0,20,0},
    [5000]={"Fine Gem",150000,0,20},
    [5001]={"Rare Pelt",200000,0,20},
}
local bags={}
C_Item={
    GetItemInfo=function(x)
        local id=tonumber(x) or tonumber(tostring(x):match("item:(%d+)"))
        local i=items[id]
        if not i then return end
        return i[1],nil,i[5] or 1,10,1,"","",i[4],"",0,i[2],0,0,i[3]
    end,
    GetItemCount=function(id) return bags[id] or 0 end,
    GetItemMaxStackSizeByID=function(id) return items[id] and items[id][4] end,
    RequestLoadItemDataByID=function() end,
}
local function link(id,suffix)
    return ("|cffffffff|Hitem:%d::::::%s::60:::::::|h[%s]|h|r"):format(id,suffix and tostring(suffix) or "",items[id][1])
end

-- Auction House API double.
Enum={AuctionHouseSortOrder={Price=0,Name=1,Level=2,Bid=3,Buyout=4},ItemCommodityStatus={Commodity=2}}
local ah={ready=true,sent={},rows={}}
C_AuctionHouse={
    IsThrottledMessageSystemReady=function() return ah.ready end,
    MakeItemKey=function(id,lvl,suffix) return {itemID=id,itemLevel=lvl or 0,itemSuffix=suffix or 0} end,
    SendSearchQuery=function(key,sorts) table.insert(ah.sent,{key=key,sorts=sorts}) end,
    HasFullCommoditySearchResults=function() return true end,
    HasFullItemSearchResults=function() return true end,
    GetNumCommoditySearchResults=function(id) return #(ah.rows[id] or {}) end,
    GetNumItemSearchResults=function(key) return #(ah.rows[key.itemID] or {}) end,
    GetCommoditySearchResultInfo=function(id,i) return ah.rows[id][i] end,
    GetItemSearchResultInfo=function(key,i) return ah.rows[key.itemID][i] end,
}

local frame
local methods={}
local function make() return setmetatable({scripts={},x=0},{__index=methods}) end
function CreateFrame(_,name)
    local w=make()
    frame=frame or w
    if name then _G[name]=w end
    return w
end
methods.CreateFontString=make
methods.CreateTexture=make
function methods:SetScript(k,v) self.scripts[k]=v end
function methods:SetPoint(_,x,_,_,oy) self.x=x if type(oy)=="number" then self.oy=oy end end
function methods:SetSize(w,h) self.h=h end
function methods:GetPoint() return nil,nil,nil,self.x end
function methods:SetText(v) self.text=v end
function methods:GetText() return self.text end
function methods:GetFrameLevel() return 1 end
function methods:GetWidth() return 150 end
methods.GetHeight=methods.GetWidth
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:SetShown(v) self.shown=v end
function methods:IsShown() return self.shown end
function methods:SetEnabled(v) self.disabled=not v end
function methods:IsEnabled() return not self.disabled end
function methods:GetNumber() return tonumber(self.text) end
-- Unknown CamelCase methods are no-ops; unset lowercase fields stay nil as in the client.
setmetatable(methods,{__index=function(_,k) if type(k)=="string" and k:match("^%u") then return function() end end end})
Minimap,UIParent=make(),make()

local printed={}
print=function(...) printed[#printed+1]=table.concat({...}," ") end
local function said(text)
    for _,p in ipairs(printed) do if p:find(text,1,true) then return true end end
end

local H,d
-- Load order comes from the TOC, as in the client.
local files={}
for line in io.lines("HuntMaster/HuntMaster.toc") do
    local name=line:match("^([%w_]+)%.lua%s*$")
    if name then files[#files+1]=name end
end
-- Boot the addon as the client does on login or reload: fresh code, the saved table.
local function boot(saved)
    HuntMasterDB=saved
    frame=nil
    H={}
    for _,file in ipairs(files) do assert(loadfile("HuntMaster/"..file..".lua"))("HuntMaster",H) end
    frame.scripts.OnEvent(frame,"ADDON_LOADED","HuntMaster")
    d=H.db
    assert(HuntMasterDB==d)
    return H
end
-- SavedVariables keep data, never shared references.
local function reload() return boot(H.copy(HuntMasterDB)) end
-- Each event is its own frame: redraws asked for during it happen before the next one.
local function event(...) frame.scripts.OnEvent(frame,...) if H.flush then H.flush() end end
local function tick(dt) wait(dt) frame.scripts.OnUpdate(frame,dt) end
local line=0
local function chat(ev,text) line=line+1 event(ev,text,"","","","","","","","","",line) end
local function loot(id,n,suffix,pushed)
    local verb=pushed and "item" or "loot"
    chat("CHAT_MSG_LOOT",("You receive %s: %s%s."):format(verb,link(id,suffix),n>1 and ("x"..n) or ""))
end
local function guid(i) return "Creature-0-1-2-3-2715-"..i end
local victim=0
local function kill() victim=victim+1 event("PARTY_KILL",units.player,guid(victim)) end
local function mob(goal) return {id="2715",name="Dustbelcher Brute",goal=goal,n=0} end
local function item(id,goal,bags) return {id=id,item=true,name=items[id][1],goal=goal,n=0,bags=bags or false} end
local function fresh(t)
    boot({})
    for k,v in pairs(t) do d[k]=v end
end
local function pass(msg) io.write("PASS: ",msg,"\n") end

---------------------------------------------------------------- 2. Saved hunts
-- Shape of a real 1.1.0 save from the installed client.
local legacy={
    mobs={{id="2715",name="Dustbelcher Brute",goal=500,n=2},{id="2831",name="Giant Buzzard",goal=200,n=1}},
    elapsed=305.8,y=14.9,x=13.4,goal=100,lock=false,mute=true,mode="Individual",expanded=true,state="paused",
}
boot({})
boot(H.copy(legacy))
assert(d.version==14 and d.state=="paused" and d.mobs[1].n==2 and d.mobs[2].id=="2831")
assert(d.elapsed==305.8 and d.x==13.4 and d.y==14.9 and d.settings.lock==false and d.settings.sound==false and d.expanded)
assert(d.lock==nil and d.mute==nil and d.noGold==nil and d.scale==nil and d.settings.showGold and d.settings.scale==100)
local id=d.session.id
assert(d.session.partial and d.session.offset==305.8 and d.rule=="All" and d.minutes==0)
reload()
reload()
assert(d.session.id==id and d.serial==1 and #d.history==0 and d.mobs[1].n==2)
-- The old table is only replaced once the migrated copy is complete.
assert(legacy.version==nil and legacy.session==nil)
for _,state in ipairs({"running","complete","setup"}) do
    local old=H.copy(legacy)
    old.state=state
    boot(old)
    if state=="setup" then assert(d.state=="setup" and not d.session)
    else assert(d.state==(state=="running" and "paused" or "complete") and d.session.partial) end
    reload()
    assert(#d.history==0)
end
local old=H.copy(legacy)
old.state,old.continued="running",true
boot(old)
assert(d.state=="paused" and d.continued and H.mode()=="Free")
H.action("resume")
tick(60)
kill()
H.action("stop")
assert(#d.history==1 and d.history[1].partial and next(d.records)==nil and d.history[1].kills==4)
pass("1.1.0 setup, paused, running, continued and completed saves migrate and reload twice")

---------------------------------------------------------------- 3. Gains
-- 30 cloth in bags, loot 70, use 40: 70 newly collected, 60 in bags, 70 valued.
bags={[4306]=30}
fresh({mobs={mob(5)},items={item(4306,100,true)},rule="All"})
H.action("start")
assert(d.items[1].n==30 and d.state=="running")
loot(4306,70)
bags[4306]=100
event("BAG_UPDATE_DELAYED")
assert(d.items[1].n==100 and d.state=="running","an unmet kill goal keeps the hunt going")
bags[4306]=60
event("BAG_UPDATE_DELAYED")
assert(d.items[1].n==60,"using 40 reopens the inventory goal at 60/100")
assert(d.session.loot["4306:0"].n==70)
local v=H.value(d.session,true)
assert(v.total==70*150 and v.vendor==70*150 and v.auction==0)
-- Newly collected mode keeps what was looted even after it is used.
H.action("stop")
bags={[4306]=30}
d.items[1].bags=false
H.action("start")
assert(d.items[1].n==0)
loot(4306,70)
bags[4306]=60
event("BAG_UPDATE_DELAYED")
assert(d.items[1].n==70)
-- Only the player's own loot and coin share.
local before=d.session.coins
chat("CHAT_MSG_LOOT","Bob receives loot: "..link(2589).."x5.")
chat("CHAT_MSG_MONEY","Bob loots 5 Silver.")
assert(not d.session.loot["2589:0"] and d.session.coins==before)
chat("CHAT_MSG_MONEY","You loot 1 Gold, 2 Silver, 3 Copper")
chat("CHAT_MSG_MONEY","Your share of the loot is 50 Copper.")
chat("CHAT_MSG_MONEY","You loot 4 Silver (1 Copper deposited to guild bank)")
assert(d.session.coins==before+10203+50+400)
-- One pickup is one gain, even if the chat line is delivered twice.
event("CHAT_MSG_LOOT","You receive loot: "..link(2589)..".","","","","","","","","","",777)
event("CHAT_MSG_LOOT","You receive loot: "..link(2589)..".","","","","","","","","","",777)
assert(d.session.loot["2589:0"].n==1)
-- Purchases, mail and trades are not loot.
event("PLAYER_INTERACTION_MANAGER_FRAME_SHOW",5)
loot(2589,3,nil,true)
event("PLAYER_INTERACTION_MANAGER_FRAME_HIDE",5)
loot(2589,3,nil,true)
assert(d.session.loot["2589:0"].n==1,"items right after closing a vendor are not loot")
wait(2)
event("MAIL_SHOW")
loot(2589,3,nil,true)
event("MAIL_CLOSED")
event("TRADE_SHOW")
wait(2)
loot(2589,3,nil,true)
event("TRADE_CLOSED")
wait(2)
assert(d.session.loot["2589:0"].n==1)
loot(2589,2,nil,true)
assert(d.session.loot["2589:0"].n==3,"pushed loot such as gathering still counts")
-- Pause ignores gains; resume re-reads bags.
H.action("pause")
loot(2589,9)
chat("CHAT_MSG_MONEY","You loot 9 Gold")
xpNow=500 event("PLAYER_XP_UPDATE","player")
assert(d.session.loot["2589:0"].n==3 and d.session.xp==0)
H.action("resume")
xpNow=700 event("PLAYER_XP_UPDATE","player")
assert(d.session.xp==200)
-- XP across a level change: the rest of the old level plus the new progress.
xpNow=900 event("PLAYER_XP_UPDATE","player")
xpNow,xpMax=150,1200 event("PLAYER_XP_UPDATE","player")
assert(d.session.xp==200+200+250)
-- Delayed item details: priced once loaded, never a second pickup.
items[5555]=nil
chat("CHAT_MSG_LOOT","You receive loot: |cffffffff|Hitem:5555::::::::60:::::::|h[Mystery]|h|r.")
v=H.value(d.session,true)
assert(v.lines["5555:0"].source=="Loading" and v.missing>=1)
items[5555]={"Mystery",20,0,20}
v=H.value(d.session,true)
assert(v.lines["5555:0"].source=="Vendor" and d.session.loot["5555:0"].n==1)
pass("ledger: newly collected vs inventory, own coins only, duplicates, purchases, pause, XP level-up, delayed details")

---------------------------------------------------------------- 3. Goals and rules
local function rule(name,opts)
    fresh({mobs=opts.mobs or {},items=opts.items or {},rule=name,minutes=opts.minutes or 0,mode=opts.mode or "Individual"})
    return H.action("start")
end
bags={}
assert(rule("Kills",{items={item(4306,5)}})=="Set a fixed kill goal.")
assert(rule("Kills",{mobs={mob(5)},mode="Free"})=="Set a fixed kill goal.")
assert(rule("Loot",{mobs={mob(5)}})=="Add an item goal.")
assert(rule("Time",{mobs={mob(5)}})=="Enter a time limit in minutes.")
assert(rule("All",{})=="Add a target, item or timer, or choose Free.")
assert(rule("All",{mode="Free"})==nil and d.state=="running","a Free hunt needs no goals")
assert(rule("Loot",{items={item(4306,5)}})==nil and d.state=="running","loot-only hunt without a mob")
assert(rule("Time",{minutes=1})==nil and d.state=="running","timed hunt without a mob")
-- All: every kill and item target.
rule("All",{mobs={mob(2)},items={item(4306,3)}})
kill() kill()
assert(d.state=="running")
loot(4306,3)
assert(d.state=="complete")
-- Any: the first individual target.
rule("Any",{mobs={mob(2)},items={item(4306,3)}})
loot(4306,3)
assert(d.state=="complete")
-- Kills only: item targets do not matter.
rule("Kills",{mobs={mob(2)},items={item(4306,3)}})
loot(4306,3)
assert(d.state=="running")
kill() kill()
assert(d.state=="complete")
-- Loot only: kill targets do not matter.
rule("Loot",{mobs={mob(1)},items={item(4306,3)}})
kill()
assert(d.state=="running")
loot(4306,3)
assert(d.state=="complete")
-- Time limit: ends as a completed hunt after the active duration, paused time excluded.
rule("Time",{mobs={mob(1)},minutes=1})
kill()
assert(d.state=="running")
tick(30)
H.action("pause")
tick(600)
H.action("resume")
tick(31)
assert(d.state=="complete" and d.elapsed==60)
H.action("stop")
assert(d.history[1].outcome=="Complete" and d.history[1].seconds==60)
pass("all five completion rules, empty-category rejection, loot-only and timed hunts")

---------------------------------------------------------------- 3. Timer
rule("All",{mobs={mob(3)},items={item(4306,10)},minutes=1})
kill()
loot(4306,4)
tick(61)
assert(d.state=="timeout" and d.elapsed==60,"tracking stops at the deadline")
wait(5)
kill()
loot(4306,2)
assert(d.mobs[1].n==1 and d.session.loot["4306:0"].n==4,"no gains after the timer")
H.action("extend")
assert(d.state=="running" and d.deadline==960)
tick(901)
assert(d.state=="timeout")
H.action("continue")
assert(d.state=="running" and d.deadline==nil and d.mobs[1].n==1 and d.items[1].n==4,"same goals and progress")
H.action("stop")
assert(d.history[1].outcome=="Stopped")
rule("All",{mobs={mob(3)},minutes=1})
tick(61)
H.action("stop")
assert(d.history[1].outcome=="Incomplete" and d.history[1].left==1,"Finish marks unfinished goals")
-- A completed goal outranks a simultaneous timeout.
rule("All",{mobs={mob(2)},minutes=1})
kill()
tick(61)
assert(d.state=="timeout")
wait(1)
kill()
assert(d.state=="complete","a kill within the grace window completes the goal")
rule("All",{mobs={mob(2)},minutes=1})
kill()
tick(61)
wait(3)
kill()
assert(d.state=="timeout" and d.mobs[1].n==1)
rule("All",{mobs={mob(1)},minutes=1})
tick(59.5)
kill()
tick(1)
assert(d.state=="complete")
pass("timeout, extend, continue without timer, finish incomplete, goal beats simultaneous timeout")

---------------------------------------------------------------- 3. Final looting
rule("Kills",{mobs={mob(2)},items={item(4306,99)}})
kill()
tick(1800)
xpNow,xpMax=0,1000 event("PLAYER_XP_UPDATE","player")
xpNow=100 event("PLAYER_XP_UPDATE","player")
kill()
assert(d.state=="complete")
xpNow=150 event("PLAYER_XP_UPDATE","player") -- final kill's XP arrives after its credit
local frozen=d.elapsed
tick(120)
kill()
loot(4306,6)
chat("CHAT_MSG_MONEY","You loot 3 Silver")
wait(1)
loot(9999,1)
xpNow=400 event("PLAYER_XP_UPDATE","player")
assert(d.elapsed==frozen and d.mobs[1].n==2,"active time and kills are frozen")
assert(d.session.loot["4306:0"].n==6 and d.session.coins==300 and d.session.loot["9999:0"].n==1,"looting continues")
assert(d.session.xp==150,"only the final kill's XP joins after completion")
-- Reload while the summary is open restores it.
reload()
assert(d.state=="complete" and d.session.loot["4306:0"].n==6 and HuntMasterTracker.shown)
loot(4306,1)
assert(d.session.loot["4306:0"].n==7)
local sid=d.session.id
H.action("stop")
H.action("stop")
assert(#d.history>0 and d.history[1].id==sid and (d.history[2]==nil or d.history[2].id~=sid))
assert(d.history[1].value.total==300+7*150+500)
pass("final looting freezes time and kills, keeps loot, survives reload, Finish saves once")

---------------------------------------------------------------- 5. Continue Farming / Hunt Again
fresh({mobs={mob(500)},rule="All"})
H.action("start")
for _=1,500 do kill() end
tick(0) d.elapsed=3600
H.evaluate()
assert(d.state=="complete")
sid=d.session.id
H.action("continue")
reload()
assert(d.state=="paused" and d.session.id==sid and d.continued)
H.action("resume")
for _=1,200 do kill() end
tick(1800)
assert(#d.history==0,"no history entry or records until the session ends")
H.action("stop")
assert(#d.history==1 and d.history[1].kills==700 and d.history[1].seconds==5400 and d.history[1].id==sid)
assert(d.records["Kills"].value==700 and math.abs(d.records["Kills/hour"].value-700*3600/5400)<1e-6)
-- Hunt Again saves the previous hunt once and starts fresh.
H.action("start")
kill()
d.mobs[1].goal=1
H.evaluate()
assert(d.state=="complete")
local first=d.session.id
H.action("reset")
assert(#d.history==2 and d.history[1].id==first and d.session.id==first+1 and d.mobs[1].n==0)
H.action("stop")
assert(#d.history==2,"an empty stopped hunt is not saved")
pass("Continue Farming keeps one session across reloads; Hunt Again saves once and starts fresh")

---------------------------------------------------------------- 4. Pricing
local function q(id,suffix)
    local key=id..":"..(suffix or 0)
    local s={loot={[key]={key=key,id=id,suffix=suffix or 0,link=link(id,suffix),n=5}},coins=0}
    return H.value(s,true).lines[key],H.value(s,true)
end
fresh({})
local market="Realm/Horde/"
local function own(age,price) d.quotes[market.."4306:0"]={at=server-age,price=price or 2000} end
own(3599)
local p=q(4306)
assert(p.source=="HuntMaster" and p.price==2000 and not p.cached)
own(3600) p=q(4306) assert(p.auction and p.cached,"exactly one hour is cached")
own(86400) p=q(4306) assert(p.auction and p.cached,"exactly 24 hours is still eligible")
own(86401) p=q(4306) assert(p.auction and p.old and p.price==2000,"over 24 hours: used, marked older")
own(7*86400) p=q(4306) assert(p.auction and p.old,"exactly 7 days is still used")
own(7*86400+1) p=q(4306) assert(p.source=="Vendor" and p.price==150,"over 7 days falls back to vendor")
d.quotes[market.."4306:0"]={price=2000} p=q(4306) assert(p.source=="Vendor","undated falls back")
own(-60) p=q(4306) assert(p.source=="Vendor","future timestamps are rejected")
d.quotes={}
p=q(4306) assert(p.source=="Vendor","no providers: vendor fallback")
local unpriced
p,unpriced=q(7777)
assert(p.source=="Unpriced" and unpriced.missing==5 and unpriced.total==0,"no vendor value: visible quantity, no earnings")
-- 20-item stack listed for 4g: five units are worth 1g.
assert(H.unitBuyout({buyoutAmount=40000,quantity=20})*5==10000)
assert(H.unitBuyout({unitPrice=2000,quantity=99})==2000)
assert(H.unitBuyout({bidAmount=500,quantity=1})==nil,"bid-only listings are rejected")
-- Hybrid: the freshest eligible quote wins; Naowh may omit timestamps.
NaowhForever={AuctionPrice=function(id) return 3000,server-60 end,AuctionSuffixPrice=function() return 8000,server-10 end}
own(600,2500)
p=q(4306) assert(p.source=="Naowh*" and p.price==3000)
own(30,2500)
p=q(4306) assert(p.source=="HuntMaster" and p.price==2500)
NaowhForever.AuctionPrice=function() return 3000 end
d.quotes={}
p=q(4306) assert(p.source=="Vendor","an undated Naowh price is not eligible")
NaowhForever.AuctionPrice=function() error("boom") end
p=q(4306) assert(p.source=="Vendor","a failing provider never breaks pricing")
-- Variants: a suffix item is never priced from the base item's quote.
NaowhForever.AuctionPrice=function() return 99999,server end
p=q(1234,55) assert(p.source=="Naowh*" and p.price==8000)
d.quotes[market.."1234:0"]={at=server,price=7}
NaowhForever=nil
p=q(1234,55) assert(p.source=="Vendor")
p=q(1234) assert(p.price==7)
-- Bound items use vendor pricing.
d.quotes[market.."9999:0"]={at=server,price=99999}
p=q(9999) assert(p.source=="Vendor" and p.price==500)
-- Auctionator only proves a same-day scan; its quote is always flagged cached.
Auctionator={API={v1={GetAuctionPriceByItemID=function() return 1800 end,GetAuctionAgeByItemID=function() return 0 end}}}
d.quotes={}
p=q(4306) assert(p.source=="Auctionator" and p.cached)
Auctionator.API.v1.GetAuctionAgeByItemID=function() return 1 end
p=q(4306) assert(p.source=="Auctionator" and p.old)
Auctionator.API.v1.GetAuctionAgeByItemID=function() return 7 end
p=q(4306) assert(p.source=="Vendor")
Auctionator=nil
-- Reading a cached price never refreshes its timestamp.
own(7200)
local at=d.quotes[market.."4306:0"].at
q(4306) q(4306)
assert(d.quotes[market.."4306:0"].at==at)
pass("price ages (<1h, 1h, 24h, older up to 7 days, >7 days, undated), unit prices, unpriced, hybrid freshest, variants, bound, providers absent")

---------------------------------------------------------------- 4. Auction House refresh
fresh({items={item(4306,999)},rule="Loot"})
H.action("start")
loot(4306,5) loot(2589,5) loot(9999,1)
local s=d.session
d.quotes[market.."2589:0"]={at=server-7200,price=40}
H.scan(s)
assert(said("Open the Auction House") and #ah.sent==0,"away from the AH: saved data only")
event("AUCTION_HOUSE_SHOW")
ah.ready=false
H.scan(s)
tick(0.1)
assert(#ah.sent==0,"waits for the throttle")
ah.ready=true
tick(0.1)
assert(#ah.sent==1 and ah.sent[1].sorts[1].sortOrder==0,"one search at a time, commodity sort")
local asked=ah.sent[1].key.itemID
assert(asked==4306 or asked==2589)
ah.rows[asked]={{unitPrice=1200,quantity=10},{unitPrice=1500,quantity=10}}
event("COMMODITY_SEARCH_RESULTS_UPDATED",asked)
assert(d.quotes[market..asked..":0"].price==1200 and d.quotes[market..asked..":0"].at==server)
tick(0.1)
assert(#ah.sent==2,"bound items are not searched")
local other=ah.sent[2].key.itemID
-- Closing the AH mid-search keeps the earlier quote.
event("AUCTION_HOUSE_CLOSED")
assert(said("Auction House closed"))
ah.rows[other]={{unitPrice=1,quantity=1}}
event("COMMODITY_SEARCH_RESULTS_UPDATED",other)
assert(other~=2589 or d.quotes[market.."2589:0"].price==40)
-- A competing search interrupts; earlier prices survive.
event("AUCTION_HOUSE_SHOW")
d.quotes={[market.."2589:0"]={at=server-7200,price=40}}
H.scan(s)
tick(0.1)
asked=ah.sent[#ah.sent].key.itemID
event("COMMODITY_SEARCH_RESULTS_UPDATED",12345)
assert(said("Another search interrupted") and d.quotes[market.."2589:0"].price==40)
-- No answer: time out after 12 seconds.
H.scan(s)
tick(0.1)
local n=#ah.sent
tick(13)
assert(said("Search timed out") and #ah.sent==n)
-- Equipment variants: only matching variant rows count.
local sword={key="1234:55",id=1234,suffix=55,link=link(1234,55),n=1}
H.scan({loot={["1234:55"]=sword},coins=0})
tick(0.1)
local key=ah.sent[#ah.sent].key
assert(key.itemSuffix==55 and ah.sent[#ah.sent].sorts[1].sortOrder==4)
ah.rows[1234]={{buyoutAmount=500,quantity=1,itemLink=link(1234,7)},{buyoutAmount=900,quantity=1,itemLink=link(1234,55)}}
event("ITEM_SEARCH_RESULTS_UPDATED",key)
assert(d.quotes[market.."1234:55"].price==900 and not d.quotes[market.."1234:7"])
assert(said("Price refresh finished"))
pass("AH refresh: throttle, one at a time, close, competing search, timeout, variants, bound skipped")

---------------------------------------------------------------- 5. History, records, presets
fresh({mobs={mob(1)},items={item(4306,1)},rule="All"})
H.action("start")
tick(600)
loot(4306,120) -- 120 x 150c = 18000c = 1.8g
chat("CHAT_MSG_MONEY","You loot 1 Gold")
kill()
assert(d.state=="complete")
H.action("stop")
local r=d.history[1]
assert(r.value.total==10000+18000 and d.records["Estimated value"].value==28000)
-- Prices rise later: current estimate changes, the record and gold looted do not.
d.quotes[market.."4306:0"]={at=server,price=250}
assert(H.value(r,true).total==10000+120*238,"auction 250c each, after the 5% cut")
assert(r.value.total==28000 and r.coins==10000 and r.seconds==600 and d.records["Estimated value"].value==28000)
assert(r.value.lines["4306:0"].source=="Vendor" and r.value.lines["4306:0"].price==150,"original sources and unit values kept")
-- Short hunts cannot set per-hour records.
assert(d.records["Value/hour"] and d.records["Value/hour"].value==28000*6)
fresh({mobs={mob(1)},rule="All"})
d.records={}
H.action("start")
chat("CHAT_MSG_MONEY","You loot 50 Gold")
tick(10)
kill()
H.action("stop")
assert(d.records["Estimated value"] and not d.records["Value/hour"])
-- Presets: a fresh start reads current inventory; earlier hunts are not mutated.
fresh({mobs={mob(3)},items={item(4306,50,true)},rule="Any",minutes=20})
d.presets.Cloth=H.config()
d.items[1].goal=999
d.mobs[1].goal=1
assert(d.presets.Cloth.items[1].goal==50 and d.presets.Cloth.mobs[1].goal==3)
H.loadPreset(d.presets.Cloth)
bags={[4306]=12}
H.action("start")
assert(d.items[1].n==12 and d.deadline==1200 and d.rule=="Any")
d.items[1].goal=70
assert(d.presets.Cloth.items[1].goal==50,"running a preset cannot edit it")
loot(4306,3)
kill()
H.action("stop")
local saved=d.history[1]
H.loadPreset(d.presets.Cloth)
d.mobs[1].goal=77
H.action("start")
kill()
assert(saved.mobs[1].n==1 and saved.mobs[1].goal==3 and saved.config.mobs[1].goal==3,"earlier hunts stay as saved")
H.action("stop")
assert(#d.history==2)
pass("original vs current value, fixed records, presets isolated from history")

---------------------------------------------------------------- 6. Views
fresh({mobs={mob(500),{id="2831",name="Giant Buzzard",goal=200,n=0}},items={item(4306,100)},rule="All"})
H.action("start") H.refresh()
local t=HuntMasterTracker
assert(t.mini.shown and t.mini.gold.shown and t.mini.gold.text:find("est.",1,true) and t.mini.rate.text:find("/h",1,true))
assert(t.mini.lines[2].left.shown and t.mini.footer.text:find("kills/h",1,true),"kills, XP and value lines as in 2.2")
d.settings.showGold=false H.refresh()
assert(not t.mini.gold.shown)
d.settings.showGold=true
H.action("pause") H.refresh()
assert(t.mini.head.text:find("Paused",1,true))
H.action("resume")
loot(7777,2)
H.book("Loot")
assert(HuntMasterJournal.shown)
H.book("History") H.book("Records") H.book("Presets") H.book("Goals")
H.closeBook()
d.deadline=d.elapsed+1
tick(2)
H.refresh()
assert(d.state=="timeout" and t.finish.shown and t.more.text=="No Timer" and t.again.text=="Extend +15m" and not t.mini.shown)
H.action("continue") H.refresh()
assert(t.mini.shown)
fresh({items={item(4306,10)},rule="Loot"})
H.action("start") H.refresh()
t=HuntMasterTracker
assert(t.mini.sub.text:find("10 items left",1,true) and t.mini.head.text:find("Hunting",1,true))
H.action("stop")
H.book("History")
H.closeBook()
pass("compact earnings line, paused, unpriced, timeout and journal views")

---------------------------------------------------------------- 6. UI walkthrough
-- Click every control, render every tab with data and open every tooltip.
local tipLines,tipText=0,""
GameTooltip=setmetatable({},{__index=function(_,k)
    return function(_,a,b)
        if k=="AddLine" or k=="AddDoubleLine" or k=="SetText" then
            tipLines=tipLines+1
            tipText=tipText..tostring(a).."="..(type(b)=="string" and b or "").."\n"
        end
    end
end})
local popup
function StaticPopup_Show(name,text,_,data)
    local dlg=StaticPopupDialogs[name]
    local box={text="",SetText=function(self,t) self.text=t end,GetText=function(self) return self.text end,HighlightText=function() end}
    popup={dlg=dlg,data=data,self={editBox=box},box=box}
    if dlg.OnShow then dlg.OnShow(popup.self,data) end
end
local function accept(text)
    if text then popup.box.text=text end
    popup.dlg.OnAccept(popup.self,popup.data)
end
local function click(b,...) assert(b and b.scripts.OnClick,"not a button") b.scripts.OnClick(b,...) end
local function hover(w) if w.scripts.OnEnter then w.scripts.OnEnter(w) end if w.scripts.OnLeave then w.scripts.OnLeave(w) end end
local function tipOf(f) tipLines,tipText=0,"" hover(f) return tipText end
local function plain(x) return (x:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")) end
-- The XP panel's text, as "left=right" lines.
local function panelOf(f)
    hover(f)
    local out={}
    for _,e in ipairs(H.xpPanelFrame.data.rows) do out[#out+1]=e[1].."="..e[2] end
    return table.concat(out,"\n")
end
bags={}
fresh({})
local S=HuntMasterSetup
H.setup:Show()
click(S.modes.buttons[2])
assert(d.mode=="Combined" and S.goal.shown)
click(S.modes.buttons[1])
click(S.rules.buttons[5])
assert(d.rule=="Time" and S.ready.text:find("time limit",1,true))
click(S.rules.buttons[1])
for _,b in ipairs(S.modes.buttons) do hover(b) end
units.target=guid(1)
SlashCmdList.HUNTMASTER("add 3")
assert(#d.mobs==1 and S.mobs.rows[1].shown and S.mobs.rows[1].name.text:find("Brute",1,true))
S.input:SetText("4306")
S.input.scripts.OnEnterPressed(S.input)
S.input:SetText(link(2589))
S.input.scripts.OnEnterPressed(S.input)
assert(#d.items==2 and d.items[2].id==2589 and S.items.rows[2].shown)
S.input:SetText("4306") S.input.scripts.OnEnterPressed(S.input)
assert(#d.items==2,"duplicates rejected")
click(S.items.rows[1].mode.buttons[2])
assert(d.items[1].bags)
click(S.items.rows[2].del)
assert(#d.items==1)
S.items.rows[1].goal.scripts.OnTextChanged(setmetatable({GetNumber=function() return 40 end},{__index=S.items.rows[1].goal}),true)
assert(d.items[1].goal==40)
hover(S.items.rows[1])
assert(S.ready.text:find("Ready",1,true))
-- Presets: save, rename, copy, delete, load.
H.book("Presets")
local J=HuntMasterJournal
local P=J.pages.Presets
assert(J.shown and P.shown and P.list.empty.shown)
click(P.save)
accept("Brutes")
assert(d.presets.Brutes and P.list.rows[1].shown and P.list.rows[1].name.text=="Brutes")
hover(P.list.rows[1])
click(P.list.rows[1].copy)
accept("Brutes 2")
click(P.list.rows[1].rename)
accept("Alpha")
assert(d.presets.Alpha and d.presets["Brutes 2"] and not d.presets.Brutes)
click(P.list.rows[1].rename)
accept("Brutes 2")
assert(d.presets.Alpha,"renaming onto another preset is refused")
click(P.list.rows[2].del)
assert(P.list.rows[2].del.text=="Confirm")
click(P.list.rows[2].del)
assert(not d.presets["Brutes 2"])
d.items={}
click(P.list.rows[1].load)
assert(#d.items==1 and not J.shown and H.setup.shown)
-- Start from the button; then the tracker.
click(S.start)
assert(d.state=="running" and not H.setup.shown)
local T=HuntMasterTracker
for i=1,3 do loot(4306,10) end
loot(9999,1) loot(7777,2)
chat("CHAT_MSG_MONEY","You loot 2 Gold")
tick(30)
click(T.mini.pause)
assert(d.state=="paused" and T.mini.pause.text=="Resume")
click(T.mini.pause)
click(T.mini.detail)
assert(T.full.shown and not T.mini.shown)
click(T.rows[1].plus) click(T.rows[1].plus) click(T.rows[1].minus)
assert(d.mobs[1].n==1)
click(T.pause) assert(d.state=="paused" and T.pause.text=="Resume") click(T.pause) assert(d.state=="running")
for i=1,8 do d.mobs[#d.mobs+1]={id=tostring(100+i),name="Mob "..i,goal=5,n=0} end
H.refresh()
-- Details tabs: Mobs (default) and Items, each with its own rows and count.
assert(H.detailTab()=="Mobs" and T.tabs.buttons[1].text=="Mobs  9" and T.tabs.buttons[2].text=="Items  3")
assert(T.overflow.shown and T.overflow.text:find("of 9",1,true),"the Mobs tab lists only mobs")
T.scripts.OnMouseWheel(T,-1)
assert(T.rows[1].mob==d.mobs[2] and T.overflow.text:find("2-6",1,true))
click(T.tabs.buttons[2])
assert(H.detailTab()=="Items" and not T.overflow.shown,"switching tabs starts at the top")
assert(T.rows[1].mob==d.items[1] and T.rows[2].loot and T.rows[3].loot and T.rows[3].icon.shown and not T.rows[4].shown)
tipLines=0 hover(T.rows[2]) assert(tipLines>=2)
d.settings.topLoot=0 H.refresh()
assert(T.rows[3].loot,"the Items tab lists all loot; Top loot only sizes the compact view")
d.settings.topLoot=3
click(T.tabs.buttons[1])
assert(T.rows[1].mob==d.mobs[1] and not T.empty.shown)
click(T.fold)
assert(T.mini.shown and T.mini.overflow.shown)
hover(T.mini.pause) hover(T.mini.journal)
-- Minimap: tooltip summary and right-click journal.
local M=HuntMasterMinimap
tipLines=0 hover(M) assert(tipLines>=5)
click(M,"RightButton")
assert(J.shown and J.pages.Current.shown)
-- Current hunt tab: cards, rows sorted by value, tooltips.
local C_=J.pages.Current
assert(C_.cards[2].value.text=="2g" and C_.list.rows[1].name.text:find("Silk Cloth",1,true))
assert(C_.list.rows[1].total.text=="45s","30 x 150c, most valuable first")
for i=1,3 do assert(C_.list.rows[i].shown) hover(C_.list.rows[i]) end
assert(not C_.list.rows[4].shown and C_.list.rows[3].source.text:find("No price",1,true))
for _,c in ipairs(C_.cards) do hover(c) end
assert(C_.status.text:find("Open the Auction House",1,true))
event("AUCTION_HOUSE_SHOW") H.refresh()
click(C_.scan)
assert(C_.scan.text=="Cancel refresh")
click(C_.scan)
event("AUCTION_HOUSE_CLOSED")
-- Mobs view: one row per mob with kills.
click(C_.view.buttons[2])
assert(C_.mobs.shown and not C_.list.shown and C_.mobs.rows[1].shown and C_.mobs.rows[1].name.text:find("Brute",1,true))
hover(C_.mobs.rows[1])
click(C_.view.buttons[1])
assert(C_.list.shown and not C_.mobs.shown)
-- Finish, then History, the saved hunt view, Records and delete.
d.mobs[1].goal=1 d.items[1].goal=1
for i=#d.mobs,2,-1 do table.remove(d.mobs,i) end
bags={[4306]=30}
event("BAG_UPDATE_DELAYED")
assert(d.state=="complete" and T.finish.shown)
hover(T.more) hover(T.again)
click(T.finish)
assert(d.state=="setup" and #d.history>=1)
H.book("History")
local Hi=J.pages.History
assert(Hi.list.rows[1].shown and Hi.list.rows[1].cells[7].text:find("Complete",1,true))
hover(Hi.list.rows[1])
click(Hi.list.rows[1])
assert(C_.shown and C_.back.shown and C_.title.text:find("Hunt #",1,true) and C_.cards[1].label.text=="Value at finish")
hover(C_.list.rows[1])
H.book("Records")
local R=J.pages.Records
assert(R.cards[1].value.text~="" and R.cards[1].hunt)
hover(R.cards[1])
click(R.cards[1])
assert(C_.shown and C_.delete.shown)
local before=#d.history
click(C_.delete) click(C_.delete)
assert(#d.history==before-1 and Hi.shown)
assert(next(d.records)==nil or d.records["Estimated value"].id~=R.cards[1].hunt.id)
for _,t in ipairs({"Current","History","Records","Presets","Settings"}) do click(J.tabs[t]) assert(J.pages[t].shown) end
SlashCmdList.HUNTMASTER("scale 120") assert(d.settings.scale==120)
SlashCmdList.HUNTMASTER("records") assert(R.shown)
SlashCmdList.HUNTMASTER("nonsense")
pass("UI walkthrough: setup, presets, tracker, minimap, journal tabs, saved hunt view, delete, slash commands")

---------------------------------------------------------------- 7. Editing a running hunt (2.2.0)
local function killOf(npc) victim=victim+1 event("PARTY_KILL",units.player,"Creature-0-1-2-3-"..npc.."-"..victim) end
bags={}
fresh({mobs={mob(3)},items={},rule="All"})
H.action("start")
kill() kill()
assert(H.add("2831","Giant Buzzard",2)==nil and #d.mobs==2 and d.mobs[2].n==0 and d.state=="running","add a mob mid-hunt")
assert(d.session.edited)
killOf("2831")
assert(d.mobs[2].n==1 and H.stats().total==3)
H.setCount(d.mobs[1],3) H.setCount(d.mobs[2],2)
assert(d.state=="complete","typed counts can complete the hunt")
H.setCount(d.mobs[2],1)
assert(d.state=="paused","lowering a count reopens the hunt")
H.action("resume")
H.setGoal(d.mobs[2],1)
assert(d.state=="complete","lowering a goal can complete it")
H.setGoal(d.mobs[2],5)
H.action("resume")
H.removeGoal(d.mobs[1])
assert(#d.mobs==1 and H.stats().total==1,"removed mob's kills leave the totals")
-- A Loot goal added mid-hunt starts from what this hunt already looted; Bags reads the bags.
loot(4306,7)
assert(H.addItem(item(4306,20))==nil and d.items[1].n==7)
assert(H.addItem(item(4306,5))~=nil,"duplicate item refused")
bags={[2589]=4}
assert(H.addItem(item(2589,10,true))==nil and d.items[2].n==4)
H.setCount(d.items[2],9)
assert(d.items[2].n==4,"bag goals follow the bags")
H.removeGoal(d.items[2])
-- Timer: a timeout returns to paused when the new deadline is later; 0 removes it.
H.setTimer(1)
assert(d.deadline==60)
tick(70)
assert(d.state=="timeout")
H.setTimer(5)
assert(d.state=="paused" and d.deadline==300)
H.setTimer(0)
assert(d.deadline==nil and d.minutes==0)
H.action("resume")
H.action("stop")
assert(d.history[1].edited and d.history[1].mobs[1].id=="2831")
-- Edit Hunt window: count fields, remove confirmation, Done.
fresh({mobs={mob(10)},items={item(4306,50)},rule="All"})
H.action("start") H.refresh()
kill() kill() loot(4306,3)
local T=HuntMasterTracker
local S=HuntMasterSetup
click(T.mini.edit)
assert(S.shown and S.title.text=="Edit Hunt" and S.start.text=="Done" and not S.sound.shown)
assert(S.mobs.rows[1].count.shown and S.items.rows[1].count.shown and S.mobHead[2].shown)
local box=setmetatable({GetNumber=function() return 6 end},{__index=S.mobs.rows[1].count})
S.mobs.rows[1].count.scripts.OnTextChanged(box,true)
assert(d.mobs[1].n==2 and not d.session.edited,"held while typing")
kill()
assert(d.mobs[1].n==3)
S.mobs.rows[1].count.scripts.OnEditFocusLost(S.mobs.rows[1].count)
assert(d.mobs[1].n==6 and d.session.edited,"applies on leaving the box")
box=setmetatable({GetNumber=function() return 1 end},{__index=S.mobs.rows[1].goal})
S.mobs.rows[1].goal.scripts.OnTextChanged(box,true)
kill()
assert(d.state=="running" and d.mobs[1].goal==10,"a half-typed goal never completes the hunt")
S.minutes.scripts.OnTextChanged(setmetatable({GetNumber=function() return 30 end},{__index=S.minutes}),true)
click(S.start)
assert(d.mobs[1].goal==1 and d.state=="running" and d.deadline==1800 and not S.shown,"Done applies every held box")
H.setGoal(d.mobs[1],10) H.setTimer(0)
H.editHunt()
units.target="Creature-0-1-2-3-2831-1"
click(S.addTarget)
assert(#d.mobs==2 and d.state=="running")
click(S.mobs.rows[1].del)
assert(popup.dlg==StaticPopupDialogs.HUNTMASTER_REMOVE and #d.mobs==2)
accept()
assert(#d.mobs==1 and d.mobs[1].id=="2831")
click(S.mobs.rows[1].del)
assert(#d.mobs==0,"a mob with no kills is removed at once")
click(S.start)
assert(not S.shown and d.state=="running")
-- Details row: right-click to type a count; tooltip; flash.
H.add("2715","Dustbelcher Brute",5)
d.expanded=true H.refresh()
tipLines=0 hover(T.rows[1]) assert(tipLines>=3)
click(T.rows[1],"RightButton")
assert(popup.dlg==StaticPopupDialogs.HUNTMASTER_COUNT and popup.box.text=="0")
accept("4")
assert(d.mobs[1].n==4)
kill()
assert(d.state=="running" and H.flashes[d.mobs[1]]<0,"goal reached flashes green")
assert(said("Dustbelcher Brute goal reached (5)"))
H.action("stop")
SlashCmdList.HUNTMASTER("edit")
assert(S.shown and S.title.text=="New Hunt" and S.start.text=="Start Hunt")
pass("editing mid-hunt: add, remove, counts, goals, items from the ledger, timer, Edit Hunt window, count prompt")

---------------------------------------------------------------- 8. XP per hour
xpNow,xpMax=0,1000
fresh({mobs={mob(100)},items={},rule="All"})
T=HuntMasterTracker
d.expanded=nil
H.action("start") H.refresh()
event("PLAYER_XP_UPDATE","player")
local rate,eta=H.xpInfo()
assert(rate==0 and eta==nil)
assert(plain(T.mini.lines[2].left.text)=="- XP/h  •  0.0%" and T.mini.lines[2].right.text=="","no rate in the first minute")
for i=1,6 do tick(10) end
xpNow=100 event("PLAYER_XP_UPDATE","player")
H.refresh()
rate,eta=H.xpInfo()
assert(d.session.xp==100 and math.abs(rate-100*3600/d.elapsed)<1e-6 and math.abs(eta-900*3600/rate)<1e-6)
local X=T.mini.lines[2]
assert(plain(X.left.text)==H.group(math.floor(rate)).." XP/h  •  10.0%" and X.right.text:find("Level in",1,true))
assert(T.xp.text:find("100 XP",1,true) and T.xp.text:find("level in",1,true))
hover(X.hit) assert(#H.xpPanelFrame.data.rows>=6 and not H.xpPanelFrame.shown,"XP hover: totals, level time and sources")
xpMax=0
assert(select(2,H.xpInfo())==nil,"no level ETA at max level")
xpMax=1000
d.settings.showXP=false H.refresh()
assert(not X.left.shown)
d.settings.showXP=true d.settings.showRate=false H.refresh()
assert(X.left.shown and not T.mini.footer.shown)
d.settings.showRate=true
H.action("stop")
local Hi=HuntMasterJournal.pages.History
H.book("History")
assert(Hi.list.rows[1].cells[6].text~="" and Hi.head[6].text=="XP/h")
pass("XP per hour, level ETA, max level, XP line toggles, History XP/h column")

---------------------------------------------------------------- 9. Resizable panels
fresh({mobs={mob(5),{id="2831",name="Giant Buzzard",goal=5,n=0},{id="3",name="C",goal=5,n=0},
    {id="4",name="D",goal=5,n=0},{id="5",name="E",goal=5,n=0}},items={},rule="All"})
T=HuntMasterTracker
d.expanded=nil
H.action("start") H.refresh()
local function shownRows(rows) local n=0 for _,r in ipairs(rows) do if r.shown then n=n+1 end end return n end
assert(shownRows(T.mini.rows)==5)
local function drag(f,w,h)
    f.GetWidth=function() return w end
    f.GetHeight=function() return h end
    f.grip.scripts.OnMouseDown(f.grip)
    assert(f.sizing)
    f.scripts.OnSizeChanged(f,w,h)
    f.grip.scripts.OnMouseUp(f.grip)
    f.GetWidth,f.GetHeight=nil,nil
    assert(not f.sizing)
end
drag(T,320,T.chrome+3*T.rowH)
local snapped=T.chrome+3*T.rowH+T.ov
drag(T,320,snapped)
assert(d.layout.compact.rows==3,"releasing at the snapped height keeps the rows")
assert(d.layout.compact.w==320 and d.layout.compact.rows==3 and shownRows(T.mini.rows)==3 and T.mini.overflow.shown)
assert(d.layout.tracker==nil)
drag(T,900,snapped)
assert(d.layout.compact.w==900)
H.refresh()
reload() H.refresh()
T=HuntMasterTracker
assert(d.layout.compact.rows==3 and shownRows(T.mini.rows)==3,"tracker size survives reload")
d.settings.lock=true H.applySettings()
assert(not T.grip.shown and T.grip.locked)
T.grip.scripts.OnMouseDown(T.grip)
assert(not T.sizing,"locked tracker does not resize")
d.settings.lock=false H.applySettings()
local J=HuntMasterJournal
H.book("History")
drag(J,900,700)
Hi=J.pages.History
assert(d.layout.journal.w==900 and Hi.list.count==math.floor((700-122)/22))
assert(J.pages.Current.list.count==math.floor((700-226)/20))
S=HuntMasterSetup
drag(S,500,538+6*22)
assert(S.mobs.count==6 and S.items.count==6)
reload()
J,S=HuntMasterJournal,HuntMasterSetup
assert(J.pages.History.list.count==26 and S.mobs.count==6,"window sizes survive reload")
SlashCmdList.HUNTMASTER("reset layout")
assert(next(d.layout)==nil and J.pages.History.list.count==15 and S.mobs.count==4,"no Coach line during a hunt: the lists get its room")
pass("resizable tracker, journal and setup; rows follow height; lock; persistence; reset layout")

---------------------------------------------------------------- 10. Settings, compartment and bindings
fresh({mobs={mob(50)},items={item(4306,20)},rule="All"})
H.action("start") H.refresh()
T,J,S=HuntMasterTracker,HuntMasterJournal,HuntMasterSetup
H.book("Settings")
local St=J.pages.Settings
assert(J.shown and St.shown)
local function check(key) for _,c in ipairs(St.checks) do if c.key==key then return c end end end
click(check("showGold"))
assert(not d.settings.showGold and not T.mini.gold.shown)
click(check("showGold"))
click(check("showItems"))
assert(not d.settings.showItems and not T.mini.rows[2].shown)
click(check("showItems"))
assert(T.mini.rows[2].shown and T.mini.rows[2].mob==d.items[1])
click(check("minimap"))
assert(not HuntMasterMinimap.shown)
click(check("minimap"))
assert(HuntMasterMinimap.shown)
click(check("announce"))
for i=#printed,1,-1 do printed[i]=nil end
loot(4306,20)
assert(d.items[1].n==20)
assert(not said("Silk Cloth goal reached"),"announce off")
click(check("announce"))
St.opacity.slider.scripts.OnValueChanged(St.opacity.slider,52,true)
assert(d.settings.opacity==50 and St.opacity.value.text=="50%")
St.scale.slider.scripts.OnValueChanged(St.scale.slider,150,true)
assert(d.settings.scale==150)
click(St.density.buttons[3])
assert(d.settings.density=="Roomy" and T.rowH==32)
click(St.density.buttons[1])
assert(T.rowH==18)
for _,c in ipairs(St.checks) do hover(c) end
click(St.reset)
-- Addon compartment and key bindings.
J:Hide()
HuntMaster_OnCompartmentClick(nil,"RightButton")
assert(J.shown and J.pages.Current.shown)
tipLines=0 HuntMaster_OnCompartmentEnter(nil,HuntMasterMinimap) assert(tipLines>=5)
HuntMaster_OnCompartmentLeave()
HuntMaster_OnCompartmentClick(nil,"LeftButton")
assert(d.hidden)
HuntMaster_Binding("toggle")
assert(not d.hidden)
HuntMaster_Binding("pause") assert(d.state=="paused")
HuntMaster_Binding("pause") assert(d.state=="running")
HuntMaster_Binding("edit") assert(S.shown and S.title.text=="Edit Hunt")
HuntMaster_Binding("journal")
assert(BINDING_HEADER_HUNTMASTER and BINDING_NAME_HUNTMASTER_EDIT)
local xml=io.open("HuntMaster/Bindings.xml"):read("*a")
for _,a in ipairs({"toggle","pause","journal","edit"}) do assert(xml:find('HuntMaster_Binding("'..a..'")',1,true)) end
local toc=io.open("HuntMaster/HuntMaster.toc"):read("*a")
assert(toc:find("AddonCompartmentFunc: HuntMaster_OnCompartmentClick",1,true))
-- One version everywhere: the TOC and the guide's heading (scripts/hm.py bump keeps them in step).
local version=toc:match("## Version: (%d+%.%d+%.%d+)\n")
assert(version and io.open("HuntMaster/README.md"):read("*l")=="# HuntMaster "..version,"TOC and README versions differ")
-- Hunt names: rename a saved hunt; the zone is recorded at start.
H.action("stop")
H.book("Current",d.history[1])
local C_=J.pages.Current
assert(C_.rename.shown)
click(C_.rename)
accept("Badlands brutes")
assert(d.history[1].name=="Badlands brutes" and C_.title.text:find("Badlands brutes",1,true))
H.book("History")
assert(J.pages.History.list.rows[1].cells[3].text:find("Badlands brutes",1,true))
H.book("Current",d.history[1])
click(C_.rename) accept("")
assert(d.history[1].name==nil)
function GetRealZoneText() return "Badlands" end
fresh({mobs={mob(5)},items={},rule="All"})
H.action("start")
assert(d.session.zone=="Badlands")
kill()
H.action("stop")
H.book("History")
assert(HuntMasterJournal.pages.History.list.rows[1].cells[3].text=="Badlands")
GetRealZoneText=nil
pass("settings tab, density, opacity, scale, toggles, compartment, key bindings, hunt rename and zone")

---------------------------------------------------------------- 11. Free mode and the kill ledger (3.0)
local unitNames,creature={},{}
function UnitName(u) return unitNames[u] or "Brute" end
function UnitCreatureType(u) return creature[u] end
bags={}
fresh({mobs={mob(5)},items={},rule="All",mode="Individual"})
SlashCmdList.HUNTMASTER("go")
assert(d.state=="running" and d.mode=="Free" and #d.mobs==0 and d.stash and d.stash.mobs[1].goal==5,"quick Free hunt keeps the setup")
T=HuntMasterTracker
killOf("3001")
assert(#d.mobs==1 and d.mobs[1].name=="NPC #3001" and d.mobs[1].n==1 and d.session.ledger["3001"].n==1,"an unseen mob is added at 1")
units.mouseover="Creature-0-1-2-3-3001-77" unitNames.mouseover="Scorpid Worker"
event("UPDATE_MOUSEOVER_UNIT")
assert(d.mobs[1].name=="Scorpid Worker" and d.session.ledger["3001"].name=="Scorpid Worker" and d.names["3001"]=="Scorpid Worker")
killOf("3001") killOf("3002") killOf("3002") killOf("3002")
assert(#d.mobs==2 and H.allKills(d.session)==5 and d.mobs[1].n==2)
units.target="Creature-0-1-2-3-4075-1" unitNames.target="Rat" creature.target="Critter"
event("PLAYER_TARGET_CHANGED")
killOf("4075")
assert(#d.mobs==2 and not d.session.ledger["4075"],"critters are ignored")
d.settings.ignoreCritters=false
killOf("4075")
assert(#d.mobs==3 and H.find("4075").name=="Rat")
d.settings.ignoreCritters=true
-- Compact: the top mobs by kills and a "+N more" line.
d.settings.topMobs=1 d.expanded=nil H.refresh()
assert(T.mini.rows[1].mob.id=="3002" and not T.mini.rows[2].shown and T.mini.overflow.text:find("+2 more mobs",1,true))
assert(T.mini.sub.text:find("6 kills",1,true) and T.mini.sub.text:find("3 mobs",1,true))
d.settings.topMobs=3 H.refresh()
assert(T.mini.rows[3].shown)
-- Remove for this hunt, or always ignore.
S=HuntMasterSetup
H.editHunt()
local function rowOf(id) for _,r in ipairs(S.mobs.rows) do if r.value and r.value.id==id then return r end end end
click(rowOf("4075").del)
assert(popup.dlg==StaticPopupDialogs.HUNTMASTER_REMOVE)
accept()
killOf("4075")
assert(not H.find("4075") and not d.session.ledger["4075"],"removed for this hunt")
click(rowOf("3001").del)
popup.dlg.OnAlt(popup.self,popup.data)
assert(d.ignore["3001"]=="Scorpid Worker" and not H.find("3001"))
click(S.start)
H.action("stop")
assert(d.state=="setup" and d.mode=="Individual" and #d.mobs==1 and d.mobs[1].goal==5 and not d.stash,"setup restored")
assert(d.history[1].mode=="Free" and d.history[1].allKills==3)
SlashCmdList.HUNTMASTER("go")
killOf("3001")
assert(#d.mobs==0,"ignored in every Free hunt")
H.action("stop")
-- Continue Farming counts every kill.
fresh({mobs={mob(1)},items={},rule="All"})
H.action("start")
kill()
assert(d.state=="complete")
H.action("continue")
killOf("3005")
assert(H.find("3005") and H.find("3005").free and H.mode()=="Free")
H.action("stop")
assert(not H.find("3005"),"auto-added mobs do not carry into the next hunt")
-- A goal hunt keeps other kills in the ledger only.
fresh({mobs={mob(5)},items={},rule="All"})
H.action("start") d.expanded=true H.refresh()
T=HuntMasterTracker
killOf("3005") kill()
assert(#d.mobs==1 and d.session.ledger["3005"].n==1 and d.mobs[1].n==1 and H.stats().total==1)
local other
for _,r in ipairs(T.rows) do if r.shown and r.other then other=r end end
assert(other and other.info.text:find("not a goal",1,true))
tipLines=0 hover(other) assert(tipLines>=3)
H.adjust(d.mobs[1],2)
assert(d.session.ledger["2715"].n==3,"corrections keep the ledger in step")
H.action("stop")
assert(d.history[1].allKills==4 and d.history[1].kills==3)
boot({mode="Unlimited",mobs={},state="setup",presets={x={mode="Unlimited",mobs={},items={}}}})
assert(d.mode=="Free" and d.presets.x.mode=="Free" and d.version==14,"Unlimited saves become Free")
pass("Free mode: auto-add, names, critters, top mobs, remove and ignore, quick start keeps setup, continue farming, ledger")

---------------------------------------------------------------- 12. Loot per mob
local lootSlots={}
function GetNumLootItems() return #lootSlots end
function GetLootSlotType(i) return lootSlots[i].money and 2 or 1 end
function GetLootSlotLink(i) return lootSlots[i].link end
function GetLootSourceInfo(i) return unpack(lootSlots[i].src) end
bags={}
fresh({mobs={},items={},rule="All",mode="Free"})
H.action("start")
local g1,g2="Creature-0-1-2-3-3010-501","Creature-0-1-2-3-3011-502"
event("PARTY_KILL",units.player,g1) event("PARTY_KILL",units.player,g2)
lootSlots={{link=link(4306),src={g1,3}},{money=true,src={g1,250}}}
event("LOOT_READY")
loot(4306,3)
chat("CHAT_MSG_MONEY","You loot 2 Silver 50 Copper")
event("LOOT_CLOSED")
local A,B=d.session.ledger["3010"],d.session.ledger["3011"]
assert(A.looted==1 and A.items["4306:0"]==3 and A.coins==250 and A.drops[4306]==1,"one corpse")
-- Area loot: one slot from two corpses; coins split by each corpse's share.
lootSlots={{link=link(4306),src={g1,2,g2,4}},{money=true,src={g1,100,g2,300}}}
event("LOOT_READY")
loot(4306,6)
chat("CHAT_MSG_MONEY","You loot 4 Silver")
assert(A.items["4306:0"]==5 and B.items["4306:0"]==4,"items by source quantity")
assert(A.coins==350 and B.coins==300 and A.looted==1 and B.looted==1 and A.drops[4306]==1 and B.drops[4306]==1)
event("LOOT_CLOSED")
wait(4)
loot(2589,1)
assert(d.session.loot["2589:0"] and not A.items["2589:0"] and not B.items["2589:0"],"pushed items stay in the total only")
assert(H.mobValue(A,H.value(d.session,true))==350+5*150)
H.book("Current")
local CJ=HuntMasterJournal.pages.Current
click(CJ.view.buttons[2])
assert(CJ.mobs.rows[1].shown and CJ.mobs.rows[1].drop.text:find("100%",1,true))
tipLines=0 hover(CJ.mobs.rows[1]) assert(tipLines>=5)
click(CJ.view.buttons[1])
H.closeBook()
lootSlots={}
pass("loot per mob: one corpse, area loot by source, coin split, pushed items unattributed, drop rates, Mobs view")

---------------------------------------------------------------- 13. Accurate rates and values
local realInfo=C_Item.GetItemInfo
fresh({mobs={},items={},rule="All",mode="Free"})
T=HuntMasterTracker
H.action("start") d.expanded=nil H.refresh()
tick(60)
loot(4306,10)
H.action("pause")
C_Item.GetItemInfo=function() end
H.valueReset() H.refresh()
assert(T.mini.gold.text:find("pricing",1,true),"items without details are flagged")
C_Item.GetItemInfo=realInfo
event("GET_ITEM_INFO_RECEIVED",4306)
tick(1)
assert(d.state=="paused" and not T.mini.gold.text:find("pricing",1,true) and T.mini.gold.text=="15s est.",
    "a paused hunt updates once item details arrive")
H.action("resume")
-- Valuation: auction prices after the 5% cut; Best takes the higher of vendor and auction.
d.quotes[market.."4306:0"]={at=server,price=1000}
local function net(mode) d.settings.valuation=mode return H.value(d.session,true) end
local v=net("Best") assert(v.lines["4306:0"].net==950 and v.auction==9500 and v.vendor==0)
v=net("Vendor") assert(v.lines["4306:0"].net==150 and v.vendor==1500 and v.auction==0)
v=net("Auction") assert(v.lines["4306:0"].net==950)
d.quotes[market.."4306:0"]={at=server,price=100}
v=net("Best") assert(v.lines["4306:0"].net==150 and v.vendor==1500,"vendor beats a low auction price")
v=net("Auction") assert(v.lines["4306:0"].net==95)
d.settings.valuation="Best"
chat("CHAT_MSG_MONEY","You loot 1 Gold")
H.valueReset() H.refresh()
assert(T.mini.gold.text=="1.1g est." and T.earn.text:find("1.1g est.",1,true) and T.coins.text=="incl. coins 1g","one number: coins plus items")
local tip=tipOf(T.mini.lines[3].hit)
assert(tip:find("Coins looted=",1,true) and tip:find("Items=",1,true),"the hover splits coins and items")
-- XP: kills, quests and rested; level time with rested XP running out.
local restPool
function GetXPExhaustion() return restPool end
xpNow,xpMax=0,10000
fresh({mobs={},items={},rule="All",mode="Free"})
T=HuntMasterTracker
d.settings.idleMinutes=0 -- this test waits ten minutes without activity
H.action("start")
event("PLAYER_XP_UPDATE","player")
H.learn("3020","Scorpid")
for i=1,60 do tick(10) end
killOf("3020")
event("CHAT_MSG_COMBAT_XP_GAIN","Scorpid dies, you gain 200 experience. (+100 exp Rested bonus)")
xpNow=200 event("PLAYER_XP_UPDATE","player")
xpNow=500 event("PLAYER_XP_UPDATE","player")
local s=d.session
assert(s.xp==500 and s.killXP==200 and s.rested==100 and s.ledger["3020"].xp==200 and s.ledger["3020"].rested==100)
d.expanded=true H.refresh()
local tip=panelOf(T.stats.xp.hit)
assert(tip:find("Kills=200",1,true) and tip:find("Other=300",1,true) and tip:find("rested bonus=100",1,true),tip)
restPool=300
local rate,eta,lasts=H.xpInfo()
assert(rate==3000 and math.abs(lasts-900)<1e-6 and math.abs(eta-14025)<1e-6,"the pool holds the normal XP too; it runs out, then the base rate applies")
restPool=nil
rate,eta=H.xpInfo()
assert(math.abs(eta-14250)<1e-6,"without a pool the bonus is gone")
assert(H.pace("kills")==6 and H.pace("xp")==3000,"recent rates over active time")
H.action("pause") tick(600) H.action("resume")
assert(H.pace("kills")==6,"pauses never dilute recent rates")
pass("rates: paused value refresh, pricing flag, valuation modes and AH cut, coins vs value, XP split, rested ETA, recent rates")

---------------------------------------------------------------- 14. Auto-pause
local resting,taxi,ghost=false,false,false
function IsResting() return resting end
function UnitOnTaxi() return taxi end
function UnitIsDeadOrGhost() return ghost end
fresh({mobs={},items={},rule="All",mode="Free"})
T=HuntMasterTracker
H.action("start") d.expanded=nil H.refresh()
tick(30) killOf("3030")
resting=true event("PLAYER_UPDATE_RESTING")
assert(d.state=="paused" and d.auto=="in town" and T.mini.head.text:find("Paused: in town",1,true))
local e=d.elapsed
tick(30)
assert(d.elapsed==e,"no time counted in town")
resting=false tick(1)
assert(d.state=="running" and not d.auto)
H.action("pause") resting=true tick(1) resting=false tick(1)
assert(d.state=="paused" and not d.auto,"a manual pause is never resumed automatically")
H.action("resume")
resting=true tick(1) assert(d.auto=="in town")
H.action("resume") tick(1) tick(1)
assert(d.state=="running","a manual resume overrides the current reason")
resting=false tick(1) resting=true tick(1)
assert(d.auto=="in town","and pauses again after leaving and coming back")
resting=false tick(1)
taxi=true event("PLAYER_CONTROL_LOST") assert(d.auto=="on flight")
taxi=false event("PLAYER_CONTROL_GAINED") assert(d.state=="running")
ghost=true tick(1) assert(d.state=="running","death pause is off by default")
d.settings.autoDead=true tick(1) assert(d.auto=="dead")
ghost=false tick(1) assert(d.state=="running")
killOf("3030")
local before=d.elapsed
for i=1,301 do tick(1) end
assert(d.state=="paused" and d.auto=="idle" and d.elapsed==before,"idle time is taken back")
event("PLAYER_REGEN_DISABLED")
assert(d.state=="running" and not d.auto,"combat resumes an idle pause")
d.settings.idleMinutes=0
for i=1,400 do tick(1) end
assert(d.state=="running")
pass("auto-pause: town, flight, death, idle rollback, manual pause and resume win")

---------------------------------------------------------------- 15. Compact sections
fresh({mobs={mob(5)},items={item(2589,10)},rule="All"})
T=HuntMasterTracker
H.action("start") d.expanded=nil H.refresh()
loot(4306,20) loot(7777,1) loot(1234,1) loot(2589,2)
d.settings.topLoot=2 H.valueReset() H.refresh()
local rows={}
for _,r in ipairs(T.mini.rows) do if r.shown then rows[#rows+1]=r end end
assert(#rows==4 and rows[1].mob==d.mobs[1] and rows[2].mob==d.items[1])
assert(rows[3].loot.key=="4306:0" and rows[4].loot.item.id==1234 and rows[3].count.text:find("x20",1,true),"most valuable loot, goals excluded")
tipLines=0 hover(rows[3]) assert(tipLines>=3)
assert(T.mini.head.text:find("Hunting",1,true) and T.mini.sub.text:find("5 left",1,true))
d.settings.topLoot=0 H.refresh()
rows={}
for _,r in ipairs(T.mini.rows) do if r.shown then rows[#rows+1]=r end end
assert(#rows==2)
H.book("Settings")
local St=HuntMasterJournal.pages.Settings
St.topLoot.slider.scripts.OnValueChanged(St.topLoot.slider,4,true)
assert(d.settings.topLoot==4)
click(St.valuation.buttons[3]) assert(d.settings.valuation=="Vendor")
click(St.valuation.buttons[1])
d.ignore["9"]="Ogre"
H.book("Settings")
click(St.catButtons.Hunting)
assert(St.sections.Hunting.frame.shown and not St.sections.General.frame.shown)
assert(St.ignored.rows[1].shown and St.ignored.rows[1].name.text:find("Ogre",1,true))
click(St.ignored.rows[1].del)
assert(next(d.ignore)==nil and not St.ignored.rows[1].shown and St.ignored.empty.shown)
pass("compact sections: goals, item goals, top loot, header lines, settings for top lists, valuation and ignored mobs")

---------------------------------------------------------------- 16. Free hunt layout (in-game feedback)
xpNow,xpMax=0,1000
local zone="Stormwind City"
function GetRealZoneText() return zone end
fresh({mobs={},items={},rule="All",mode="Free"})
d.layout.compact={w=260,rows=1} -- an old compact size of one goal row
d.settings.topMobs,d.settings.topLoot,d.settings.density,d.settings.idleMinutes=3,3,"Roomy",0
T=HuntMasterTracker
H.action("start") d.expanded=nil H.refresh()
assert(d.session.zone=="Stormwind City")
zone="Elwynn Forest"
for i=1,3 do killOf("3040") end killOf("3041") killOf("3041") killOf("3042") killOf("3043")
loot(4306,4) loot(1234,1)
H.valueReset() H.refresh()
local shown={}
for _,r in ipairs(T.mini.rows) do if r.shown then shown[#shown+1]=r end end
assert(#shown==5 and shown[1].mob.id=="3040" and shown[3].mob and shown[4].loot and shown[5].loot,"top 3 mobs and top loot ignore the goal row limit")
assert(T.mini.overflow.text=="+1 more mob  •  + for all","no scroll note without goals")
assert(not shown[1].bar.shown and shown[1].h==24 and shown[1].oy==-(48-8),"one-line rows, no gap for a missing bar")
assert(d.session.zone=="Elwynn Forest","the zone of most kills")
-- "now" appears only once it differs from the hunt average.
tick(120) H.refresh()
d.expanded=true H.refresh()
assert(not T.rate.text:find("now",1,true))
for i=1,15 do tick(60) end H.refresh()
assert(T.rate.text:find("now",1,true))
-- XP tile: none before any XP; none at the level cap.
d.expanded=true H.refresh()
assert(T.xp.shown and T.rate.shown and T.earn.shown)
event("PLAYER_XP_UPDATE","player")
event("CHAT_MSG_COMBAT_XP_GAIN","Defias Bandit dies, you gain 50 experience.")
xpNow=50 event("PLAYER_XP_UPDATE","player")
tick(1) tick(1) H.refresh()
assert(T.xp.text:find("50 XP",1,true))
assert(T.rows[1].info.text:find("43%",1,true) and T.rows[1].bar.shown,"share of all kills, with a share bar")
xpMax=0 tick(1) H.refresh()
assert(not T.xp.shown)
d.expanded=nil H.refresh()
assert(not T.mini.lines[2].left.shown,"compact hides XP/h at the level cap")
xpMax=1000
H.action("stop")
assert(d.history[1].zone=="Elwynn Forest")
GetRealZoneText=nil
d.settings.density="Comfortable"
pass("Free hunt layout: top lists beyond the row limit, one-line rows, hunt zone, now rates, XP lines, kill share")

---------------------------------------------------------------- 17. Value labels, Pause placement, first-minute rates
fresh({mobs={},items={},rule="All",mode="Free"})
T=HuntMasterTracker
H.action("start") d.expanded=nil H.refresh()
killOf("3050")
chat("CHAT_MSG_MONEY","You loot 5 Silver")
tick(10) H.refresh()
assert(T.mini.footer.text=="- kills/h" and T.mini.timer.text=="" and T.mini.gold.text=="5s est." and T.mini.rate.text=="-/h",
    "no rates in the first minute")
tick(50) H.refresh()
assert(T.mini.footer.text=="60 kills/h" and T.mini.rate.text=="3g/h")
d.expanded=true H.refresh()
assert(T.pause.shown and T.reset.shown and T.stop.shown and T.earn.text:find("5s est.",1,true) and T.rate.text:find("1 kills",1,true))
local tip=tipOf(T.stats.kills.hit)
assert(tip:find("This hunt=1",1,true) and tip:find("Most killed=",1,true))
assert(T.time.text=="Active  00:01:00" and T.progress.text:find("1 kill",1,true))
d.deadline=d.elapsed+600 H.refresh()
assert(T.mini.timer.text=="Left 00:10:00" and T.eta.text=="Left 00:10:00","a timer shows the time left")
d.deadline=nil
SlashCmdList.HUNTMASTER("stats") assert(said("XP/h") and said("est."))
click(T.pause) assert(d.state=="paused" and T.pause.text=="Resume")
click(T.pause)
H.action("stop")
pass("2.2 stat lines with hovers, time left, Pause in the Details title bar, rates after the first minute")

---------------------------------------------------------------- 18. Drop-rate ETA, mob database, mob tooltips, settings (3.1)
do
local hooks,registered={},nil
TooltipDataProcessor={AddTooltipPostCall=function(kind,fn) hooks[kind]=fn end}
Enum.TooltipDataType={Item=0,Unit=2,Object=3}
Settings={RegisterCanvasLayoutCategory=function(frame,name) registered={frame=frame,name=name} return registered end,
    RegisterAddOnCategory=function(cat) cat.added=true end}
local shift=false
function IsShiftKeyDown() return shift end
local n=0
-- One looted corpse: its coins and the items on it.
local function corpse(npc,drops)
    n=n+1
    local g="Creature-0-1-2-3-"..npc.."-"..(9000+n)
    event("PARTY_KILL",units.player,g)
    lootSlots={{money=true,src={g,50}}}
    for id,qty in pairs(drops or {}) do lootSlots[#lootSlots+1]={link=link(id),src={g,qty}} end
    event("LOOT_READY")
    for id,qty in pairs(drops or {}) do loot(id,qty) end
    chat("CHAT_MSG_MONEY","You loot 50 Copper")
    event("LOOT_CLOSED")
    wait(4)
end
HuntMasterShared=nil
bags={}
fresh({mobs={},items={},rule="All",mode="Free"})
d.settings.idleMinutes=0
assert(registered and registered.added and registered.name=="HuntMaster","listed in Options → AddOns")
assert(H.sharedCount()==0 and HuntMasterShared.version==7)
H.learn("3100","Defias Bandit") H.learn("3101","Defias Wizard")
-- Hunt 1: bandits drop one Linen Cloth on 4 of 10 corpses, wizards two on 3 of 5.
H.action("start")
for i=1,10 do corpse("3100",i<=4 and {[2589]=1} or nil) end
for i=1,5 do corpse("3101",i<=3 and {[2589]=2} or nil) end
assert(H.mobInfo("3100").n==10 and H.sharedCount()==0,"the running hunt counts before it is saved")
H.action("stop")
local B,W=HuntMasterShared.mobs["3100"],HuntMasterShared.mobs["3101"]
assert(B.n==10 and B.looted==10 and B.items[2589].q==4 and B.items[2589].d==4 and B.coins==500 and B.name=="Defias Bandit")
assert(W.n==5 and W.items[2589].q==6 and W.items[2589].d==3 and W.hunts==1)
assert(H.mobInfo("3100").n==10,"a saved hunt is not counted twice")
-- A new account database fills itself once from this character's history.
HuntMasterShared=nil reload()
assert(H.sharedCount()==2 and HuntMasterShared.mobs["3100"].n==10)
reload()
assert(HuntMasterShared.mobs["3100"].n==10,"seeded once per character")
d.settings.idleMinutes=0

-- New Hunt: the best mob for an item goal, with enough kills for it.
d.mode,d.rule="Individual","Loot"
H.addItem(item(2589,20)) H.addItem(item(4306,5))
local Su=HuntMasterSetup
Su:Show() H.drawSetup()
local info=H.dropInfo(d.items[1])
assert(info.best.id=="3101" and math.abs(info.best.per-1.2)<1e-9 and #info.sources==2 and not info.eta)
assert(Su.ready.text:find("no drop data yet for 1 item",1,true),"Silk Cloth has no known source")
assert(Su.items.rows[1].src.shown and not Su.items.rows[2].src.shown)
local tip=tipOf(Su.items.rows[1])
assert(tip:find("Drops from=Defias Wizard 60%",1,true) and tip:find("Best to farm=Defias Wizard",1,true))
assert(tipOf(Su.items.rows[2]):find("No drops seen yet",1,true))
hover(Su.items.rows[1].src)
click(Su.items.rows[1].src)
assert(d.mobs[1].id=="3101" and d.mobs[1].goal==17,"20 cloth at 1.2 per kill")
assert(not Su.items.rows[1].src.shown,"already a target")
H.removeGoal(d.items[2])

-- Hunt 2: two bandit corpses with one cloth each. Bandit rate: (2 + 0.4*10) / (2+10) = 0.5.
H.action("start") d.expanded=nil
local T=HuntMasterTracker
tick(600)
corpse("3100",{[2589]=1}) corpse("3100",{[2589]=1})
local g=d.items[1]
assert(g.n==2)
info=H.dropInfo(g)
assert(math.abs(info.perKill-.5)<1e-9 and info.killsLeft==36 and math.abs(info.eta-10800)<1)
assert(info.confidence=="fair" and info.found==9 and info.killing and info.best.id=="3101")
assert(H.dropLeft(g)=="36 kills  •  3h 00m" and H.dropEta(g)=="3h 00m")
assert(H.mobInfo("3100").n==12,"saved hunts plus the running one")
H.refresh()
local row
for _,r in ipairs(T.mini.rows) do if r.shown and r.mob==g then row=r end end
assert(row and row.count.text:find("3h 00m",1,true) and row.count.text:find("/ 20",1,true),"time left beside the count")
assert(T.mini.timer.text=="ETA 03:00:00","Loot rule: the item goal sets the hunt ETA")
tip=tipOf(row)
assert(tip:find("Kills left=36",1,true) and tip:find("Time left=3h 00m",1,true) and tip:find("Drop rate=1 per 2 kills",1,true))
assert(tip:find("Based on=9 drops in 17 corpses",1,true))
d.rule="All" H.refresh() assert(T.mini.timer.text=="","All: no wizard kills yet, so no ETA")
d.rule="Any" H.refresh() assert(T.mini.timer.text=="ETA 03:00:00","Any: the fastest known goal")
d.rule="Kills" H.refresh() assert(T.mini.timer.text=="")
d.rule="Loot"
d.expanded=true H.refresh()
click(T.tabs.buttons[2])
for _,r in ipairs(T.rows) do if r.shown and r.mob==g then row=r end end
assert(row.info.text=="2 / 20  •  10%  •  36 kills  •  3h 00m")
d.expanded=nil
-- Little data: the estimate is marked rough.
H.addItem(item(4306,5))
corpse("3100",{[4306]=1})
assert(H.dropInfo(d.items[2]).confidence=="rough" and H.dropEta(d.items[2]):sub(1,1)=="~")
assert(H.dropInfo(d.items[1]).killsLeft==39,"three bandit corpses this hunt: 18 / (6/13)")
H.removeGoal(d.items[2])

-- Mob tooltips.
local unit=hooks[2]
local function mobTip(npc,guid)
    tipLines,tipText=0,""
    unit(GameTooltip,{guid=guid or ("Creature-0-1-2-3-"..npc.."-1")})
    return tipText
end
tip=mobTip("3101")
assert(tip:find("HuntMaster=5 kills",1,true) and tip:find("/kill",1,true) and tip:find("Target=0 / 17",1,true))
assert(tip:find("Goal: Linen Cloth 60%",1,true),"goal items first, in green")
shift=true tip=mobTip("3101") shift=false
assert(tip:find("Goal: Linen Cloth=60%  •  1.2 each",1,true) and tip:find("Looted=5 of 5",1,true))
assert(mobTip("9999")=="","nothing for an unknown mob")
unit({},{guid="Creature-0-1-2-3-3101-1"})
issecretvalue=function(v) return v=="SECRET" end
assert(mobTip(nil,"SECRET")=="")
issecretvalue=nil
d.settings.mobTips="Off" assert(mobTip("3101")=="")
d.settings.mobTips="Full" assert(mobTip("3100"):find("Looted=13 of 13",1,true))
d.settings.mobTips="Compact" d.settings.tipDrops=0
assert(not mobTip("3100"):find("Linen",1,true))
d.settings.tipDrops=3

-- Settings: categories, Defaults per page, prices, data.
H.book("Settings")
local J=HuntMasterJournal
local St=J.pages.Settings
for _,name in ipairs({"General","Tracker","Hunting","Alerts","Tooltips","Prices","Data"}) do
    click(St.catButtons[name])
    assert(St.sections[name].frame.shown and St.cat==name)
    hover(St.catButtons[name])
end
local function check(key) for _,c in ipairs(St.checks) do if c.key==key then return c end end end
click(check("itemEta"))
assert(d.settings.itemEta==false)
for _,r in ipairs(T.mini.rows) do if r.shown and r.mob==g then assert(not r.count.text:find("3h",1,true)) end end
d.settings.opacity=50
click(St.sections.Tracker.defaults)
assert(d.settings.itemEta==true and d.settings.opacity==50,"Defaults restores only its own page")
click(St.quoteDays.buttons[1]) assert(d.settings.quoteDays==1 and H.maxAge()==86400)
click(St.quoteDays.buttons[3]) assert(d.settings.quoteDays==7)
d.quotes["Realm/Horde/2589:0"]={at=server-10,price=1000}
assert(H.value(d.session,true).lines["2589:0"].source=="HuntMaster")
click(check("priceScans"))
assert(H.value(d.session,true).lines["2589:0"].source=="Vendor","scans turned off")
click(St.sections.Prices.defaults) assert(d.settings.priceScans)
click(St.mobTips.buttons[3]) assert(d.settings.mobTips=="Full")
click(St.sections.Tooltips.defaults) assert(d.settings.mobTips=="Compact")
click(St.catButtons.Data)
assert(St.mobCount.text:find("2 mobs and 0 node types known",1,true))
click(St.clear) assert(St.clear.text=="Click again to confirm" and H.sharedCount()==2)
click(St.clear) assert(H.sharedCount()==0 and St.clear.text=="Clear mob database")
assert(H.mobInfo("3101").n==0 and H.mobInfo("3100").n==3,"only the running hunt is left")
click(St.rebuild) click(St.rebuild)
assert(H.sharedCount()==2 and HuntMasterShared.mobs["3100"].n==10)
St.history.slider.scripts.OnValueChanged(St.history.slider,100,true)
assert(d.settings.historySize==100)
click(St.resetAll) click(St.resetAll)
assert(d.settings.historySize==200 and d.settings.opacity==94)
J:Hide()
click(registered.frame.open)
assert(J.shown and St.shown and St.cat=="Data")
J:Hide() SlashCmdList.HUNTMASTER("config") assert(J.shown and St.shown)
H.action("stop")
assert(HuntMasterShared.mobs["3100"].n==13 and HuntMasterShared.mobs["3100"].hunts==2)
lootSlots={}
pass("3.1: shared mob database, drop-rate ETA, hunt ETA by rule, best mob in New Hunt, mob tooltips, settings pages")
end

---------------------------------------------------------------- 19. Bags, durability, alerts, auto-start, auto-finish (3.2)
do
-- Bags 0-3 are normal, bag 4 is a profession bag (not counted).
local free,kinds={8,4,4,4,4},{0,0,0,0,256}
C_Container={GetContainerNumFreeSlots=function(bag) return free[bag+1],kinds[bag+1] end,
    GetContainerNumSlots=function() return 16 end}
local dur={[1]={50,100},[5]={80,100}}
function GetInventoryItemDurability(slot) local x=dur[slot] if x then return x[1],x[2] end end
local combat,instance=false,false
function InCombatLockdown() return combat end
function IsInInstance() return instance end
local notices,sounds={},0
RaidWarningFrame={}
function RaidNotice_AddMessage(_,msg) notices[#notices+1]=msg end
function PlaySound() sounds=sounds+1 end
local function count(text) local n=0 for _,p in ipairs(printed) do if p:find(text,1,true) then n=n+1 end end return n end
local function bags(a,b,c,e) free[1],free[2],free[3],free[4]=a,b,c,e event("BAG_UPDATE_DELAYED") end
HuntMasterShared=nil
fresh({mobs={},items={},rule="All",mode="Free"})
d.settings.idleMinutes=0
for i=#printed,1,-1 do printed[i]=nil end
local T=HuntMasterTracker
assert(select(1,H.bagSpace())==20 and select(2,H.bagSpace())==64 and H.durability()==50)
H.action("start") d.expanded=nil H.refresh()
tick(1)
bags(8,4,4,4)
-- Forecast: 10 slots used in 10 active minutes, 10 left: full in 10 minutes.
tick(600)
bags(2,4,2,2)
assert(math.abs(H.bagsFullIn(10)-600)<1e-6)
tick(1)
assert(T.mini.supply.shown and T.mini.supply.text:find("Bags 10",1,true),"filling within 30 minutes")
assert(count("Bags:")==0,"no alert above the warning level")
local tip=tipOf(T.mini.supplyHit)
assert(tip:find("Free bag slots=10 of 64",1,true) and tip:find("Bags full in=~10m",1,true) and tip:find("Lowest durability=50%",1,true))
-- One alert at 5 or fewer, not again while it stays low.
bags(1,1,1,1)
assert(count("Bags: 4 free slots left")==1 and sounds==1)
bags(1,1,1,0) tick(1)
assert(count("Bags:")==1)
-- In combat the alert waits for the fight to end.
combat=true bags(0,0,0,0)
assert(count("Bags full")==0)
combat=false event("PLAYER_REGEN_ENABLED")
assert(count("Bags full")==1 and count("Bags:")==1,"the full alert covers the milder one")
-- Freeing space re-arms both; the forecast starts over.
bags(8,4,4,4)
assert(H.bagsFullIn(20)==nil,"freeing space starts the forecast over")
tick(1)
assert(not T.mini.supply.shown,"nothing to show")
bags(2,1,1,1)
assert(count("Bags: 5 free slots left")==1)
-- Durability: soon, then now; after repairing only the worse alert shows.
dur[1]={25,100} event("UPDATE_INVENTORY_DURABILITY")
assert(count("Durability 25%: repair soon.")==1)
dur[1]={8,100} event("UPDATE_INVENTORY_DURABILITY")
assert(count("Durability 8%: repair now.")==1)
dur[1]={100,100} event("UPDATE_INVENTORY_DURABILITY")
dur[1]={5,100} event("UPDATE_INVENTORY_DURABILITY")
assert(count("Durability 5%: repair now.")==1 and count("repair soon")==1)
-- Details: one line while it matters.
d.expanded=true H.refresh()
assert(T.supply.shown and T.supply.text:find("Bags 5 free",1,true) and T.supply.text:find("durability 5%",1,true))
hover(T.supplyHit)
dur[1]={100,100} bags(8,4,4,4)
tick(1) tick(1)
assert(not T.supply.shown,"the line goes away after repairing and selling")
d.expanded=nil H.refresh()
-- Alert styles.
d.settings.alertStyle="Screen"
dur[1]={20,100} event("UPDATE_INVENTORY_DURABILITY")
assert(#notices==1 and notices[1]:find("Durability 20%",1,true))
d.settings.alertStyle="Chat"
local before=sounds
dur[1]={100,100} event("UPDATE_INVENTORY_DURABILITY")
dur[1]={20,100} event("UPDATE_INVENTORY_DURABILITY")
assert(sounds==before and count("Durability 20%")==2)
d.settings.alertStyle="Sound"
dur[1]={100,100} event("UPDATE_INVENTORY_DURABILITY")
-- Only during hunts.
H.action("stop")
dur[1]={20,100} event("UPDATE_INVENTORY_DURABILITY")
assert(count("Durability 20%")==2,"no alert outside a hunt")
dur[1]={100,100} event("UPDATE_INVENTORY_DURABILITY")
d.settings.alertsHunting=false
dur[1]={20,100} event("UPDATE_INVENTORY_DURABILITY")
assert(count("Durability 20%")==3)
d.settings.alertsHunting=true dur[1]={100,100}

-- Auto-start on the first kill outside town.
H.book("Settings")
local St=HuntMasterJournal.pages.Settings
click(St.catButtons.Alerts)
St.bagWarn.slider.scripts.OnValueChanged(St.bagWarn.slider,8,true) assert(d.settings.bagWarn==8)
click(St.alertStyle.buttons[1]) assert(d.settings.alertStyle=="Chat")
click(St.sections.Alerts.defaults) assert(d.settings.bagWarn==5 and d.settings.alertStyle=="Sound")
click(St.catButtons.Hunting)
click(St.autoStart.buttons[2]) assert(d.settings.autoStart=="Kill")
HuntMasterJournal:Hide()
local function kill(npc) killOf(npc) end
wait(121)
resting=true kill("3200") assert(d.state=="setup","not in town")
resting=false
d.critters["3300"]=true kill("3300") assert(d.state=="setup","not for a critter")
instance=true kill("3200") assert(d.state=="setup","not in a dungeon")
d.settings.autoDungeons=true kill("3200")
assert(d.state=="running" and d.mode=="Free" and d.mobs[1].id=="3200" and d.mobs[1].n==1,"starts and counts the kill")
assert(said("Free hunt started on your first kill"))
instance,d.settings.autoDungeons=false,false
H.action("stop")
kill("3200") assert(d.state=="setup","2 minutes after Stop")
wait(121)
-- My setup, when it is ready; a Free hunt otherwise.
d.settings.autoStartAs="Setup"
d.mode,d.mobs={},{}
d.mode="Individual" d.mobs={mob(50)}
kill("3200") assert(d.state=="running" and d.mode=="Individual" and d.mobs[1].n==0 and d.session.ledger["3200"].n==1)
-- Auto-finish: saved after 5 minutes auto-paused.
d.settings.autoFinish=5
local saved=#d.history
resting=true tick(1)
assert(d.state=="paused" and d.auto=="in town")
tick(300)
assert(d.state=="setup" and #d.history==saved+1 and said("Hunt saved after 5 minutes paused (in town)."))
assert(not HuntMasterSetup.shown,"no New Hunt window pops up")
resting=false
d.mobs={}
kill("3200") assert(d.state=="running" and d.mode=="Free","an auto-finish does not block the next auto-start")
H.action("stop")
d.settings.autoStart,d.settings.autoStartAs,d.settings.autoFinish="Off","Free",0
C_Container,GetInventoryItemDurability,InCombatLockdown,IsInInstance,PlaySound=nil,nil,nil,nil,nil
pass("3.2: bag space and forecast, durability, one alert per crossing, combat queue, styles, auto-start and auto-finish")
end

---------------------------------------------------------------- 20. Gathering: nodes, skinning, fishing, goals, auto-start (3.3)
do
local hooks={}
TooltipDataProcessor={AddTooltipPostCall=function(kind,fn) hooks[kind]=fn end}
-- Trade Goods (7) subclasses: 9 herb, 7 metal and stone, 6 leather, 5 cloth, 8 cooking. Gems are class 3.
local classes={[2447]={7,9},[2770]={7,7},[774]={3,0},[2318]={7,6},[2589]={7,5},[6303]={7,8},[4306]={7,5}}
items[2447]={"Peacebloom",10,0,20} items[2770]={"Copper Ore",5,0,20} items[774]={"Malachite",25,0,20}
items[2318]={"Light Leather",15,0,20} items[6303]={"Raw Slitherskin Mackerel",1,0,20}
C_Item.GetItemInfoInstant=function(id) local c=classes[tonumber(id)] return id,nil,nil,nil,nil,c and c[1],c and c[2] end
local fishing=false
function IsFishingLoot() return fishing end
local n=0
local function object(id) n=n+1 return "GameObject-0-1-2-3-"..id.."-"..(500+n) end
-- A loot window: slots of {item id, quantity, source guids}, then the chat lines.
local function window(list,money)
    lootSlots={}
    local srcs={}
    for _,x in ipairs(list) do
        local src={}
        for _,g in ipairs(x.from or {}) do src[#src+1]=g src[#src+1]=x.n end
        lootSlots[#lootSlots+1]={link=link(x.id),src=src}
    end
    if money then lootSlots[#lootSlots+1]={money=true,src={money,30}} end
    event("LOOT_READY")
    for _,x in ipairs(list) do loot(x.id,x.n) end
    if money then chat("CHAT_MSG_MONEY","You loot 30 Copper") end
    event("LOOT_CLOSED")
    wait(4)
end
local function corpse(npc) n=n+1 local g="Creature-0-1-2-3-"..npc.."-"..(700+n) event("PARTY_KILL",units.player,g) return g end
HuntMasterShared=nil
bags={}
fresh({mobs={},items={},rule="All",mode="Free"})
d.settings.idleMinutes=0
local T=HuntMasterTracker
H.action("start") d.expanded=nil H.refresh()
assert(not T.mini.stats.gather.left.shown,"no gathering line before the first gather")
-- Herb node; opening the same node again does not count it twice.
local herb=object(1617)
window({{id=2447,n=2,from={herb}}})
local s=d.session
assert(s.nodes.o1617.n==1 and s.nodes.o1617.kind=="herb" and s.nodes.o1617.items["2447:0"]==2)
window({{id=2447,n=1,from={herb}}})
assert(s.nodes.o1617.n==1 and s.nodes.o1617.items["2447:0"]==3)
assert(T.mini.stats.gather.left.shown,"the line appears with the first gather")
-- A vein with a gem: both are the vein's yield.
window({{id=2770,n=2,from={object(1731)}},{id=774,n=1,from={object(1731)}}})
local vein
for k,x in pairs(s.nodes) do if x.kind=="ore" then vein=x end end
assert(vein and vein.key=="o1731" and vein.items["2770:0"]==2)
-- A chest is plain loot.
window({{id=2589,n=3,from={object(2843)}}})
assert(not s.nodes.o2843 and s.loot["2589:0"].n==3)
-- Skinning: leather from a corpse looted before, or a corpse holding only leather opened
-- right after a cast (skinning has a cast bar; 4.3.0).
local c1=corpse("3110")
window({},c1)
window({{id=2318,n=1,from={c1}}})
assert(s.nodes.m3110.kind=="skin" and s.nodes.m3110.items["2318:0"]==1 and not s.ledger["3110"].items["2318:0"])
assert(s.ledger["3110"].looted==1 and not s.ledger["3110"].drops[2318],"skinning is not a drop")
local c2=corpse("3111")
event("UNIT_SPELLCAST_START","player","Cast-1",8613) event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-1",8613)
window({{id=2318,n=2,from={c2}}})
assert(s.nodes.m3111.n==1)
-- Leather dropped with coins on the first opening is mob loot.
local c3=corpse("3112")
window({{id=2318,n=1,from={c3}}},c3)
assert(not s.nodes.m3112 and s.ledger["3112"].drops[2318]==1)
-- Fishing: the whole window is one catch.
fishing=true
window({{id=6303,n=1}})
fishing=false
assert(s.nodes.fishing.kind=="fish" and s.nodes.fishing.n==1 and s.nodes.fishing.items["6303:0"]==1)
local st=H.gatherStats(s)
assert(st.nodes==5 and st.kinds.herb==1 and st.kinds.ore==1 and st.kinds.skin==2 and st.kinds.fish==1)
tick(60) H.refresh()
assert(T.mini.stats.gather.right.text=="Herb 1 • Ore 1 • Skin 2 • Fish 1" and T.mini.stats.gather.left.text=="300 nodes/h")
local tip=tipOf(T.mini.stats.gather.hit)
assert(tip:find("This hunt=5 nodes",1,true) and tip:find("Per node=",1,true))
assert(tipOf(T.mini.lines[3].hit):find("From gathering=",1,true),"earnings split")
d.expanded=true H.refresh()
assert(T.stats.gather.left.shown and T.stats.gather.left.text:find("5 nodes",1,true))
d.expanded=nil
d.settings.gatherLine="Off" H.refresh() assert(not T.mini.stats.gather.left.shown)
d.settings.gatherLine="Auto"
-- Journal → Current hunt → Gathering.
H.book("Current")
local CJ=HuntMasterJournal.pages.Current
assert(CJ.view.buttons[3].shown)
click(CJ.view.buttons[3])
assert(CJ.nodes.shown and CJ.nodes.rows[1].shown and not CJ.list.shown)
for i=1,5 do assert(CJ.nodes.rows[i].shown) hover(CJ.nodes.rows[i]) end
click(CJ.view.buttons[1])
HuntMasterJournal:Hide()
-- Counting off: items are plain loot.
d.settings.gather=false
window({{id=2447,n=1,from={object(1617)}}})
assert(s.nodes.o1617.n==1)
d.settings.gather=true
H.action("stop")
assert(HuntMasterShared.nodes.o1617.n==1 and HuntMasterShared.nodes.o1617.items[2447]==3 and HuntMasterShared.nodes.m3110.kind=="skin")
-- Node tooltips learn the node's name.
tipLines,tipText=0,""
hooks[3](GameTooltip,{guid="GameObject-0-1-2-3-1617-9",lines={{leftText="Peacebloom"}}})
assert(tipText:find("HuntMaster=1 gathered",1,true) and tipText:find("Peacebloom 3.0 per node",1,true))
assert(H.nodeLabel("o1617")=="Peacebloom" and H.nodeLabel("o1731",HuntMasterShared.nodes.o1731)=="Copper Ore node")
d.settings.nodeTips=false tipLines,tipText=0,"" hooks[3](GameTooltip,{guid="GameObject-0-1-2-3-1617-9"}) assert(tipText=="")
d.settings.nodeTips=true

-- New Hunt: gathering goals from the picker.
local Su=HuntMasterSetup
d.mode,d.rule="Free","Loot"
Su:Show() H.drawSetup()
click(Su.gather)
assert(Su.picker.shown and Su.picker.list.rows[1].name.text=="Any herb")
local found
for _,r in ipairs(Su.picker.list.rows) do if r.shown and r.value.id==2770 then found=r end end
assert(found,"Copper Ore is known from a vein")
hover(found)
click(found)
assert(d.items[1].id==2770 and d.items[1].goal==20 and not Su.picker.shown)
click(Su.gather) click(Su.picker.list.rows[5])
assert(d.items[2].id=="nodes:ore" and d.items[2].nodes=="ore" and not Su.items.rows[2].mode.shown)
d.items[2].goal=3
H.addItem(H.typeGoal(H.TYPE_GOALS[1],4))
d.presets.gathering=H.config()
-- Copper Ore: prior 2 per vein (1 vein). This hunt 2 veins with 1 each: (2 + 2*1) / (2+1) = 4/3 per vein.
H.action("start")
tick(600)
window({{id=2770,n=1,from={object(1731)}}})
window({{id=2770,n=1,from={object(1731)}}})
local g=d.items[1]
local info=H.dropInfo(g)
assert(math.abs(info.perNode-4/3)<1e-9 and info.nodesLeft==14 and not info.killsLeft and math.abs(info.eta-4050)<1e-6)
assert(H.dropLeft(g)=="14 nodes  •  1h 07m")
tip=tipOf(Su.items.rows[1])
assert(tip:find("Nodes left=14",1,true) and tip:find("Gathered from=Copper Ore node 1.3",1,true))
assert(d.items[2].n==2,"two mining nodes")
window({{id=2447,n=2,from={object(1617)}}})
assert(d.items[3].n==2 and d.items[3].name=="Any herb","any herb counts each herb looted")
window({{id=2770,n=1,from={object(1731)}}})
assert(d.items[2].n==3 and said("Mining nodes goal reached (3)"))
-- A goal added mid-hunt starts from what this hunt already has.
H.addItem(H.typeGoal(H.TYPE_GOALS[6],10))
assert(d.items[4].n==4)
H.action("stop")
H.loadPreset(d.presets.gathering)
assert(d.items[2].nodes=="ore" and d.items[3].kind=="herb" and d.items[1].id==2770,"presets keep gathering goals")
-- Auto-start on the first gather, not on a kill.
d.items,d.mobs={},{}
d.settings.autoStart="Gather"
wait(121)
killOf("3120") assert(d.state=="setup")
window({{id=2447,n=1,from={object(1617)}}})
assert(d.state=="running" and d.mode=="Free" and d.session.nodes.o1617.n==1 and said("started on your first gather"))
H.action("stop")
d.settings.autoStart="Off"
lootSlots={}
C_Item.GetItemInfoInstant=nil
pass("3.3: herb, vein, chest, skinning, fishing, line and hover, Gathering view, node tooltips, picker, node ETA, type goals, auto-start")
end

---------------------------------------------------------------- 21. Details tabs: Mobs | Items (3.3.1)
do
fresh({mobs={},items={item(4306,5)},rule="Loot",mode="Individual"})
H.action("start") d.expanded=true H.refresh()
local T=HuntMasterTracker
assert(H.detailTab()=="Items","a hunt with only item goals opens on Items")
assert(T.rows[1].mob==d.items[1] and T.tabs.buttons[1].text=="Mobs" and T.tabs.buttons[2].text=="Items  1")
click(T.tabs.buttons[1])
assert(T.empty.shown and T.empty.text=="No kills yet." and not T.rows[1].shown)
killOf("3005")
assert(not T.empty.shown and T.rows[1].other and T.tabs.buttons[1].text=="Mobs  1")
H.action("stop")
fresh({mobs={mob(5)},items={item(4306,5)},rule="All",mode="Individual"})
H.action("start") d.expanded=true H.refresh()
assert(H.detailTab()=="Mobs","each hunt starts on its default tab")
H.action("stop")
d.expanded=nil
pass("3.3.1: Details tabs, default per hunt, counts, empty tab")
end

---------------------------------------------------------------- 22. Profit: spending, quest gold, net, big drops, junk, value goal (3.4)
do
local money=500000
function GetMoney() return money end
local hooked={}
function hooksecurefunc(name,fn) if type(name)=="string" then hooked[name]=fn end end
function BuyMerchantItem() end
function BuybackItem() end
local combat=false
function InCombatLockdown() return combat end
local function pay(n) money=money-n event("PLAYER_MONEY") end
local function earn(n) money=money+n event("PLAYER_MONEY") end
local function count(text) local n=0 for _,p in ipairs(printed) do if p:find(text,1,true) then n=n+1 end end return n end
HuntMasterShared=nil
bags={}
fresh({mobs={},items={},rule="All",mode="Free"})
d.settings.idleMinutes=0
for i=#printed,1,-1 do printed[i]=nil end
assert(hooked.BuyMerchantItem and hooked.BuybackItem,"purchases are hooked")
local T=HuntMasterTracker
-- Nothing is booked outside a hunt.
event("MERCHANT_SHOW") pay(1000) event("MERCHANT_CLOSED")
wait(4)
H.action("start") d.expanded=true H.refresh()
local s=d.session
assert(s.quest==0 and next(s.spent)==nil and not T.spent.shown,"no spent line before spending")
tick(600)
-- At a merchant: hooked purchases are vendor spending, any other drop is a repair; sales are not counted.
event("MERCHANT_SHOW")
hooked.BuyMerchantItem(1,5) pay(2500)
pay(30000)
hooked.BuybackItem(1) pay(400)
earn(800)
event("MERCHANT_CLOSED")
assert(s.spent.vendor==2900 and s.spent.repair==30000)
wait(4) pay(100)
event("MAIL_SHOW") pay(3000) event("MAIL_CLOSED") wait(4)
event("TRADE_SHOW") pay(3000) event("TRADE_CLOSED") wait(4)
assert(H.spentTotal(s)==32900,"mail, trade and drops away from a merchant are not spending")
-- A flight is paid as the map closes.
event("TAXIMAP_OPENED") event("TAXIMAP_CLOSED") pay(1500)
assert(s.spent.travel==1500)
-- Paused in town: repairs still count.
wait(4)
H.action("pause")
event("MERCHANT_SHOW") pay(5000) event("MERCHANT_CLOSED")
assert(s.spent.repair==35000)
H.action("resume")
-- Quest gold only at the quest reward window; loot coins only from chat.
wait(4)
event("QUEST_COMPLETE") earn(20000) event("QUEST_FINISHED")
assert(s.quest==20000)
wait(4)
chat("CHAT_MSG_MONEY","You loot 1 Gold") earn(10000)
assert(s.coins==10000 and s.quest==20000,"loot coins are not quest gold")
-- Net: 1g coins + 2g quest - 3.94g spent.
assert(H.spentTotal(s)==39400 and H.net(s)==-9400)
H.refresh() tick(1)
assert(T.spent.shown and T.spent.text:find("spent 3.9g",1,true) and T.spent.text:find("quest 2g",1,true) and T.spent.text:find("net -94s",1,true))
local tip=tipOf(T.spentHit)
assert(tip:find("Quest gold=",1,true) and tip:find("Spent=",1,true) and tip:find("repairs=",1,true) and tip:find("flights=",1,true) and tip:find("Net=",1,true))
assert(T.stats.earned.left.text:find("1g est.",1,true))
d.settings.netValue=true tick(1)
assert(T.stats.earned.left.text:find("-94s net",1,true) and T.spent.text:find("est. 1g",1,true),"net replaces est. when chosen")
d.settings.netValue=false
-- Turned off: nothing more is booked.
d.settings.trackSpending,d.settings.questGold=false,false
event("MERCHANT_SHOW") pay(1000) event("MERCHANT_CLOSED") wait(4)
event("QUEST_COMPLETE") earn(1000) event("QUEST_FINISHED") wait(4)
assert(H.spentTotal(s)==39400 and s.quest==20000)
d.settings.trackSpending,d.settings.questGold=true,true
-- Journal: the Spent card appears with spending.
H.book("Current")
local CJ=HuntMasterJournal.pages.Current
assert(CJ.cards[6].shown and CJ.cards[6].label.text=="Spent" and CJ.cards[6].value.text=="3.9g")
HuntMasterJournal:Hide()

-- Big drops: once per item worth at least the setting each, after combat.
loot(5000,1)
assert(count("Big drop:")==1 and s.big[1].each==150000 and s.big[1].n==1)
loot(4306,1)
assert(count("Big drop:")==1,"cheap loot is not a big drop")
combat=true
loot(5000,2)
assert(count("Big drop:")==1 and #s.big==2)
combat=false
event("PLAYER_REGEN_ENABLED")
assert(count("Big drop:")==2 and said("x2, ~30g"))
-- A price still loading is checked when the item's details arrive.
local pelt=items[5001]
local l=link(5001)
items[5001]=nil
chat("CHAT_MSG_LOOT","You receive loot: "..l..".")
assert(count("Big drop:")==2)
items[5001]=pelt
event("GET_ITEM_INFO_RECEIVED")
assert(count("Big drop:")==3 and s.big[3].each==200000)
d.settings.alertDrop=false
loot(5000,1)
assert(#s.big==3,"the alert can be turned off")
d.settings.alertDrop=true

-- Junk: gray items stay out of the compact top loot, but Details lists them.
loot(3300,4)
local v=H.value(s,true)
assert(v.junk==100 and v.lines["3300:0"].junk)
local function listed(rows,id)
    for _,r in ipairs(rows) do if r.shown and r.loot and r.loot.item.id==id then return true end end
end
d.settings.topLoot=10 d.expanded=nil H.refresh()
assert(listed(T.mini.rows,5000) and not listed(T.mini.rows,3300))
d.settings.lootJunk=true H.refresh()
assert(listed(T.mini.rows,3300))
d.settings.lootJunk=false
d.expanded=true d.tab={name="Items",hunt=s.id} H.refresh()
assert(listed(T.rows,3300),"Details lists gray items")
assert(tipOf(T.mini.lines[3].hit):find("gray items (junk)=",1,true))
H.action("stop")
local r=d.history[1]
assert(r.spent.repair==35000 and r.quest==20000 and #r.big==3,"history keeps spending, quest gold and big drops")
H.book("History")
local Hi=HuntMasterJournal.pages.History
assert(Hi.list.rows[1].cells[3].text:find("UI-RaidTargetingIcon_1",1,true))
tip=tipOf(Hi.list.rows[1])
assert(tip:find("Net at finish=",1,true) and tip:find("Fine Gem",1,true))
HuntMasterJournal:Hide()

-- Value goal: validation, the goal row, ETA, completion and its message.
fresh({mobs={},items={},rule="All",mode="Individual"})
d.settings.idleMinutes=0
assert(H.validate()=="Add a target, item or timer, or choose Free.")
local Su=HuntMasterSetup
Su:Show() H.drawSetup()
Su.value.scripts.OnTextChanged(setmetatable({GetNumber=function() return 2 end},{__index=Su.value}),true)
assert(d.valueGoal==2 and H.validate()==nil)
assert(Su.valueHelp.text=="g est.")
d.rule="Loot" assert(H.validate()==nil,"a value goal is enough for the Loot rule")
d.presets.value=H.config()
Su:Hide()
H.action("start") d.expanded=nil H.refresh()
T=HuntMasterTracker
assert(T.mini.rows[1].shown and T.mini.rows[1].mob.worth and T.mini.rows[1].name.text=="Value goal")
assert(T.mini.rows[1].count.text:find("0g",1,true) and H.remaining()==1)
assert(tipOf(T.mini.rows[1]):find("Value goal",1,true))
chat("CHAT_MSG_MONEY","You loot 1 Gold")
tick(60)
assert(H.valueTarget().n==1 and H.huntEta()==60)
assert(T.mini.sub.text=="1g of 2g  •  50%")
d.expanded=true H.refresh()
assert(H.detailTab()=="Items" and T.rows[1].mob.worth and T.rows[1].name.text:find("Value goal",1,true)
    and T.rows[1].info.text=="1g / 2g  •  50%  •  in 1m")
d.expanded=nil H.refresh()
chat("CHAT_MSG_MONEY","You loot 1 Gold")
assert(d.state=="complete" and said("Value goal reached (2g)"))
H.action("stop")
assert(d.history[1].config.valueGoal==2)
-- Kill rule: the value goal is only tracked.
d.mobs,d.rule={mob(5)},"Kills"
H.action("start")
chat("CHAT_MSG_MONEY","You loot 3 Gold")
assert(d.state=="running")
H.action("stop")
-- Net value: spending holds the goal back.
d.mobs,d.rule,d.valueGoal={},"All",1
d.settings.netValue=true
H.action("start")
event("MERCHANT_SHOW") pay(5000) event("MERCHANT_CLOSED") wait(4)
chat("CHAT_MSG_MONEY","You loot 1 Gold")
assert(d.state=="running" and H.valueTarget().n==0)
chat("CHAT_MSG_MONEY","You loot 50 Silver")
assert(d.state=="complete")
H.action("stop")
d.settings.netValue=false
-- A quick Free hunt clears the value goal and gives the setup back; presets keep it.
H.action("free")
assert(d.valueGoal==0)
H.action("stop")
assert(d.valueGoal==1)
H.loadPreset(d.presets.value)
assert(d.valueGoal==2)
d.presets.old={mobs={},items={},mode="Free",goal=100,rule="All",minutes=0}
H.loadPreset(d.presets.old)
assert(d.valueGoal==0,"presets from before 3.4 have no value goal")

-- A 3.3 save: the running hunt gets spending fields.
H.action("free")
local old=H.copy(HuntMasterDB)
old.session.spent,old.session.quest,old.valueGoal=nil,nil,nil
boot(old)
assert(d.session.spent and d.session.quest==0 and d.valueGoal==0)
H.action("stop")
GetMoney,BuyMerchantItem,BuybackItem,InCombatLockdown=nil,nil,nil,nil
hooksecurefunc=function() end
pass("3.4: spending by window, quest gold, net and its setting, Spent card, big drops in and after combat, junk, value goal, history")
end

-- The fake LibForeverData of section 23, used again in section 24.
local atlas={}
---------------------------------------------------------------- 23. Atlas: database, drop prior, database tooltips (4.0)
do
local hooks={}
TooltipDataProcessor={AddTooltipPostCall=function(kind,fn) hooks[kind]=fn end}
items[14256]={"Felcloth",500,0,20}
-- A small LibForeverData: drops (chance in percent, nil when unknown), mobs, spawns in map percent.
local fakeItems={
    [2589]={name="Linen Cloth",sources={{kind="npc",id=3100,chance=20},{kind="npc",id=3102,chance=40},{kind="npc",id=3103},{kind="npc",id=3104,chance=50},
        {kind="npc",id=3105,chance=90},{kind="npc",id=3106,chance=80},{kind="npc",id=3107,chance=30}}},
    [14256]={name="Felcloth",sources={{kind="npc",id=7106,chance=5},{kind="npc",id=7107,chance=10},{kind="object",id=5,chance=50}}},
    [5000]={name="Fine Gem",sources={{kind="npc",id=7106,chance=1}}},
    [9001]={name="Quest Head",questItem=true,sources={{kind="npc",id=7106,chance=100}}},
}
local fakeNpcs={
    [3100]={name="Defias Bandit",minLevel=9,maxLevel=10,rank=0,spawns={[1429]={20,20}}},
    [3102]={name="Kobold Tunneler",minLevel=9,maxLevel=10,rank=0,spawns={[1429]={40,40,41,41,42,40,80,80}}},
    [3104]={name="Dungeon Rat",minLevel=10,maxLevel=10,rank=0,spawns={[999]={50,50}}},
    -- The test player is Horde: an Orgrimmar guard (template 85) is friendly, an Ironforge
    -- mountaineer (57) is not, and a target dummy has no spawns.
    [3105]={name="Orgrimmar Grunt",minLevel=10,maxLevel=10,rank=0,factionTemplate=85,spawns={[1429]={10,10}}},
    [3106]={name="Target Dummy",minLevel=1,maxLevel=1,rank=0,factionTemplate=5,spawns={}},
    [3107]={name="Mountaineer Kadrell",minLevel=10,maxLevel=10,rank=0,factionTemplate=57,spawns={[1429]={60,60}}},
    [7106]={name="Jadefire Rogue",minLevel=50,maxLevel=51,rank=0,spawns={[1448]={30,30,31,31,32,30,70,70}}},
    [7107]={name="Jadefire Felsworn",minLevel=50,maxLevel=51,rank=1,spawns={[1448]={60,60}}},
}
local ids={}
for i=1,2600 do ids[#ids+1]=i end
for _,id in ipairs({5000,9001,14256}) do ids[#ids+1]=id end
local gets=0
local function copy(t) local o={} for k,v in pairs(t) do o[k]=type(v)=="table" and copy(v) or v end return o end
local lib={api=1,version="test-db",
    Get=function(kind,id)
        gets=gets+1
        if kind=="item" then
            local it=fakeItems[id]
            return it and {id=id,name=it.name,questItem=it.questItem or false,sources=copy(it.sources)}
        elseif kind=="npc" then
            local m=fakeNpcs[id]
            return m and copy(m)
        end
    end,
    Ids=function() return ids end,
    Name=function(kind,id) local it=kind=="item" and fakeItems[id] return it and it.name end,
}
atlas.lib,atlas.npcs,atlas.items=lib,fakeNpcs,fakeItems
C_Map={GetMapInfo=function(m) return ({[1429]={name="Elwynn Forest",mapType=3},[1448]={name="Felwood",mapType=3},[999]={name="The Deadmines",mapType=4}})[m] end}

HuntMasterShared=nil
bags={}
LibForeverData=nil
fresh({mobs={},items={},rule="All",mode="Free"})
d.settings.idleMinutes=0
assert(#H.dbDrops(2589)==0 and not H.lfd(),"no library, no database")
LibForeverData=lib
local drops=H.dbDrops(2589)
assert(#drops==6 and drops[1].id=="3105" and drops[1].chance==.9 and drops[3].id=="3104" and drops[6].id=="3100",
    "NPC sources by chance, unknown chances skipped, IDs as strings")
assert(not H.dbFarmable("3105") and not H.dbFarmable("3106") and H.dbFarmable("3107") and H.dbFarmable("3100"),
    "guards of your faction and NPCs without spawns cannot be farmed")
assert(#H.dbDrops(9001)==0,"quest items are skipped")
d.settings.useDatabase=false
assert(#H.dbDrops(14256)==0 and not H.dbMob("7106"),"the setting turns the database off")
d.settings.useDatabase=true
local m=H.dbMob("7107")
assert(m.name=="Jadefire Felsworn" and m.rank==1 and m.map==1448 and not m.dungeon and H.dbMob("3104").dungeon)

-- The index builds in slices across frames, 15 seconds after login when database tooltips are on.
assert(not H.dbReady() and select(3,H.dbProgress())==false)
tick(5)
assert(select(3,H.dbProgress())==false,"not before 15 seconds")
for _=1,11 do tick(1) end
local ready,share,started=H.dbProgress()
assert(started and not ready and share>0 and share<1,"started and part done")
local steps=0
while not H.dbReady() do tick(.02) steps=steps+1 assert(steps<20) end
assert(steps>=2,"spread over frames")
local loot=H.dbLoot("7106")
assert(loot[14256]==.05 and loot[5000]==.01 and loot[9001]==nil)
assert(#H.dbSearch("felc")==1 and H.dbSearch("FELC")[1].id==14256 and #H.dbSearch("fe")==0 and #H.dbSearch("cloth")==2)

-- Drop prior: an ETA from the first kill of a mob you never looted.
d.items={item(14256,10)}
H.action("start")
local s=d.session
killOf("7106")
tick(60) tick(1)
local info=H.dropInfo(d.items[1])
local b=info.best
assert(b.id=="7107" and b.src=="db" and info.db and info.eta and info.eta>0,"database rate gives an ETA before any loot")
assert(info.killsLeft==200,"5% per kill for the mob being killed: 10 / 0.05")
-- After one looted corpse without Felcloth: (0 + 5% × 9.67) / (1 + 9.67).
lootSlots={{money=true,src={"Creature-0-1-2-3-7106-99",10}}}
event("PARTY_KILL",units.player,"Creature-0-1-2-3-7106-99")
event("LOOT_READY") chat("CHAT_MSG_MONEY","You loot 10 Copper") event("LOOT_CLOSED")
tick(1)
local rogue
for _,x in ipairs(H.dropInfo(d.items[1]).sources) do if x.id=="7106" then rogue=x end end
assert(math.abs(rogue.per-.05*(10*29/30)/(1+10*29/30))<1e-9,"the database weight fades with your corpses")
tipLines,tipText=0,""
H.dropTip(GameTooltip,d.items[1],true)
assert(tipText:find("Based on=database 10%: no drops seen yet",1,true) and tipText:find("Jadefire Felsworn 10% db",1,true))
-- Your own corpses take over: 30 saved corpses with Felcloth on half of them.
HuntMasterShared.mobs["7106"]={n=30,looted=30,xp=0,coins=0,hunts=1,items={[14256]={q=15,d=15}},name="Jadefire Rogue"}
H.byItem=nil H.dropReset()
info=H.dropInfo(d.items[1])
assert(info.best.id=="7106" and info.best.src=="you" and not info.db and math.abs(info.best.per-15/31)<1e-9,"30 own corpses outweigh the database")
-- The best mob lives in the open world: the dungeon rat drops more Linen but is not chosen.
local linen=item(2589,5)
assert(H.dropInfo(linen).best.id=="3102" and H.dropInfo(linen).sources[1].id=="3104")
local ids={}
for _,x in ipairs(H.dropInfo({id=2589,item=true,goal=5,n=0,all=true}).sources) do ids[x.id]=true end
assert(ids["3107"] and not ids["3105"] and not ids["3106"],"no friendly guards or target dummies as sources")
H.action("stop")

-- Mob tooltips for mobs no hunt knows.
local function mobTip(npc)
    tipLines,tipText=0,""
    hooks[Enum.TooltipDataType.Unit](GameTooltip,{guid="Creature-0-1-2-3-"..npc.."-1"})
    return tipText
end
local tip=mobTip("7107")
assert(tip:find("HuntMaster=~50c/kill  •  not killed yet",1,true) and tip:find("Felcloth 10%",1,true) and tip:find("db",1,true),"database drops for an unknown mob")
tip=mobTip("7106")
assert(tip:find("HuntMaster=32 kills",1,true) and not tip:find("not killed yet",1,true),"known mobs keep their own lines")
d.settings.tipDatabase=false
assert(mobTip("7107")=="","the setting hides database tooltips")
d.settings.tipDatabase=true
reload()
assert(mobTip("7107")=="","nothing until the index is ready")
d.settings.useDatabase=false
assert(#H.dropInfo(item(14256,3)).sources==1,"database off: only your own mobs")
d.settings.useDatabase=true
TooltipDataProcessor=nil
pass("4.0: LibForeverData reader, sliced index, search, drop prior and its fade, open-world best mob, database tooltips")
end

---------------------------------------------------------------- 24. Atlas: spots, planner, waypoints, map pins, Plan tab (4.0)
do
local lib,fakeNpcs=atlas.lib,atlas.npcs
LibForeverData=lib
local where={map=1448,x=30,y=30}
local inside,secret=false,false
local waypoint,tracked,opened
local level=50
function UnitLevel() return level end
function IsInInstance() return inside end
C_Map.GetBestMapForUnit=function() return secret and "SECRET" or where.map end
C_Map.GetPlayerMapPosition=function() if where.x then return {x=where.x/100,y=where.y/100} end end
C_Map.CanSetUserWaypointOnMap=function(m) return m~=999 end
C_Map.SetUserWaypoint=function(p) waypoint=p end
C_Map.GetWorldPosFromMapPos=function(map,v) return 1,{x=v.x*1000+(map==1429 and 5000 or 0),y=v.y*1000} end
UiMapPoint={CreateFromCoordinates=function(m,x,y) return {m=m,x=x,y=y} end}
C_SuperTrack={SetSuperTrackedUserWaypoint=function(v) tracked=v end}
function CreateVector2D(x,y) return {x=x,y=y} end
function OpenWorldMap(m) opened=m end
-- World map double: the provider draws pins through AcquirePin.
local pins,mapID,mapShown={},1448,true
function CreateFromMixins(...)
    local t={}
    for _,mx in ipairs({...}) do for k,v in pairs(mx) do t[k]=v end end
    return t
end
MapCanvasDataProviderMixin={GetMap=function(self) return self.owningMap end}
WorldMapFrame={
    AddDataProvider=function(self,p) p.owningMap=self self.provider=p end,
    IsShown=function() return mapShown end,
    GetMapID=function() return mapID end,
    GetCanvasScale=function() return 1 end,
    AcquirePin=function(_,tpl,data,x,y) pins[#pins+1]={tpl=tpl,data=data,x=x,y=y} end,
    RemoveAllPinsByTemplate=function() pins={} end,
}
local n=0
local function corpse(npc,drops)
    n=n+1
    local g="Creature-0-1-2-3-"..npc.."-"..(20000+n)
    event("PARTY_KILL",units.player,g)
    lootSlots={{money=true,src={g,500}}}
    for id,qty in pairs(drops or {}) do lootSlots[#lootSlots+1]={link=link(id),src={g,qty}} end
    event("LOOT_READY")
    for id,qty in pairs(drops or {}) do loot(id,qty) end
    chat("CHAT_MSG_MONEY","You loot 5 Silver")
    event("LOOT_CLOSED")
end
HuntMasterShared=nil
bags={}
fresh({mobs={},items={},rule="All",mode="Free"})
d.settings.idleMinutes=0
H.learn("7106","Jadefire Rogue")
assert(WorldMapFrame.provider,"the pin provider is added to the world map")
local pace,assumed=H.usualPace()
assert(pace==120 and assumed,"120 kills/h until a 10-minute hunt is saved")

-- Positions: one per kill, none in an instance or when the game keeps them secret.
H.action("start")
local s=d.session
for i=1,5 do where.x,where.y=30+i%2,30 H.hereReset() corpse("7106",i<=2 and {[14256]=1} or nil) tick(1) end
where.x,where.y=70,70 H.hereReset() corpse("7106") corpse("7106")
inside=true H.hereReset() corpse("7106")
inside=false secret=true issecretvalue=function(v) return v=="SECRET" end H.hereReset() corpse("7106")
secret=false issecretvalue=nil
local total=0
for _,c in pairs(s.cells) do total=total+c[1] end
assert(total==7,"5 + 2 positions; the instance and the secret map are skipped")
local spot=H.spotOf(s)
assert(spot.map==1448 and spot.n==5 and spot.x>=30 and spot.x<=31 and spot.y==30 and spot.mob=="7106","the densest patch")
tick(400)
H.action("stop")
local r=d.history[1]
assert(r.spot and r.spot.n==5 and r.cells==nil,"history keeps the spot, not the positions")
local spots=HuntMasterShared.spots
assert(#spots==1 and spots[1].hunts==1 and spots[1].config and spots[1].kills==9 and spots[1].mobs["7106"]==9 and spots[1].char=="Brute-Realm")
-- A hunt nearby joins the spot; one across the zone is a new spot.
H.action("start")
where.x,where.y=32,31 H.hereReset()
for _=1,6 do corpse("7106",{[14256]=1}) end
tick(700)
H.action("stop")
assert(#spots==1 and spots[1].hunts==2,"within 4% on the same map: one spot")
H.action("start")
where.x,where.y=80,80 H.hereReset()
for _=1,20 do corpse("7106") end
tick(700)
H.action("stop")
assert(#spots==2)
local list=H.spots(1448)
assert(#list==2 and H.spotRates(list[1])>=H.spotRates(list[2]) and H.spotName(list[1])=="Jadefire Rogue")
assert(#H.spots(1429)==0)
H.rebuildShared()
assert(#HuntMasterShared.spots==2 and HuntMasterShared.spots[1].hunts+HuntMasterShared.spots[2].hunts==3,"spots rebuild from history")
H.clearShared()
assert(#HuntMasterShared.spots==0)
H.rebuildShared()
spots=HuntMasterShared.spots
-- Usual pace: the median of hunts of 10 minutes or more (the first lasted under 10).
pace,assumed=H.usualPace()
assert(not assumed and math.abs(pace-(6*3600/700+20*3600/700)/2)<1e-6)

-- Planner: database index, then Find item, value per kill and Best farms.
LibForeverData=nil
assert(#H.findItem(14256,10)==1,"without the database only your own mobs")
LibForeverData=lib
H.dbStart() local guard=0 while not H.dbReady() do tick(.02) guard=guard+1 assert(guard<50,"index never ready") end
local rows=H.findItem(14256,10)
assert(#rows==2)
for _,x in ipairs(rows) do assert(x.level=="50-51" and x.zone=="Felwood" and x.kills==math.ceil(10/x.per-1e-9) and x.dist) end
local own,dbRow
for _,x in ipairs(rows) do if x.id=="7106" then own=x else dbRow=x end end
assert(own.src=="you" and dbRow.src=="db" and dbRow.elite and dbRow.time==dbRow.kills*3600/dbRow.pace and dbRow.pace<own.pace,"an elite you never fought takes longer")
assert(rows[1].time<=rows[2].time,"fastest to the goal first")
rows=H.findItem(2589,5)
local deadmines
for _,x in ipairs(rows) do
    assert(x.id~="3104","dungeon mobs are folded into their dungeon")
    if x.kind=="dungeon" then deadmines=x end
end
assert(deadmines and deadmines.name=="The Deadmines" and deadmines.perRun==.5 and deadmines.runs==10 and deadmines.time==10*1800,
    "one row per dungeon: 50% × 1 spawn a run, 30 minutes a run assumed")
local v,src=H.mobPerKill("7107")
assert(src=="db" and v==50,"10% × 1 × 5s")
v,src=H.mobPerKill("7106")
assert(src=="you" and v>0)
local farms=H.bestFarms({band="near"})
local names={}
for _,x in ipairs(farms) do names[x.id]=true end
assert(names["7106"] and names["7107"] and not names["3102"],"near level 50: Jadefire only")
assert(farms[1].valueHour>=farms[2].valueHour and farms[1].top[1])
H.farmsReset()
farms=H.bestFarms({band="near",solo=true})
for _,x in ipairs(farms) do assert(x.id~="7107","solo skips elites") end
H.farmsReset()
farms=H.bestFarms({band="all"})
names={}
for _,x in ipairs(farms) do names[x.id]=true end
assert(names["3102"] and not names["3104"],"all levels, still no dungeon mobs")
assert(names["3107"] and not names["3105"] and not names["3106"],"no friendly guards or target dummies")
H.farmsReset()
farms=H.bestFarms({band="near",sort="xp"})
assert(farms[1].id=="7106","only mobs you killed have XP per hour")

-- Camps and waypoints.
where.x,where.y=35,35 H.hereReset()
local c=H.camp("7106")
assert(c.map==1448 and c.n==3 and c.total==4 and math.abs(c.x-31)<.01,"the dense group of three, not the lone spawn")
assert(H.goTo("7106") and waypoint.m==1448 and math.abs(waypoint.x-.31)<1e-6 and tracked==true and said("Waypoint: Jadefire Rogue, Felwood"))
waypoint=nil
assert(not H.goTo("3104") and waypoint==nil and said("cannot be set"),"no waypoint inside a dungeon map")
LibForeverData=nil
c=H.camp("7106")
assert(c and c.spot,"without the database: your best spot for it")
LibForeverData=lib

-- Map pins: spots, the preview and the running hunt's targets, on their own map only.
local P=H.mapPins(1448)
local kinds={}
for _,p in ipairs(P) do kinds[p.kind]=(kinds[p.kind] or 0)+1 end
assert(kinds.spot==2 and not kinds.preview and not kinds.target)
assert(#H.mapPins(1429)==0)
H.setPreview("7106","Jadefire Rogue")
kinds={}
for _,p in ipairs(H.mapPins(1448)) do kinds[p.kind]=(kinds[p.kind] or 0)+1 end
assert(kinds.preview==4 and kinds.spot==2)
d.mobs={{id="7107",name="Jadefire Felsworn",goal=10,n=0}}
d.mode="Individual"
H.action("start")
kinds={}
for _,p in ipairs(H.mapPins(1448)) do kinds[p.kind]=(kinds[p.kind] or 0)+1 end
assert(kinds.target==1,"the target's spawn while hunting")
d.settings.mapTargets,d.settings.mapSpots,d.settings.mapPreview=false,false,false
assert(#H.mapPins(1448)==0,"each pin kind has a setting")
d.settings.mapTargets,d.settings.mapSpots,d.settings.mapPreview=true,true,true
local many={}
for i=1,800 do many[i]=i%100 end
fakeNpcs[7199]={name="Swarm",minLevel=50,maxLevel=50,rank=0,spawns={[1448]=many}}
H.setPreview("7199","Swarm")
assert(#H.mapPins(1448)==300,"at most 300 pins")
H.setPreview("7106","Jadefire Rogue")
-- The provider draws them while the map is open, and redraws when they change.
tick(1)
local drawn=#pins
assert(drawn>0 and pins[1].tpl=="HuntMasterPinTemplate" and pins[1].x==.3)
H.setPreview(nil)
assert(#pins<drawn,"the preview is cleared")
-- The map canvas sets OnEnter and OnLeave itself and asserts a new pin has none: the
-- template has no scripts, the mixin has the methods.
local pinXml=io.open("HuntMaster/Map.xml"):read("*a")
assert(not pinXml:find("<Scripts") and not pinXml:find("<OnEnter") and not pinXml:find("<OnLeave"),"no scripts on the pin template")
assert(HuntMasterPinMixin.OnMouseEnter and HuntMasterPinMixin.OnMouseLeave and HuntMasterPinMixin.OnClick)
-- Pins: hover text, scale and clicks.
local pin=make()
for k,fn in pairs(HuntMasterPinMixin) do pin[k]=fn end
pin.Icon=make()
pin.GetMap=function() return WorldMapFrame end
local spotData
for _,p in ipairs(H.mapPins(1448)) do if p.kind=="spot" then spotData=p break end end
pin:OnAcquired(spotData,spotData.x/100,spotData.y/100)
assert(pin.factor>=.8)
tipLines,tipText=0,""
H.pinTip(GameTooltip,spotData)
assert(tipText:find("Jadefire Rogue",1,true) and tipText:find("Value=",1,true) and tipText:find("Hunts=",1,true) and tipText:find("Right-click: waypoint",1,true))
pin:OnClick("LeftButton")
assert(said("Stop the running hunt first"),"no preset while hunting")
H.action("stop")
pin:OnClick("LeftButton")
assert(said("into New Hunt") and #d.mobs==1 and d.mobs[1].id=="7106","the spot's best hunt loads into New Hunt")
waypoint=nil
pin:OnClick("RightButton")
assert(waypoint and waypoint.m==1448)
pin:OnAcquired({kind="target",map=1448,x=60,y=60,id="7107",name="Jadefire Felsworn",size=.6},.6,.6)
waypoint=nil
pin:OnClick("LeftButton")
assert(waypoint and waypoint.x==.6)
H.showOnMap("7107","Jadefire Felsworn")
assert(opened==1448 and H.preview.id=="7107")

-- The Plan tab: Find item, picking, Hunt, Go and Map; Best farms; My spots.
d.mobs,d.items,d.mode={},{},"Free"
tick(2400)
local J=HuntMasterJournal
local pl=J.pages.Plan
SlashCmdList.HUNTMASTER("plan")
assert(pl.shown and J.tabs.Plan.selected and pl.status.text:find("database test-db",1,true))
H.planSearch("cloth")
assert(pl.pick.shown and #pl.pick.data==2,"two items match: pick one")
click(pl.pick.rows[1])
assert(not pl.pick.shown and pl.find.shown and pl.find.data[1])
H.planSearch("felc")
assert(pl.sub.text:find("Felcloth",1,true) and #pl.find.data==2)
assert(not pl.hunt:IsEnabled() or pl.selected()==nil,"nothing selected yet")
click(pl.find.rows[1])
local chosen=pl.selected()
assert(chosen and pl.find.rows[1].sel.shown)
assert(tipOf(pl.find.rows[1]):find("Drop rate=",1,true))
waypoint=nil
click(pl.go) assert(waypoint and waypoint.m==1448)
opened=nil
click(pl.map) assert(opened==1448 and H.preview.id==chosen.id)
d.mobs,d.items={},{}
click(pl.hunt)
assert(#d.items==1 and d.items[1].id==14256 and d.items[1].goal==20 and H.find(chosen.id) and H.find(chosen.id).goal==chosen.kills,"Hunt fills New Hunt")
assert(HuntMasterSetup.shown)
SlashCmdList.HUNTMASTER("plan item:2589")
assert(pl.sub.text:find("Linen Cloth",1,true) and pl.sub.text:find("×5",1,true)==nil)
click(pl.views.buttons[3])
assert(pl.farms.shown and #pl.farms.data>0 and pl.bandSeg.shown and not pl.input.shown)
click(pl.soloCheck)
for _,x in ipairs(pl.farms.data) do assert(not x.elite) end
click(pl.soloCheck)
SlashCmdList.HUNTMASTER("spots")
assert(pl.spots.shown and #pl.spots.data==2 and pl.hunt.text=="Load")
click(pl.spots.rows[1])
d.mobs={}
click(pl.hunt)
assert(#d.mobs==1 and d.mobs[1].id=="7106","Load uses the spot's best hunt")
assert(tipOf(pl.spots.rows[1]):find("Value=",1,true))
assert(pl.spots.rows[1].last.text:find("ago",1,true) and not pl.spots.rows[1].last.text:find("d ago",1,true),"last hunted: elapsed time, not a timestamp")
LibForeverData=nil
H.book("Plan")
assert(pl.status.text:find("install LibForeverData",1,true))
LibForeverData=lib

-- New Hunt: one suggestion for the last item goal no target drops.
local S=HuntMasterSetup
d.mobs,d.items={},{item(14256,10)}
H.refresh()
assert(S.suggest.text:find("Felcloth: ",1,true) and S.sugAdd.shown and S.sug.id=="7106")
click(S.sugAdd)
assert(H.find("7106") and not S.sugAdd.shown,"added: no more suggestion")
d.mobs={}
H.refresh()
click(S.sugPlan)
assert(pl.shown and pl.sub.text:find("Felcloth",1,true))
d.items={}
H.refresh()
assert(S.suggest.text:find("Journal → Plan",1,true))

-- Settings: the Planner page.
H.book("Settings")
local St=J.pages.Settings
click(St.catButtons.Planner)
assert(St.sections.Planner.frame.shown and St.dbNote.text:find("test-db is in use",1,true))
d.settings.useDatabase=false
click(St.sections.Planner.defaults)
assert(d.settings.useDatabase==true)
LibForeverData=nil
click(St.catButtons.Planner)
assert(St.dbNote.text:find("not installed",1,true))
LibForeverData=lib
-- /hm help lists the new commands; the Plan key binding.
SlashCmdList.HUNTMASTER("help")
assert(said("plan [item], spots"))
H.closeBook()
HuntMaster_Binding("plan")
assert(pl.shown)

-- A 3.4 save and a version 1 account database upgrade.
H.action("free")
local old=H.copy(HuntMasterDB)
old.session.cells,old.version=nil,6
HuntMasterShared={version=1,mobs={},seeded={["Brute-Realm"]=true},nodes={},nodeNames={}}
boot(old)
assert(d.version==14 and d.session.cells and next(d.session.cells)==nil and HuntMasterShared.version==7 and HuntMasterShared.spots)
H.action("stop")
LibForeverData,C_Map,UiMapPoint,C_SuperTrack,CreateVector2D,OpenWorldMap=nil,nil,nil,nil,nil,nil
CreateFromMixins,MapCanvasDataProviderMixin,WorldMapFrame,UnitLevel,IsInInstance=nil,nil,nil,nil,nil
lootSlots={}
pass("4.0: positions, spots and merging, usual pace, Find item, Best farms, camps and waypoints, map pins, Plan tab, New Hunt suggestion, Planner settings, upgrade")
end

---------------------------------------------------------------- 25. Dungeon farming: runs, hidden kills and loot, ETAs in runs, dungeons in Plan (4.1)
do
local lib=atlas.lib
items[9100]={"Defias Signet",2000,0,1}
atlas.items[9100]={name="Defias Signet",sources={{kind="npc",id=3104,chance=10}}}
local inst
local function where(i) inst=i event("PLAYER_ENTERING_WORLD") end
local DM={name="The Deadmines",kind="party",ui=999}
function GetInstanceInfo()
    if not inst then return "Elwynn Forest","none",0,"",0,0,false,0 end
    return inst.name,inst.kind,1,"Normal",5,0,false,36
end
function IsInInstance() return inst~=nil end
C_Map={GetBestMapForUnit=function() return inst and inst.ui or 1429 end,
    GetMapInfo=function(m) return ({[1429]={name="Elwynn Forest",mapType=3},[999]={name="The Deadmines",mapType=4}})[m] end}
local money=100000
function GetMoney() return money end
local function earn(n) money=money+n event("PLAYER_MONEY") end
function GetLootSlotInfo(i) return nil,nil,lootSlots[i].qty or 1 end
local function hide(v) return type(v)=="string" and v:find("^SECRET")~=nil end
local n=0
local function guid(npc,copy) n=n+1 return ("Creature-0-1-2-%s-%s-%d"):format(copy or "3",npc,30000+n) end
local function corpse(npc,drops,copy)
    local g=guid(npc,copy)
    event("PARTY_KILL",units.player,g)
    lootSlots={}
    for id,qty in pairs(drops or {}) do lootSlots[#lootSlots+1]={link=link(id),src={g,qty},qty=qty} end
    event("LOOT_READY")
    for id,qty in pairs(drops or {}) do loot(id,qty) end
    event("LOOT_CLOSED")
end
HuntMasterShared=nil
bags={}
LibForeverData=lib
fresh({mobs={},items={},rule="All",mode="Free"})
d.settings.idleMinutes=0
local T,J=HuntMasterTracker,HuntMasterJournal
assert(H.dbPerRun("The Deadmines",9100)==.1 and math.abs(H.runDrops("The Deadmines",9100)-.1)<1e-12,"the database alone: 10% × 1 spawn a run")

-- A run opens on entering a dungeon during a hunt, and only then.
where(DM)
assert(not d.session or #(d.session.runs or {})==0,"no hunt, no run")
where(nil)
H.action("start")
local s=d.session
tick(60)
assert(#s.runs==0 and not T.mini.stats.run.left.shown,"outside: no run line")
where(DM)
local run=H.currentRun(s)
assert(#s.runs==1 and run.name=="The Deadmines" and run.kind=="party" and run.uiMap==999)
H.refresh()
assert(T.mini.stats.run.left.shown and T.mini.stats.run.left.text=="Run 1  •  0 bosses","the run line inside")

-- Kills: every group kill counts for the run; the ledger only knows readable ones.
issecretvalue=hide
for _=1,3 do corpse("3104",{[2589]=1}) tick(20) end
event("PARTY_KILL",units.player,"SECRET-guid")
assert(run.kills==4 and run.hidden==1 and s.hidden==1 and s.ledger["3104"].n==3 and run.copy=="3","three readable kills and one the game hid")
assert(tipOf(T.mini.lines[1].hit):find("Kills the game hid=1",1,true))
-- Bosses: a kill once, not a wipe, not a secret encounter.
event("ENCOUNTER_END",1001,"Edwin VanCleef",1,5,0)
event("ENCOUNTER_END","SECRET",nil,1,5,1)
assert(#run.bosses==0)
event("ENCOUNTER_END",1001,"Edwin VanCleef",1,5,1)
event("ENCOUNTER_END",1001,"Edwin VanCleef",1,5,1)
assert(#run.bosses==1 and run.bosses[1].name=="Edwin VanCleef" and run.bosses[1].at==60)
H.refresh()
assert(T.mini.stats.run.left.text=="Run 1  •  1 boss" and T.mini.stats.run.right.text==H.clock(60))
local tip=tipOf(T.mini.stats.run.hit)
assert(tip:find("The Deadmines  •  run 1",1,true) and tip:find("Edwin VanCleef="..H.clock(60),1,true) and tip:find("1 the game hid",1,true))
assert(run.loot["2589:0"].n==3 and s.loot["2589:0"].n==3,"loot goes to the hunt and the run")

-- Coins: a readable line counts once; a secret line takes the money change, in either order.
chat("CHAT_MSG_MONEY","You loot 5 Silver") earn(500)
assert(s.coins==500 and run.coins==500)
chat("CHAT_MSG_MONEY","SECRET coins") earn(300)
assert(s.coins==800 and run.coins==800,"secret line, then the money")
earn(200) chat("CHAT_MSG_MONEY","SECRET coins")
assert(s.coins==1000,"the money, then the secret line")
wait(3)
earn(70) wait(3) chat("CHAT_MSG_MONEY","SECRET coins")
assert(s.coins==1000,"too far apart: not booked")
event("MERCHANT_SHOW") chat("CHAT_MSG_MONEY","SECRET coins") earn(50) event("MERCHANT_CLOSED")
assert(s.coins==1000,"a sale at a merchant is not loot")
wait(5)
-- Items: an emptied slot counts when its line was secret, never twice.
local g=guid("3104")
event("PARTY_KILL",units.player,g)
lootSlots={{link=link(4306),src={g,3},qty=3}}
event("LOOT_READY") event("LOOT_SLOT_CLEARED",1) chat("CHAT_MSG_LOOT","SECRET loot") event("LOOT_CLOSED")
tick(1) tick(1)
assert(s.loot["4306:0"].n==3 and run.loot["4306:0"].n==3,"the window fills in a secret line")
g=guid("3104")
event("PARTY_KILL",units.player,g)
lootSlots={{link=link(4306),src={g,2},qty=2}}
event("LOOT_READY") event("LOOT_SLOT_CLEARED",1) loot(4306,2) chat("CHAT_MSG_LOOT","SECRET loot of someone else") event("LOOT_CLOSED")
tick(1) tick(1)
assert(s.loot["4306:0"].n==5,"a readable line counts once")
g=guid("3104")
event("PARTY_KILL",units.player,g)
lootSlots={{link=link(4306),src={g,1},qty=1}}
event("LOOT_READY") event("LOOT_SLOT_CLEARED",1) event("LOOT_CLOSED")
tick(1) tick(1)
assert(s.loot["4306:0"].n==5,"no secret line: nothing from the window")
issecretvalue=nil

-- Leaving and coming back: the same run. A reset, a new copy or 30 minutes out: a new one.
where(nil)
assert(run.out and not H.currentRun(s) and run.active==H.runTime(run))
H.refresh()
assert(not T.mini.stats.run.left.shown)
tick(120)
where(DM)
assert(#s.runs==1 and H.currentRun(s)==run,"back after a repair")
tick(60)
where(nil)
chat("CHAT_MSG_SYSTEM","The Deadmines has been reset.")
assert(run.reset)
tick(90)
where(DM)
assert(#s.runs==2,"reset: run 2")
local run2=s.runs[2]
corpse("3104",{[9100]=1})
assert(run2.copy=="3")
tick(300)
corpse("3104",nil,"4")
assert(#s.runs==3 and run2.out and s.runs[3].copy=="4" and s.runs[3].kills==1,"a new copy of the instance: run 3")
tick(300)
where(nil)
wait(1801)
where(DM)
assert(#s.runs==4,"30 minutes out: run 4")
tick(100)
where({name="Warsong Gulch",kind="pvp"})
assert(#s.runs==4 and s.runs[4].out,"battlegrounds are not runs")
d.settings.runs=false
where(DM)
assert(#s.runs==4 and not H.currentRun(s),"runs off")
d.settings.runs=true
where(DM)
assert(#s.runs==4 and H.currentRun(s)==s.runs[4],"back from the battleground: still run 4")
where(nil)
chat("CHAT_MSG_SYSTEM","The Deadmines has been reset.")
where(DM)
assert(#s.runs==5)
d.settings.runLine="Off"
H.refresh()
assert(not T.mini.stats.run.left.shown,"the run line can be turned off")
d.settings.runLine="Auto"

-- Numbers: per run and for the hunt, resets included.
local v,t,perHour=H.runStats(run)
assert(t==run.active and v==H.value({coins=run.coins,loot=run.loot},true).total and perHour==v*3600/t)
local sum=H.runsSummary(s)
assert(sum.n==5 and sum.main=="The Deadmines" and math.abs(sum.perRun*5-sum.value)<1e-6 and sum.bosses==1 and sum.hidden==1)
assert(math.abs(sum.between-(d.elapsed-sum.inside)/5)<1e-6 and sum.perHour)
-- The Runs view in the Journal, and the history label.
H.book("Current")
local C_=J.pages.Current
assert(C_.view.buttons[4].shown)
click(C_.view.buttons[4])
assert(C_.runs.shown and #C_.runs.data==5 and C_.status.text:find("5 runs",1,true) and C_.status.text:find("resets included",1,true))
assert(C_.runs.rows[1].name.text=="The Deadmines" and tipOf(C_.runs.rows[1]):find("Edwin VanCleef",1,true))
-- An item goal on a dungeon drop: runs and time with resets.
d.items={item(9100,3)}
d.items[1].n=1
H.dropReset()
local info=H.dropInfo(d.items[1])
assert(info.dungeon=="The Deadmines" and info.runsLeft==math.ceil(2/info.perRun-1e-9) and info.eta==info.runsLeft*info.runLength and not info.killsLeft)
assert(math.abs(info.perRun-(1+.1*3*(1-5/10))/(5+3*(1-5/10)))<1e-9,"your runs blend with the database")
tipLines,tipText=0,""
H.dropTip(GameTooltip,d.items[1],true)
assert(tipText:find("Per run=",1,true) and tipText:find("Runs left=",1,true) and tipText:find("Best to farm=The Deadmines",1,true)
    and tipText:find("Based on=5 runs of The Deadmines and the database",1,true))
assert(H.dropLeft(d.items[1]):find(info.runsLeft.." runs",1,true))
d.items={}
H.action("stop")
local r=d.history[1]
assert(#r.runs==5 and r.runs[5].out and r.hidden==1)
H.book("History")
assert(J.pages.History.list.rows[1].cells[3].text:find("The Deadmines ×5",1,true),"history names the dungeon")
H.closeBook()

-- The account's dungeons: runs, time with capped gaps, drops, the best hunt as preset.
local e=HuntMasterShared.dungeons["The Deadmines"]
local expect=0
for i,x in ipairs(r.runs) do
    local nx=r.runs[i+1]
    expect=expect+x.active+(nx and math.min(600,math.max(0,nx.start-x.start-x.active)) or 0)
end
assert(e and e.runs==5 and e.seconds==expect and e.drops[2589]==3 and e.drops[9100]==1 and e.drops[4306]==5 and e.bosses==1 and e.config and e.uiMap==999)
local vh,xh,kh,perRun=H.dungeonRates(e)
assert(vh==e.value*3600/e.seconds and perRun==e.value/5)
H.rebuildShared()
local e2=HuntMasterShared.dungeons["The Deadmines"]
assert(e2.runs==5 and e2.seconds==e.seconds,"rebuilt from history")
H.clearShared()
assert(next(HuntMasterShared.dungeons)==nil)
H.rebuildShared()
e=HuntMasterShared.dungeons["The Deadmines"]

-- Plan: one row per dungeon in Find item, your dungeons in Best farms and My spots.
H.farmsReset()
local rows=H.findItem(9100,4)
assert(#rows==1 and rows[1].kind=="dungeon" and rows[1].name=="The Deadmines" and rows[1].src=="mixed" and rows[1].valueHour,"Find item: the dungeon")
local farms=H.bestFarms({band="all"})
local row
for _,x in ipairs(farms) do if x.kind=="dungeon" then row=x end end
assert(row and row.valueHour==vh and row.perRun==perRun)
local pl=J.pages.Plan
SlashCmdList.HUNTMASTER("plan item:9100")
assert(pl.find.rows[1].drop.text:find("/run",1,true) or pl.find.rows[1].drop.text:find("runs",1,true))
click(pl.find.rows[1])
assert(pl.hunt:IsEnabled() and not pl.go:IsEnabled() and pl.map:IsEnabled(),"Go has nowhere to point in a dungeon")
local opened
function OpenWorldMap(m) opened=m end
click(pl.map) assert(opened==999)
d.items,d.mobs={},{}
click(pl.hunt)
assert(#d.items==1 and d.items[1].id==9100 and #d.mobs==0,"Hunt adds the item goal")
SlashCmdList.HUNTMASTER("spots")
local dm
for i,x in ipairs(pl.spots.data) do if x.kind=="dungeon" then dm=i end end
assert(dm and pl.spots.rows[dm].hunts.text=="5 runs")
click(pl.spots.rows[dm])
assert(pl.hunt.text=="Load" and not pl.go:IsEnabled())
d.items,d.mobs={},{}
click(pl.hunt)
assert(d.mode=="Free" and HuntMasterSetup.shown,"Load: the dungeon's best hunt")
H.closeBook()

-- Settings.
H.book("Settings")
local St=J.pages.Settings
click(St.catButtons.Hunting)
d.settings.runs=false
click(St.sections.Hunting.defaults)
assert(d.settings.runs==true)
click(St.catButtons.Tracker)
click(St.runLine.buttons[2]) assert(d.settings.runLine=="Off")
click(St.sections.Tracker.defaults) assert(d.settings.runLine=="Auto")
H.closeBook()

-- A 4.0 save upgrades.
H.action("free")
local old=H.copy(HuntMasterDB)
old.session.runs,old.session.hidden,old.version=nil,nil,7
boot(old)
assert(d.version==14 and d.session.runs and #d.session.runs==0 and d.session.hidden==0)
H.action("stop")
GetInstanceInfo,IsInInstance,C_Map,GetMoney,GetLootSlotInfo,OpenWorldMap,LibForeverData=nil,nil,nil,nil,nil,nil,nil
lootSlots={}
pass("4.1: runs open, continue and split, hidden kills, bosses, coins and loot the game hides, run line, Runs view, values with resets, dungeons, ETAs in runs, Plan, settings, upgrade")
end

---------------------------------------------------------------- 26. Chase and the savings goal (4.2)
do
LibForeverData=atlas.lib
items[9200]={"Hand of Edward",50000,0,1}
atlas.items[9200]={name="Hand of Edward",sources={{kind="npc",id=3100,chance=2}}}
local money=100000
function GetMoney() return money end
local function pay(n) money=money+n event("PLAYER_MONEY") end
function GetLootSlotInfo(i) return nil,nil,lootSlots[i].qty or 1 end
local fighting=false
function InCombatLockdown() return fighting end
local function hide(v) return type(v)=="string" and v:find("^SECRET")~=nil end
local n=0
local function corpse(npc) n=n+1 return ("Creature-0-1-2-3-%s-%d"):format(npc,40000+n) end
-- One loot window: coins and the given items from a corpse, then the chat lines for them.
local function lootCorpse(g,drops)
    lootSlots={{money=true,src={g,20}}}
    for id,q in pairs(drops or {}) do lootSlots[#lootSlots+1]={link=link(id),src={g,q},qty=q} end
    event("LOOT_READY")
    for id,q in pairs(drops or {}) do loot(id,q) end
    event("LOOT_CLOSED")
end
local function count(text)
    local k=0
    for _,p in ipairs(printed) do if p:find(text,1,true) then k=k+1 end end
    return k
end
HuntMasterShared=nil
bags={}
fresh({mobs={},items={},rule="All",mode="Free"})
d.settings.idleMinutes=0
local T,J=HuntMasterTracker,HuntMasterJournal

-- Adding a chase: by ID, link or command, once.
assert(not H.chaseAdd("nonsense") and not H.chaseAdd(nil))
local c=H.chaseAdd(9200)
assert(c and c.name=="Hand of Edward" and c.tries==0 and HuntMasterShared.chases[9200]==c)
local ok,err=H.chaseAdd(link(9200))
assert(not ok and err:find("already a chase",1,true))
SlashCmdList.HUNTMASTER("chase "..link(4306))
assert(HuntMasterShared.chases[4306] and HuntMasterShared.chases[4306].link==link(4306),"the command keeps the link as written")
assert(J.shown and J.pages.Chases.shown,"/hm chase opens Goals")
H.chaseRemove(4306)
assert(not HuntMasterShared.chases[4306])
H.closeBook()

-- Tries: every corpse you loot of a source, with no hunt, once per corpse.
assert(d.state=="setup")
local g=corpse(3100)
lootCorpse(g)
local per=-math.log(1-.02)
assert(c.tries==1 and math.abs(c.miss-per)<1e-12 and c.unknown==0,"a try at 2%")
lootCorpse(g)
assert(c.tries==1,"the same corpse counts once")
lootCorpse(corpse(3102))
assert(c.tries==1,"a mob that does not drop it")
issecretvalue=hide
lootSlots={{money=true,src={"SECRET guid",20}}} event("LOOT_READY") event("LOOT_CLOSED")
issecretvalue=nil
assert(c.tries==1,"a source the game hides")
for _=1,33 do lootCorpse(corpse(3100)) end
assert(c.tries==34 and c.total==34 and c.chars["Brute-Realm"]==34 and c.from["3100"]==34)
-- Luck: the chance by now and the tries left at the best source.
local luck=H.chaseLuck(c)
assert(math.abs(luck.chance-(1-.98^34))<1e-9 and luck.best.id=="3100" and math.abs(luck.best.p-.02)<1e-12)
assert(luck.to50==math.ceil(math.log(2)/per-34-1e-9) and luck.to90==math.ceil(math.log(10)/per-34-1e-9) and luck.hours50)
-- Tooltips: the item and the mobs that drop it.
tipLines,tipText=0,""
H.onItemTip(GameTooltip,{id=9200})
assert(tipText:find("HuntMaster chase=34 tries",1,true))
tipLines,tipText=0,""
assert(H.chaseMobTip(GameTooltip,"3100") and tipText:find("Chase: Hand of Edward=2%",1,true))
tipLines,tipText=0,""
assert(not H.chaseMobTip(GameTooltip,"3102"))
d.settings.chaseTips=false
tipLines,tipText=0,""
H.onItemTip(GameTooltip,{id=9200})
assert(tipText=="","tooltips can be turned off")
d.settings.chaseTips=true

-- During a hunt: the chase line for 10 minutes after a try.
wait(601)
H.action("start")
local s=d.session
H.refresh()
assert(not T.mini.stats.chase.left.shown,"no try this hunt yet")
lootCorpse(corpse(3100))
H.refresh()
assert(T.mini.stats.chase.left.shown and T.mini.stats.chase.left.text=="Chase: Hand of Edward" and T.mini.stats.chase.right.text:find("35 tries",1,true))
local tip=tipOf(T.mini.stats.chase.hit)
assert(tip:find("Chance by now=",1,true) and tip:find("Best source=Defias Bandit",1,true) and tip:find("Tries for 50% / 90%=",1,true))
d.settings.chaseLine="Off"
H.refresh()
assert(not T.mini.stats.chase.left.shown,"the line can be turned off")
d.settings.chaseLine="Auto"
wait(601)
H.refresh()
assert(not T.mini.stats.chase.left.shown,"gone 10 minutes after the last try")
d.settings.chase=false
lootCorpse(corpse(3100))
assert(c.tries==35,"counting off")
d.settings.chase=true
-- Gathering: a vein that has yielded the item is a source, each vein a try.
local veins=0
C_Item.GetItemInfoInstant=function(id) if tonumber(id)==2770 then return id,nil,nil,nil,nil,7,7 end return id,nil,nil,nil,nil,3,0 end
local function vein(gem)
    veins=veins+1
    local o="GameObject-0-1-2-3-1731-"..(900+veins)
    lootSlots={{link=link(2770),src={o,2},qty=2}}
    if gem then lootSlots[2]={link=link(774),src={o,1},qty=1} end
    event("LOOT_READY")
    loot(2770,2)
    if gem then loot(774,1) end
    event("LOOT_CLOSED")
    wait(4)
end
vein(true)
local gem=H.chaseAdd(774)
vein() vein()
assert(gem.tries==2 and gem.from.o1731==2 and gem.miss>0,"veins are tries")
H.chaseRemove(774)
C_Item.GetItemInfoInstant=nil

-- Not a find: a purchase, or an item pushed outside a loot window.
local tries=c.tries
wait(10)
event("MERCHANT_SHOW") loot(9200,1) event("MERCHANT_CLOSED")
wait(5)
loot(9200,1,nil,true)
assert(#c.found==0 and not c.done)
-- The find: in combat it waits, then a message with the try and the luck.
local before=#printed
fighting=true
lootCorpse(corpse(3100),{[9200]=1})
assert(c.done and #c.found==1 and c.found[1].try==tries+1 and c.tries==0 and c.miss==0)
assert(c.found[1].char=="Brute-Realm" and c.found[1].luck and s.chased[1].id==9200 and s.chased[1].try==tries+1)
for i=before+1,#printed do assert(not printed[i]:find("Chase over",1,true),"not in combat") end
fighting=false
event("PLAYER_REGEN_ENABLED")
assert(said("Chase over: ") and said("[Hand of Edward]|h on try "..(tries+1).." (you had a ") and said("chance by now)."))
H.refresh()
assert(not T.mini.stats.chase.left.shown,"a found chase leaves the tracker")
tipLines,tipText=0,""
H.onItemTip(GameTooltip,{id=9200})
assert(tipText:find("found on try "..(tries+1),1,true))
-- Again: the next copy, tries from zero, the find kept.
H.chaseAgain(9200)
assert(not c.done and c.goal==2 and #c.found==1)
c.goal=9
-- A secret loot line: the emptied slot counts, once.
wait(5)
issecretvalue=hide
g=corpse(3100)
lootSlots={{link=link(9200),src={g,1},qty=1}}
event("LOOT_READY") event("LOOT_SLOT_CLEARED",1) chat("CHAT_MSG_LOOT","SECRET line") event("LOOT_CLOSED")
tick(1) tick(1)
issecretvalue=nil
assert(#c.found==2 and c.found[2].try==1,"the loot window fills in a secret line")
-- A readable line and the emptied slot: one find.
wait(5)
g=corpse(3100)
lootSlots={{link=link(9200),src={g,1},qty=1}}
event("LOOT_READY") event("LOOT_SLOT_CLEARED",1) loot(9200,1) chat("CHAT_MSG_LOOT","SECRET someone else") event("LOOT_CLOSED")
tick(1) tick(1)
assert(#c.found==3,"never twice")
-- An item pushed right after a loot window counts.
c.goal=4
wait(5)
lootCorpse(corpse(3100))
loot(9200,1,nil,true)
assert(#c.found==4 and c.done)

-- The savings goal: gold on this character, hours at the net per hour of the last hunts.
H.setSavings("Epic mount",100)
local hist=d.history
d.history={}
for i=1,12 do d.history[i]={id=200+i,seconds=1800,offset=0,value={total=i<=10 and 600000 or 0},spent={},quest=0} end
table.insert(d.history,3,{id=300,seconds=300,offset=0,value={total=9000000},spent={},quest=0})
d.history[1].spent={repair=100000}
local x=H.savings()
local rate=(10*600000-100000)*3600/(10*1800)
assert(x.name=="Epic mount" and x.goal==1000000 and x.have==100000 and x.left==900000 and x.hunts==10)
assert(math.abs(x.rate-rate)<1e-6 and math.abs(x.hours-900000/rate)<1e-9,"short hunts skipped, spending counted")
assert(tipOf(T.mini.lines[3].hit):find("Epic mount=10g / 100g",1,true))
before=#printed
pay(950000)
assert(count("Savings goal reached: Epic mount")==1)
pay(-10000) pay(10000)
assert(count("Savings goal reached")==1,"once per crossing")
pay(-100000) pay(100000)
assert(count("Savings goal reached")==1,"95% exactly is not below it")
pay(-200000) pay(200000)
assert(count("Savings goal reached")==2,"again after falling below 95%")
d.settings.alertSavings=false
pay(-200000) pay(200000)
assert(count("Savings goal reached")==2,"the alert can be turned off")
d.settings.alertSavings=true
H.setSavings("Below",5)
pay(1)
assert(count("Savings goal reached")==2 and d.savings.reached,"no alert for a goal set below your gold")
d.history=hist

-- Journal → Goals: the savings card and the chases.
H.chaseAdd(4306)
H.book("Chases")
local G=J.pages.Chases
assert(G.shown and G.saveName.text=="Below" and G.saveValue.text:find("/",1,true) and G.saveSub.text:find("Reached",1,true))
assert(#G.list.data==2 and G.list.data[1].id==4306 and G.list.data[2].id==9200,"active chases first")
assert(G.list.rows[2].name.text:find("found",1,true) and G.list.rows[2].best.text:find("luckier than",1,true) and G.list.rows[2].to50.text:find("now",1,true))
local rowTip=tipOf(G.list.rows[2])
assert(rowTip:find("Found=",1,true) and rowTip:find("Tries by source",1,true) and rowTip:find("Defias Bandit=",1,true))
click(G.list.rows[2])
assert(G.sel==9200 and G.plan:IsEnabled() and G.again:IsEnabled() and G.remove:IsEnabled(),"Again for a found chase")
click(G.list.rows[1])
assert(G.sel==4306 and not G.again:IsEnabled(),"no Again while chasing")
click(G.remove)
assert(HuntMasterShared.chases[4306] and G.remove.text=="Sure?","remove asks first")
click(G.remove)
assert(not HuntMasterShared.chases[4306])
G.nameBox:SetText("Mount") G.goldBox:SetText("2000")
click(G.setButton)
assert(d.savings.name=="Mount" and d.savings.goal==20000000 and not d.savings.reached)
click(G.clearButton)
assert(d.savings==nil and G.saveName.text:find("No savings goal",1,true))
G.input:SetText(link(4306))
click(G.addButton)
assert(HuntMasterShared.chases[4306] and G.sel==4306)
click(G.plan)
assert(J.pages.Plan.shown,"Plan opens on the item")
-- Plan → Find item → Chase.
H.chaseRemove(4306)
SlashCmdList.HUNTMASTER("plan item:4306")
local pl=J.pages.Plan
assert(pl.chase.shown and pl.chase:IsEnabled())
click(pl.chase)
assert(HuntMasterShared.chases[4306] and J.pages.Chases.shown)
SlashCmdList.HUNTMASTER("plan item:4306")
assert(not pl.chase:IsEnabled(),"already chased")
H.action("stop")
assert(d.history[1].chased and #d.history[1].chased==4)
H.book("History")
assert(J.pages.History.list.rows[1].cells[3].text:find("UI-RaidTargetingIcon_1",1,true),"a find stars the hunt")
assert(tipOf(J.pages.History.list.rows[1]):find("Chase: ",1,true))
H.closeBook()

-- Settings.
H.book("Settings")
local St=J.pages.Settings
click(St.catButtons.Hunting)
d.settings.chase=false
click(St.sections.Hunting.defaults)
assert(d.settings.chase==true)
click(St.catButtons.Tracker)
click(St.chaseLine.buttons[2]) assert(d.settings.chaseLine=="Off")
click(St.sections.Tracker.defaults) assert(d.settings.chaseLine=="Auto")
d.settings.alertChase,d.settings.chaseTips=false,false
click(St.catButtons.Alerts) click(St.sections.Alerts.defaults)
click(St.catButtons.Tooltips) click(St.sections.Tooltips.defaults)
assert(d.settings.alertChase and d.settings.chaseTips)
H.closeBook()

-- Chases are account-wide, kept on reload and by the mob database's rebuild and clear.
reload()
assert(HuntMasterShared.chases[9200].tries==c.tries and #HuntMasterShared.chases[9200].found==4)
H.rebuildShared() H.clearShared()
assert(HuntMasterShared.chases[9200] and HuntMasterShared.chases[4306])
local hand=HuntMasterShared.chases[4306]
hand.goal=1
local names=UnitName
UnitName=function(u) return u=="player" and "Alt" or names(u) end
boot({})
atlas.items[4306]={name="Silk Cloth",sources={{kind="npc",id=3100,chance=30}}}
H.dropReset()
lootCorpse(corpse(3100))
assert(hand.chars["Alt-Realm"]==1 and hand.tries==1,"another character adds to the same chase")
UnitName=names
-- Older saves upgrade.
local old=H.copy(HuntMasterDB)
old.version=8
HuntMasterShared.chases,HuntMasterShared.version=nil,3
boot(old)
assert(d.version==14 and d.savings==nil and HuntMasterShared.version==7 and next(HuntMasterShared.chases)==nil)
GetMoney,GetLootSlotInfo,LibForeverData=nil,nil,nil
function InCombatLockdown() return false end
lootSlots={}
pass("4.2: chases by ID, link and command, tries without a hunt, once per corpse, luck, tooltips, chase line, finds in and after combat, secret lines, again, savings goal and its alert, Goals tab, Plan, History, settings, account-wide, upgrade")
end

---------------------------------------------------------------- 27. Fixes, speed and play improvements (4.3)
do
local hooks={}
TooltipDataProcessor={AddTooltipPostCall=function(kind,fn) hooks[kind]=fn end}
-- Trade Goods (7): 7 metal and stone, 6 leather (Deeprock Salt is a leather good).
local classes={[7912]={7,7},[8150]={7,6},[2318]={7,6},[3858]={7,7}}
items[7912]={"Solid Stone",10,0,20} items[8150]={"Deeprock Salt",50,0,20} items[2318]={"Light Leather",15,0,20}
items[3858]={"Mithril Ore",200,0,20}
C_Item.GetItemInfoInstant=function(id) local c=classes[tonumber(id)] return id,nil,nil,nil,nil,c and c[1],c and c[2] end
function GetLootSlotInfo(i) return nil,nil,lootSlots[i].qty or 1 end
local n=0
local function corpse(npc) n=n+1 local g=("Creature-0-1-2-3-%s-%d"):format(npc,60000+n) event("PARTY_KILL",units.player,g) return g end
local function object(id) n=n+1 return ("GameObject-0-1-2-3-%s-%d"):format(id,60000+n) end
-- One loot window: coins (optional), items from their sources, the chat lines, then close.
local function open(list,money,skipChat)
    lootSlots={}
    if money then lootSlots[1]={money=true,src={money,20}} end
    for _,x in ipairs(list) do lootSlots[#lootSlots+1]={link=link(x.id),src={x.from,x.n},qty=x.n} end
    event("LOOT_READY")
    if not skipChat then for _,x in ipairs(list) do loot(x.id,x.n) end end
    if money then chat("CHAT_MSG_MONEY","You loot 20 Copper") end
    event("LOOT_CLOSED")
end
local function cast() event("UNIT_SPELLCAST_START","player","Cast-9",8613) event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-9",8613) end
HuntMasterShared=nil
bags={}
fresh({mobs={},items={},rule="All",mode="Free"})
d.settings.idleMinutes=0
local T,J=HuntMasterTracker,HuntMasterJournal
H.action("start")
local s=d.session

-- 1. A rock elemental whose first loot is only stone is the mob's drop, not a node.
open({{id=7912,n=1,from=corpse("2736")}})
assert(not s.nodes.m2736 and s.ledger["2736"].looted==1 and s.ledger["2736"].drops[7912]==1 and s.ledger["2736"].items["7912:0"]==1)
wait(4)
open({{id=8150,n=1,from=corpse("2736")}})
assert(not s.nodes.m2736 and s.ledger["2736"].looted==2,"salt alone is a drop too")
-- Looted first, then skinned: a node. A cast then a leather-only corpse: a node.
wait(4)
local g=corpse("3110")
open({},g)
wait(1) cast()
open({{id=2318,n=1,from=g}})
assert(s.nodes.m3110.n==1 and s.ledger["3110"].looted==1 and not s.ledger["3110"].items["2318:0"])
wait(4) cast()
open({{id=2318,n=2,from=corpse("3111")}})
assert(s.nodes.m3111.n==1,"skinned straight after the cast")
-- The cast is over 2 seconds old: a drop.
cast() wait(3)
open({{id=2318,n=1,from=corpse("3112")}})
assert(not s.nodes.m3112 and s.ledger["3112"].drops[2318]==1)
-- The spell that killed it is no gathering cast, even when it ends just before the loot.
wait(4)
event("UNIT_SPELLCAST_START","player","Cast-11",116)
wait(1)
g=corpse("2736")
event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-11",116)
open({{id=7912,n=1,from=g}})
assert(not s.nodes.m2736 and s.ledger["2736"].looted==3,"Frostbolt is not skinning")
-- A loot window that opens before the cast reports success still counts it.
wait(4)
g=corpse("3114")
wait(1)
event("UNIT_SPELLCAST_START","player","Cast-12",8613)
open({{id=2318,n=1,from=g}})
event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-12",8613)
assert(s.nodes.m3114 and s.nodes.m3114.n==1)
-- An interrupted cast never counts.
wait(4)
event("UNIT_SPELLCAST_START","player","Cast-10",8613) event("UNIT_SPELLCAST_INTERRUPTED","player","Cast-10",8613)
event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-10",8613)
open({{id=2318,n=1,from=corpse("3113")}})
assert(not s.nodes.m3113)

-- 4. An item left on one corpse is not booked to it when the same item drops on the next.
wait(4)
open({{id=4306,n=1,from=corpse("3010")}},nil,true)
wait(1)
open({{id=4306,n=1,from=corpse("3011")}})
assert(s.ledger["3011"].items["4306:0"]==1 and not s.ledger["3010"].items["4306:0"],"the newest window claims the item")

-- 5. A big drop whose price was loading counts every stack.
wait(4)
local gem="|cffffffff|Hitem:5003::::::::60:::::::|h[Big Gem]|h|r"
chat("CHAT_MSG_LOOT","You receive loot: "..gem.."x2.")
items[5003]={"Big Gem",150000,0,20}
chat("CHAT_MSG_LOOT","You receive loot: "..gem.."x3.")
assert(s.big[#s.big].n==5 and said("[Big Gem]|hx5"),"two loading and three priced: five")

-- 8. Node names: never for objects you did not gather; a tooltip without a GUID learns the
-- name of the node gathered right after it, then shows its lines by name.
local tip=hooks[Enum.TooltipDataType.Object]
tip(GameTooltip,{guid="GameObject-0-1-2-3-143990-1",lines={{leftText="Mailbox"}}})
assert(not HuntMasterShared.nodeNames.o143990,"a mailbox is no node")
wait(4)
tip(GameTooltip,{lines={{leftText="Mithril Deposit"}}})
open({{id=3858,n=2,from=object(2040)}})
assert(s.nodes.o2040 and HuntMasterShared.nodeNames.o2040=="Mithril Deposit")
tipLines,tipText=0,""
tip(GameTooltip,{lines={{leftText="Mithril Deposit"}}})
assert(tipText:find("HuntMaster=1 gathered",1,true),"a tooltip without a GUID shows the node by its name")
tipLines,tipText=0,""
tip(GameTooltip,{lines={{leftText="Copper Vein"}}})
assert(tipText=="","an unknown name adds nothing")

-- 9. Active time: rates leave out time carried over from an older version.
d.elapsed,s.offset=s.offset+3700,100
assert(H.activeSecs()==d.elapsed-100 and H.activeSecs(s)==H.activeSecs())
s.offset=0

-- 10. Many corpses in one frame: one redraw.
local draws=0
local redraw=H.redraw
H.redraw=function(...) draws=draws+1 return redraw(...) end
lootSlots={}
for i=1,5 do
    local c=("Creature-0-1-2-3-3020-%d"):format(70000+i)
    frame.scripts.OnEvent(frame,"PARTY_KILL",units.player,c)
    lootSlots[#lootSlots+1]={link=link(4306),src={c,1},qty=1}
end
frame.scripts.OnEvent(frame,"LOOT_READY")
for i=1,5 do frame.scripts.OnEvent(frame,"CHAT_MSG_LOOT",("You receive loot: %s."):format(link(4306)),"","","","","","","","","",80000+i) end
assert(draws==0,"nothing drawn inside the frame")
tick(0)
assert(draws==1 and H.allKills(s)>=5,"one redraw for five corpses")
H.redraw=redraw
event("LOOT_CLOSED")

-- 11. The hidden New Hunt window is not drawn.
local Su=HuntMasterSetup
Su:Hide()
Su.ready.text="untouched"
H.refresh()
assert(Su.ready.text=="untouched")

-- 12. Values are kept per hunt: History rows never push out the running hunt's value.
local v1=H.value(s)
H.value({coins=5,loot={}})
assert(H.value(s)==v1,"the running hunt's value stays cached")
H.valueReset()
assert(H.value(s)~=v1)

-- 13. Health changes: threat is read at most every 0.25 seconds per mob.
local probes=0
local threat=UnitDetailedThreatSituation
UnitDetailedThreatSituation=function(...) probes=probes+1 return threat(...) end
units.target="Creature-0-1-2-3-3030-90001"
for _=1,5 do frame.scripts.OnEvent(frame,"UNIT_HEALTH","target") end
assert(probes==2,"player and pet once")
wait(.3)
event("UNIT_HEALTH","target")
assert(probes==4)
UnitDetailedThreatSituation,units.target=threat,nil

-- 17. Reputation, only while hunting, in the XP hover.
chat("CHAT_MSG_COMBAT_FACTION_CHANGE","Your Timbermaw Hold reputation has increased by 25.")
chat("CHAT_MSG_COMBAT_FACTION_CHANGE","Your Timbermaw Hold reputation has increased by 25. (+2.5 bonus)")
chat("CHAT_MSG_COMBAT_FACTION_CHANGE","Your Bloodsail Buccaneers reputation has decreased by 10.")
assert(s.rep["Timbermaw Hold"]==50 and s.rep["Bloodsail Buccaneers"]==-10)
assert(H.repText(s,1)=="Timbermaw Hold +50, +1 more")
d.expanded=nil H.refresh()
local xt=panelOf(T.mini.lines[2].hit)
assert(xt:find("Timbermaw Hold=+50",1,true) and xt:find("Bloodsail Buccaneers=-10",1,true))
H.action("pause")
chat("CHAT_MSG_COMBAT_FACTION_CHANGE","Your Timbermaw Hold reputation has increased by 25.")
assert(s.rep["Timbermaw Hold"]==50,"paused: not counted")
H.action("resume")

-- 18. /hm report: locally, to a channel, a whisper, the last saved hunt.
local sent={}
SendChatMessage=function(text,chan,_,target) sent[#sent+1]={text=text,chan=chan,target=target} end
printed={}
SlashCmdList.HUNTMASTER("report")
assert(said("kills") and said("rep Timbermaw Hold +50") and #sent==0)
SlashCmdList.HUNTMASTER("report party")
assert(sent[1].chan=="PARTY" and sent[1].text:find("^HuntMaster: ") and not sent[1].text:find("|c",1,true))
SlashCmdList.HUNTMASTER("report whisper Bob")
assert(sent[2].chan=="WHISPER" and sent[2].target=="Bob")
SlashCmdList.HUNTMASTER("report whisper")
assert(#sent==2 and said("Whisper to whom"))
SlashCmdList.HUNTMASTER("report bogus")
assert(#sent==2 and said("Use /hm report"))

-- 19. Timeline: kills, XP, coins and items in 5-minute blocks of active time.
-- The five-corpse pull came after the jump to 3700 active seconds: block 13.
local t1=s.timeline[1]
assert(t1.k==10 and t1.c==20 and t1.loot["5003:0"]==5 and s.timeline[13].k==5 and s.timeline[13].loot["4306:0"]==5)
tick(300)
corpse("3040")
assert(s.timeline[14].k==1 and not s.timeline[2],"a new block every 5 minutes")
H.book("Current")
local CJ=J.pages.Current
assert(CJ.view.buttons[5].shown,"Timeline shows from the second block")
click(CJ.view.buttons[5])
assert(CJ.timeline.shown and not CJ.list.shown and CJ.metric.shown and not CJ.status.shown)
assert(CJ.timeline.rows[1].k.text==H.group(t1.k))
click(CJ.metric.buttons[1]) assert(CJ.measure=="Kills")
assert(tipOf(CJ.timeline.rows[1]):find("Kills="..H.group(t1.k),1,true))
click(CJ.view.buttons[1])
H.closeBook()

-- 7. /hm stats with no hunt, 20. /hm diag.
printed={}
SlashCmdList.HUNTMASTER("diag")
assert(said("diagnostics") and said("node names: 1") and said("hunt: running"))

-- 16. Discard: no history entry. Save: one.
local saved=#d.history
H.confirm("stop")
assert(popup.dlg==StaticPopupDialogs.HUNTMASTER_STOP and popup.dlg.button3=="Discard")
popup.dlg.OnAlt(popup.self,popup.data)
assert(d.state=="setup" and #d.history==saved and said("Hunt discarded"))
printed={}
SlashCmdList.HUNTMASTER("stats")
assert(said("No hunt running"))
-- A short hunt with only quest XP is not saved; a longer one, or with the setting off, is.
event("PLAYER_ENTERING_WORLD")
local function questXP(amount) xpNow=xpNow+amount event("PLAYER_XP_UPDATE","player") end
H.action("start")
tick(60) questXP(390)
H.action("stop")
assert(#d.history==saved,"97 seconds and quest XP: not saved")
d.settings.skipShort=false
H.action("start") tick(60) questXP(390) H.action("stop")
assert(#d.history==saved+1)
d.settings.skipShort=true
H.action("start") tick(150) questXP(390) H.action("stop")
assert(#d.history==saved+2,"over two minutes: saved")
-- The saved hunt keeps its timeline and reputation; the report names the last hunt.
H.action("start") tick(200) corpse("3050") tick(200) corpse("3050")
chat("CHAT_MSG_COMBAT_FACTION_CHANGE","Your Timbermaw Hold reputation has increased by 25.")
H.action("stop")
local r=d.history[1]
assert(r.timeline and r.timeline[1].k==1 and r.timeline[2].k==1 and r.rep["Timbermaw Hold"]==25)
printed={}
SlashCmdList.HUNTMASTER("report")
assert(said("last hunt") and said("2 kills"))
H.book("Current",r)
assert(CJ.view.buttons[5].shown,"saved hunts have a timeline")
H.closeBook()
H.book("History")
assert(tipOf(J.pages.History.list.rows[1]):find("Timbermaw Hold=+25 rep",1,true))
H.closeBook()

-- 15. Auto-resume: a reload pauses the hunt until the first fight or loot.
H.action("start")
corpse("3060")
reload()
assert(d.state=="paused" and d.auto=="reload" and said("resumes when you fight or loot"))
tick(5)
assert(d.state=="paused","no auto-resume without a fight")
event("PLAYER_REGEN_DISABLED")
assert(d.state=="running" and not d.auto)
reload()
assert(d.auto=="reload")
open({{id=4306,n=1,from="Creature-0-1-2-3-3060-99999"}})
assert(d.state=="running","looting resumes it too")
d.settings.autoResume=false
reload()
assert(d.state=="paused" and not d.auto and said("Use /hm resume"))
event("PLAYER_REGEN_DISABLED")
assert(d.state=="paused","off: only Resume resumes")
d.settings.autoResume=true
H.action("resume") H.action("stop")

-- 6. The map opens after combat.
local opened
function OpenWorldMap(m) opened=m end
local combat=true
function InCombatLockdown() return combat end
H.openMap(1415)
assert(not opened and said("The map opens after combat"))
combat=false
event("PLAYER_REGEN_ENABLED")
assert(opened==1415)
opened=nil
event("PLAYER_REGEN_ENABLED")
assert(not opened,"once")
OpenWorldMap=nil
function InCombatLockdown() return false end

-- 3. Other languages: XP lines and critters from the client's own formats.
COMBATLOG_XPGAIN_FIRSTPERSON="%s stirbt, Ihr bekommt %d Erfahrung."
COMBATLOG_XPGAIN_EXHAUSTION1="%s stirbt, Ihr bekommt %d Erfahrung. (%s Erfahrung %s Bonus)"
C_CreatureInfo={GetCreatureTypeInfo=function(id) return ({[8]={name="Kleintier"},[12]={name="Haustier"}})[id] end}
UnitCreatureType=function() return "Kleintier" end
boot(H.copy(HuntMasterDB))
local name,xp,rested=H.parseXP("Grauer Wolf stirbt, Ihr bekommt 120 Erfahrung. (+60 Erfahrung Erholt Bonus)")
assert(name=="Grauer Wolf" and xp==120 and rested==60)
name,xp,rested=H.parseXP("Grauer Wolf stirbt, Ihr bekommt 80 Erfahrung.")
assert(name=="Grauer Wolf" and xp==80 and rested==0)
units.target="Creature-0-1-2-3-4075-1"
H.see("target")
assert(d.critters["4075"]==true,"a localized critter type")
COMBATLOG_XPGAIN_FIRSTPERSON,COMBATLOG_XPGAIN_EXHAUSTION1="%2$d Erfahrung von %1$s.",nil
boot(H.copy(HuntMasterDB))
name,xp=H.parseXP("95 Erfahrung von Ebereber.")
assert(name=="Ebereber" and xp==95,"positional formats")
COMBATLOG_XPGAIN_FIRSTPERSON,C_CreatureInfo,UnitCreatureType,units.target=nil,nil,nil,nil
boot(H.copy(HuntMasterDB))
name,xp,rested=H.parseXP("Brute dies, you gain 240 experience. (+120 exp Rested bonus)")
assert(name=="Brute" and xp==240 and rested==120,"English without the global strings")

-- 14. Old auction quotes are dropped at login.
d.quotes={old={at=server-8*86400,price=1},new={at=server-3600,price=2}}
reload()
assert(not d.quotes.old and d.quotes.new)

-- 2. A 4.2 save: corpse "nodes" never looted first go back to their mob, in the hunt and
-- in the account data; real skinning stays, also of empty corpses never opened.
local old={version=9,state="setup",mobs={},items={},serial=3,history={{id=3,seconds=900,start=server,finish=server,xp=0,coins=0,kills=17,
    loot={["7912:0"]={key="7912:0",id=7912,n=1,link=link(7912)},["8150:0"]={key="8150:0",id=8150,n=2,link=link(8150)}},
    ledger={["2736"]={id="2736",name="Greater Rock Elemental",n=10,looted=7,xp=0,rested=0,coins=0,items={["7912:0"]=4},drops={[7912]=4}},
        ["2737"]={id="2737",name="Stone Golem",n=4,looted=2,xp=0,rested=0,coins=0,items={},drops={}},
        ["3110"]={id="3110",name="Ridge Stalker",n=7,looted=7,xp=0,rested=0,coins=0,items={},drops={}},
        ["3120"]={id="3120",name="Mangy Wolf",n=10,looted=4,xp=0,rested=0,coins=0,items={},drops={}}},
    nodes={m2736={key="m2736",kind="skin",n=3,items={["8150:0"]=2,["7912:0"]=1}},m2737={key="m2737",kind="ore",n=2,items={["7912:0"]=2}},
        m3110={key="m3110",kind="skin",n=6,items={["2318:0"]=6}},m3120={key="m3120",kind="skin",n=5,items={["2318:0"]=5}}},value={total=0,lines={}}}}}
HuntMasterShared={version=4,seeded={["Brute-Realm"]=true},mobs={["2736"]={n=10,looted=7,xp=0,coins=0,hunts=1,items={}}},
    nodes={m2736={kind="skin",n=3,hunts=1,items={[8150]=2,[7912]=1}},m3110={kind="skin",n=6,hunts=1,items={[2318]=6}}},
    nodeNames={},spots={},dungeons={},chases={[9300]={id=9300,tries=4,total=4,miss=0,unknown=0,chars={},from={},found={},goal=1}}}
boot(old)
local k=d.history[1].ledger["2736"]
local h=d.history[1]
assert(d.version==14 and not h.nodes.m2736 and not h.nodes.m2737 and h.nodes.m3110 and h.nodes.m3120,"leather from empty corpses stays")
assert(k.looted==10 and k.items["8150:0"]==2 and k.items["7912:0"]==5 and k.drops[8150]==2 and k.drops[7912]==5)
assert(h.ledger["2737"].looted==4 and h.ledger["2737"].items["7912:0"]==2 and h.ledger["3120"].looted==4)
local Sh=HuntMasterShared
assert(not Sh.nodes.m2736 and Sh.nodes.m3110.n==6 and Sh.mobs["2736"].looted==10 and Sh.mobs["2736"].items[8150].q==2)
assert(Sh.chases[9300].tries==4,"chases are kept")
reload()
assert(Sh.mobs["2736"].looted==10,"repaired once")

C_Item.GetItemInfoInstant,GetLootSlotInfo,SendChatMessage,TooltipDataProcessor=nil,nil,nil,nil
lootSlots={}
pass("4.3: gathering casts, node repair, languages, loot left on corpses, big drops, map after combat, node names, active time, one redraw, hidden setup, values per hunt, health throttle, reputation, report, timeline, diag, discard, short hunts, auto-resume, old quotes")
end

---------------------------------------------------------------- 28. Journal fit (4.3.1)
do
bags={}
fresh({mobs={},items={},rule="All",mode="Free"})
-- At the smallest Journal, every Settings column ends above the bottom edge, and the right
-- column above the Defaults button.
d.layout.journal={w=1,h=1}
reload()
local J=HuntMasterJournal
local minH=J.h
assert(minH and minH>=400)
for name,p in pairs(J.pages.Settings.sections) do
    for i,col in ipairs(p.cols) do
        local y=68
        for _,e in ipairs(col) do y=y+e.h end
        local room=i==1 and minH-12 or minH-12-22-6
        assert(y<=room,("Settings %s column %d ends at %d, the room is %d"):format(name,i,y,room))
    end
end
-- Reputation on the Journal line: one faction and how many more, for saved hunts too.
H.action("start")
chat("CHAT_MSG_COMBAT_FACTION_CHANGE","Your Timbermaw Hold reputation has increased by 25.")
chat("CHAT_MSG_COMBAT_FACTION_CHANGE","Your Cenarion Circle reputation has increased by 10.")
H.book("Current")
local sub=J.pages.Current.sub.text
assert(sub:find("rep Timbermaw Hold +25, +1 more",1,true) and not sub:find("Cenarion",1,true),sub)
event("PARTY_KILL",units.player,"Creature-0-1-2-3-3100-91001")
H.closeBook()
H.action("stop")
H.book("Current",d.history[1])
assert(J.pages.Current.sub.text:find("rep Timbermaw Hold +25, +1 more",1,true),"saved hunts show it too")
H.closeBook()
d.layout.journal=nil
pass("4.3.1: Settings fit the smallest Journal, reputation on the Journal line")
end

---------------------------------------------------------------- 29. Character names (4.3.2)
do
-- Forever has no realms: the realm reads "" and UnitName gives first name and surname.
local names,realm=UnitName,GetNormalizedRealmName
local surname="Skullsplit"
UnitName=function(u) if u=="player" then return "Brute",surname end return names(u) end
GetNormalizedRealmName=function() return "" end
local function hunt(id,n) return {id=id,start=1,finish=2,seconds=600,loot={},coins=0,xp=0,kills=n,
    ledger={["4400"]={id="4400",name="Bone Chewer",n=n,looted=n,xp=0,rested=0,coins=0,items={["9300:0"]=2},drops={[9300]=2}}},value={total=0,lines={}}} end
-- 4.3.1 filed this character as "Brute-": its hunts are in the account data already.
HuntMasterShared={version=4,seeded={["Brute-"]=true},mobs={["4400"]={n=5,looted=5,xp=0,coins=0,hunts=1,items={[9300]={q=2,d=2}}}},
    nodes={},nodeNames={},spots={},dungeons={},chases={[9300]={id=9300,tries=3,total=3,miss=0,unknown=0,chars={["Brute-"]=3},from={},found={},goal=1}}}
boot({history={hunt(1,5)},serial=1})
local Sh=HuntMasterShared
assert(Sh.mobs["4400"].n==5,"not added a second time after the update")
assert(H.me()=="Brute Skullsplit",H.me())
-- Tries move to the full name; a namesake is a second character.
H.chaseTry("Creature-0-1-2-3-4400-95001","4400")
local c=Sh.chases[9300]
assert(c.tries==4 and c.chars["Brute Skullsplit"]==4 and c.chars["Brute-"]==nil)
-- After a rebuild, the namesake's hunts are added at its own login.
H.rebuildShared()
assert(Sh.mobs["4400"].n==5)
surname="Axehand"
boot({history={hunt(1,7)},serial=1})
assert(Sh.mobs["4400"].n==12,"a namesake's hunts count too")
H.chaseTry("Creature-0-1-2-3-4400-95002","4400")
assert(c.tries==5 and c.chars["Brute Axehand"]==1 and c.chars["Brute Skullsplit"]==4)
reload()
assert(Sh.mobs["4400"].n==12,"once each")
-- The complete name in one piece is the same character.
UnitName=function(u) if u=="player" then return "Brute Axehand" end return names(u) end
assert(H.me()=="Brute Axehand")
-- No surname known: filed as before.
UnitName=function(u) if u=="player" then return "Brute" end return names(u) end
assert(H.me()=="Brute-")
assert(H.charName("Brute-")=="Brute" and H.charName("Brute-Realm")=="Brute" and H.charName("Brute Axehand")=="Brute Axehand")
UnitName,GetNormalizedRealmName=names,realm
pass("4.3.2: characters with the same first name are kept apart")
end

---------------------------------------------------------------- 30. Coach (5.0)
do
local near=function(a,b) return math.abs(a-b)<1e-6 end
local level,maxed=50,false
UnitLevel=function() return level end
local lib,fakeNpcs=atlas.lib,atlas.npcs
fakeNpcs[7150]={name="Felwood Wolf",minLevel=50,maxLevel=50,rank=0,spawns={[1448]={40,40,41,40,40,41}}}
fakeNpcs[7151]={name="Felwood Bear",minLevel=50,maxLevel=51,rank=0,spawns={[1448]={42,40}}}
fakeNpcs[7152]={name="Felwood Giant",minLevel=50,maxLevel=50,rank=1,spawns={[1448]={44,40}}}
local where={map=1448,x=40,y=40}
IsInInstance=function() return false,"none" end
C_Map={GetMapInfo=function(m) return ({[1448]={name="Felwood",mapType=3},[1429]={name="Elwynn Forest",mapType=3},[1500]={name="Far Isle",mapType=3}})[m] end,
    GetBestMapForUnit=function() return where.map end,GetPlayerMapPosition=function() return {x=where.x/100,y=where.y/100} end,
    CanSetUserWaypointOnMap=function() return true end,SetUserWaypoint=function(p) where.way=p end,
    GetWorldPosFromMapPos=function(map,v) return map==1500 and 2 or 1,{x=v.x*1000+(map==1429 and 5000 or 0),y=v.y*1000} end}
UiMapPoint={CreateFromCoordinates=function(m,x,y) return {m=m,x=x,y=y} end}
C_SuperTrack={SetSuperTrackedUserWaypoint=function() end}
CreateVector2D=function(x,y) return {x=x,y=y} end
LibForeverData=lib
HuntMasterShared=nil
bags={}

-- Every kill is timed: active seconds since the last one, a break counts for 2 minutes.
fresh({mobs={},items={},rule="All",mode="Free"})
d.settings.idleMinutes,d.settings.skipShort=0,false
H.action("start")
local n=0
local function slay(npc) n=n+1 event("PARTY_KILL",units.player,"Creature-0-1-2-3-"..npc.."-"..(500000+n)) end
tick(30) slay("7150") tick(20) slay("7150") tick(60) slay("7151") tick(500) slay("7151")
H.action("pause") tick(300) H.action("resume") tick(10) slay("7150")
local L=d.session.ledger
assert(L["7150"].tn==3 and near(L["7150"].ts,60) and L["7151"].tn==2 and near(L["7151"].ts,180),"capped, and paused time is free")
H.action("stop")
assert(d.history[1].lastKill==nil and d.pace["7150"].n==3 and d.pace["7150"].s==60 and d.pace["7150"].lv==50)

-- The estimate: this mob, then mobs like it, then your usual pace; an elite takes longer.
d.history={}
d.pace={["7150"]={n=20,s=600,lv=50}}
H.farmsReset()
local pace,src=H.mobPace("7150")
assert(near(pace,120) and src=="you")
pace,src=H.mobPace("7151")
assert(near(pace,120) and src=="usual","20 kills of a similar mob are too few")
d.pace["7150"]={n=40,s=800,lv=50}
H.farmsReset()
pace,src=H.mobPace("7151")
assert(near(pace,180) and src=="like","a mob like one you know")
pace,src=H.mobPace("7152")
assert(near(pace,40) and src=="usual","an elite never fought: three times as long")
level=58
pace,src=H.mobPace("7150")
assert(src~="you","8 levels later the old pace is gone")
H.absorbPace({ledger={["7150"]={n=2,tn=2,ts=10}}},58)
assert(d.pace["7150"].n==2 and d.pace["7150"].lv==58,"and starts over")
level=50
d.pace={["7150"]={n=300,s=6000,lv=50}}
H.absorbPace({ledger={["7150"]={n=100,tn=100,ts=1000}}},50)
assert(d.pace["7150"].n==300 and near(d.pace["7150"].s,5250),"about 300 kills are remembered: new hunts weigh more")

-- A version 10 save: old hunts split their time by share of kills.
local function old(id,kills,secs,extra)
    local r={id=id,start=1,finish=server,seconds=secs,loot={},coins=0,xp=0,kills=0,ledger={},value={total=0,lines={}},offset=0}
    for k,v in pairs(kills) do r.kills=r.kills+v r.ledger[k]={id=k,name="N"..k,n=v,looted=v,xp=0,rested=0,coins=0,items={},drops={}} end
    for k,v in pairs(extra or {}) do r[k]=v end
    return r
end
boot({version=10,serial=3,settings={alertSpot=true},history={old(1,{["7150"]=30,["7151"]=10},1200),old(2,{["7150"]=5},300),old(3,{["7150"]=50},1500,{runs={{name="X",start=1}}})}})
assert(d.version==14 and d.pace["7150"].n==30 and near(d.pace["7150"].s,900) and d.pace["7151"].n==10,"short hunts and dungeons are left out")
assert(d.settings.alertSpot==nil and d.settings.alertMove==true and d.settings.moveLine=="Auto" and d.coach.minutes==60 and d.coach.want=="Gold")
assert(next(HuntMasterShared.deaths)==nil)

-- The Coach ranks by what the time allows, the trip included.
local function spot(map,x,y,seconds,gold,mobs,extra)
    local e={map=map,x=x,y=y,w=50,hunts=2,seconds=seconds,value=gold*10000*seconds/3600,xp=0,kills=100,last=server,zone=C_Map.GetMapInfo(map).name,mobs=mobs,rate=gold*10000}
    for k,v in pairs(extra or {}) do e[k]=v end
    table.insert(HuntMasterShared.spots,e)
    return e
end
HuntMasterShared=nil
LibForeverData=nil
fresh({mobs={},items={},rule="All",mode="Free"})
assert(#H.coach({minutes=60,want="Gold"})==0,"nothing known, nothing suggested")
level=45
local here=spot(1448,41,40,7200,20,{["7150"]=50})
local far=spot(1429,50,50,7200,24,{["7151"]=50})
H.farmsReset()
local rows=H.coach({minutes=30,want="Gold"})
assert(#rows==2 and rows[1].spot==here and rows[1].rate==200000 and rows[1].src=="you" and rows[1].travel<60,"a near spot beats a slightly better one far away")
local trip=H.travel(1429,50,50)
assert(near(rows[2].travel,trip) and trip>400 and near(rows[2].total,rows[2].rate*(1800-trip)/3600))
assert(H.coach({minutes=120,want="Gold"})[1].spot==far,"two hours are worth the trip")
assert(H.coach({minutes=0,want="Gold"})[1].spot==far,"with no limit the better rate wins")
level=39
assert(H.travel(1429,50,50)>trip*1.5,"slower on foot")
level=45
local isle=spot(1500,50,50,7200,90,{["7150"]=50})
H.farmsReset()
rows=H.coach({minutes=60,want="Gold"})
assert(rows[1].spot==isle and rows[1].travel==nil and rows[1].far and H.travelText(rows[1])=="another continent" and near(rows[1].total,900000*3000/3600),"no guessed time, 10 minutes assumed")
table.remove(HuntMasterShared.spots)
-- A short visit is worth less than it looks; under 10 minutes it is not suggested.
local lucky=spot(1448,42,40,1200,90,{["7151"]=5})
HuntMasterShared.mobs["7151"]={n=40,looted=40,xp=4000,coins=40000,hunts=1,items={},name="Felwood Bear"}
H.farmsReset()
assert(near(H.spotRate(lucky,"Gold"),900000/3+2/3*1000*(H.mobPace("7151"))),"blended with what its mob is worth")
lucky.seconds=300 H.farmsReset()
for _,x in ipairs(H.coach({minutes=60,want="Gold"})) do assert(x.spot~=lucky) end
table.remove(HuntMasterShared.spots)
-- XP wants XP; an item its drop rate.
here.xp,far.xp=20000,90000
H.farmsReset()
assert(H.coach({minutes=120,want="XP"})[1].spot==far)
HuntMasterShared.mobs["7151"].items[2589]={q=20,d=20}
H.byItem=nil H.farmsReset() H.dropReset()
rows=H.coach({minutes=60,want="Item",item=2589,goal=30})
assert(rows[1] and rows[1].kind=="mob" and rows[1].id=="7151" and rows[1].basis:find("your loot",1,true) and rows[1].goalTime)

-- Using one fills New Hunt; the timer is your time. Never over a running hunt.
d.coach={minutes=60,want="Item",item={id=2589,name="Linen Cloth"},goal=30}
assert(H.coachUse(rows[1])==nil)
assert(d.items[1].id==2589 and d.items[1].goal==30 and d.minutes==60 and d.rule=="Loot" and d.mobs[1].id=="7151" and not H.validate())
H.action("start")
assert(H.coachUse(rows[1]):find("Stop the running hunt",1,true))
H.action("stop")
d.coach={minutes=30,want="Gold"}
here.config={mobs={{id="7150",name="Felwood Wolf",goal=10,n=0}},items={},mode="Free",goal=10,rule="All",minutes=0}
H.farmsReset()
assert(H.coachUse(H.coach(H.coachAsk())[1])==nil and d.mobs[1].id=="7150" and d.minutes==30 and d.rule=="Time" and here.config.minutes==0)

-- Plan → Coach and the line in New Hunt.
d.mobs,d.items,d.minutes,d.rule={},{},0,"All"
SlashCmdList.HUNTMASTER("coach")
local pl=HuntMasterJournal.pages.Plan
assert(pl.view=="Coach" and pl.cards[1].shown and pl.cards[2].shown and not pl.hunt.shown and not pl.find.shown and not pl.input.shown)
assert(pl.cards[1].total.text:find("~",1,true) and pl.cards[1].per.text=="in 30m",pl.cards[1].per.text)
click(pl.timeSeg.buttons[4])
assert(d.coach.minutes==0 and pl.cards[1].per.text=="an hour" and pl.cards[1].value.spot==far)
where.way=nil
click(pl.cards[1].go) assert(where.way.m==1429)
assert(tipOf(pl.cards[1]):find("Distance=",1,true))
click(pl.wantSeg.buttons[3])
assert(pl.input.shown and pl.none.shown and not pl.cards[1].shown and pl.none.text:find("Drag an item",1,true))
H.planSearch("item:2589")
assert(pl.view=="Coach" and d.coach.item.id==2589 and pl.cards[1].shown and pl.cards[1].value.id=="7151")
click(pl.views.buttons[2])
assert(pl.find.shown and pl.hunt.shown and not pl.cards[1].shown and not pl.timeSeg.shown)
click(pl.views.buttons[1]) click(pl.wantSeg.buttons[1]) click(pl.timeSeg.buttons[1])
click(pl.cards[1].use)
local Su=HuntMasterSetup
assert(Su.shown and d.mobs[1].id=="7150" and d.minutes==30)
H.refresh()
assert(Su.coach.shown and Su.coach.count.text=="1/2" and Su.coach.text.text:find("Coach",1,true) and Su.mobs.count==3)
local first=Su.coach.value
click(Su.coach.next) assert(Su.coach.count.text=="2/2" and Su.coach.value~=first)
click(Su.coach.next) assert(Su.coach.value==first)
click(Su.coach.prev) assert(Su.coach.count.text=="2/2")
d.settings.coachLine=false H.applySettings()
assert(not Su.coach.shown and Su.mobs.count==4,"off: the lists get the room")
d.settings.coachLine=true H.applySettings()
assert(Su.coach.shown and Su.mobs.count==3)
H.closeBook()

-- Stay or move: 15 minutes at 4g/h here, 24g/h over there.
d.mobs,d.items,d.minutes,d.rule,d.mode={},{},0,"All","Free"
d.coach={minutes=60,want="Gold"}
d.settings.idleMinutes=0
level=45
where.x,where.y=41,40
here.value=40000*2 H.farmsReset() H.moveReset()
local fight=true
InCombatLockdown=function() return fight end
local function count(text) local k=0 for _,p in ipairs(printed) do if p:find(text,1,true) then k=k+1 end end return k end
H.action("start")
local T=HuntMasterTracker
local function farm(minutes,copper) for _=1,minutes do tick(60) slay("7150") if copper>0 then chat("CHAT_MSG_MONEY","You loot "..copper.." Copper") end end end
farm(18,700)
assert(not H.moveShown(),"not in the first 20 minutes")
farm(5,700)
assert(H.moveShown() and T.mini.move.hit.shown and T.mini.move.left.text:find("→",1,true) and T.mini.move.right.text:find("24g/h",1,true),T.mini.move.right.text)
assert(count("Your spot")==0,"the message waits for the end of the fight")
fight=false event("PLAYER_REGEN_ENABLED")
assert(count("Your spot Felwood Bear")==1 or count("Your spot")==1)
farm(5,700)
assert(count("Your spot")==1,"said once")
assert(tipOf(T.mini.move.hit):find("Here, last 15 minutes=",1,true))
assert(tipOf(T.mini.stats.earned.hit):find("Better spot=",1,true),"also in the value hover")
where.way=nil
T.mini.move.hit.scripts.OnClick(T.mini.move.hit,"LeftButton")
assert(where.way.m==1429)
d.expanded=true H.refresh()
assert(T.move.hit.shown and T.move.left.shown)
d.expanded=nil H.refresh()
d.settings.moveLine="Off" H.refresh()
assert(not T.mini.move.hit.shown)
d.settings.moveLine="Auto" H.refresh()
-- 24g/h less the trip is about 21g/h: from 20g/h here the line goes, and says nothing new.
farm(20,3300)
assert(not H.moveShown() and not T.mini.move.hit.shown,"gone once here is as good")
farm(20,700)
assert(H.moveShown() and count("Your spot")==2,"a new crossing says it again")
T.mini.move.hit.scripts.OnClick(T.mini.move.hit,"RightButton")
assert(not H.moveShown() and not T.mini.move.hit.shown)
farm(3,700)
assert(not H.moveShown(),"hidden for this hunt")
H.action("stop")
-- Not while an item goal or a kill goal is open, nor for a spot known for under 30 minutes.
H.moveReset()
d.items={item(2589,500)}
H.action("start") farm(25,700)
assert(not H.moveShown(),"you are here for the item")
H.action("stop")
d.items={} far.seconds=1500 far.value=240000*1500/3600
H.farmsReset()
H.action("start") farm(25,700)
assert(not H.moveShown())
far.seconds,far.value=7200,480000
H.action("stop")
InCombatLockdown=nil

-- Self-Found: vendor prices only, spots valued again from their mobs.
local self,hard=false,false
C_PlayerInfo={IsSelfFoundActive=function() return self end}
C_GameRules={IsHardcoreActive=function() return hard end}
tick(11)
local a=H.spotRates(far)
assert(a==240000)
self=true tick(11)
assert(H.selfFound() and near(H.spotRates(far),50*H.mobPerKill("7151")/2),"not the saved total")
C_PlayerInfo.IsSelfFoundActive=function() error("boom") end
tick(11)
assert(not H.selfFound(),"a failing call means no")
self=false C_PlayerInfo=nil

-- Where you died fighting: the mobs on you, once each; not the one you only looked at.
units.target="Creature-0-1-2-3-7151-900001"
UnitAffectingCombat=function() return true end
H.learn("7151","Felwood Bear")
tick(1)
units.target=nil
tick(1)
event("PLAYER_DEAD")
assert(HuntMasterShared.deaths["7151"].n==1 and H.deathsTo("7151")==1 and H.deathsTo("7150")==0)
tick(20)
event("PLAYER_DEAD")
assert(H.deathsTo("7151")==1,"nothing on you: nothing is blamed")
tipLines,tipText=0,""
assert(H.deathTip(GameTooltip,"7151"))
H.farmsReset()
local seen
for _,x in ipairs(H.coach({minutes=120,want="Gold"})) do if x.spot==far then seen=x end end
assert(seen and seen.deaths==1)
d.settings.deaths=false
assert(H.deathsTo("7151")==0)
d.settings.deaths=true
-- Hardcore: such a spot is not suggested, a dungeon once a day, and the hunt is saved at death.
hard=true H.farmsReset()
for _,x in ipairs(H.coach({minutes=120,want="Gold"})) do assert(x.spot~=far and x.id~="7151") end
table.insert(d.history,1,old(90,{},1000,{runs={{name="The Deadmines",start=server-3600}}}))
assert(H.dungeonLocked("The Deadmines") and not H.dungeonLocked("Elsewhere"))
d.history[1].runs[1].start,d.history[1].finish=server-90000,server-90000
assert(not H.dungeonLocked("The Deadmines"),"a day later")
table.remove(d.history,1)
H.action("start") tick(60) slay("7150")
local saved=#d.history
event("PLAYER_DEAD")
assert(d.state=="setup" and #d.history==saved+1 and d.history[1].outcome=="Died" and said("Your last hunt is saved"))
hard=false
H.rebuildShared()
assert(H.deathsTo("7151")==1,"a rebuild keeps them") 
H.clearShared()
assert(H.deathsTo("7151")==0)

-- Dungeons: as many runs as the time allows, at least one; one a day on Hardcore.
HuntMasterShared.spots={}
HuntMasterShared.dungeons["Stone Vault"]={name="Stone Vault",kind="party",runs=10,seconds=18000,value=1200000,xp=0,kills=500,bosses=20,drops={},last=server,uiMap=1448}
H.farmsReset()
local dun=H.coach({minutes=60,want="Gold"})[1]
assert(dun.kind=="dungeon" and dun.runs==2 and near(dun.total,240000) and dun.place==nil and dun.basis:find("your 10 runs",1,true),dun and dun.basis)
tipLines,tipText=0,"" H.coachTip(GameTooltip,dun)
assert(tipText:find("Runs=2",1,true))
assert(H.coach({minutes=120,want="Gold"})[1].runs==4 and #H.coach({minutes=10,want="Gold"})==0,"no time for a run")
d.coach={minutes=60,want="Gold"}
SlashCmdList.HUNTMASTER("coach")
assert(pl.cards[1].name.text:find("×2",1,true) and pl.cards[1].go.text=="Map")
H.closeBook()
hard=true H.farmsReset()
assert(H.coach({minutes=120,want="Gold"})[1].runs==1)
hard=false H.farmsReset()

-- Settings: each has its control, and Defaults restores it.
H.book("Settings")
local St=HuntMasterJournal.pages.Settings
for page,keys in pairs({Tracker={"moveLine"},Alerts={"alertMove"},Planner={"coachLine"},Tooltips={"deaths"}}) do
    for _,k in ipairs(keys) do
        d.settings[k]=k=="moveLine" and "Off" or false
        click(St.catButtons[page]) click(St.sections[page].defaults)
        assert(d.settings[k]==H.DEFAULTS[k],k)
    end
end
H.closeBook()
fakeNpcs[7150],fakeNpcs[7151],fakeNpcs[7152]=nil,nil,nil
UnitLevel,IsInInstance,C_Map,UiMapPoint,C_SuperTrack,CreateVector2D,LibForeverData,C_GameRules,UnitAffectingCombat=nil,nil,nil,nil,nil,nil,nil,nil,nil
pass("5.0: pace per mob, its estimates and upgrade; Coach ranking, page and New Hunt line; stay or move; Self-Found, deaths, Hardcore; settings")
end

---------------------------------------------------------------- 31. Better spots, herbs and ore, recap, spot trial (5.1)
do
local near=function(a,b,e) return math.abs(a-b)<(e or 1e-6) end
local level=50
UnitLevel=function() return level end
local fakeNpcs=atlas.npcs
fakeNpcs[7150]={name="Felwood Wolf",minLevel=50,maxLevel=50,rank=0,spawns={[1448]={40,40,41,40,40,41},[1429]={10,10,10,11,11,10,10,10}}}
fakeNpcs[7151]={name="Felwood Bear",minLevel=50,maxLevel=51,rank=0,spawns={[1448]={60,60}}}
local objects={[1731]={name="Copper Vein",spawns={[1448]={20,20,21,20,20,21}}}}
local lib=setmetatable({Get=function(kind,id)
    if kind=="object" then return objects[id] end
    return atlas.lib.Get(kind,id)
end},{__index=atlas.lib})
local classes={[2770]={7,7},[2318]={7,6},[6303]={7,8}}
items[2770]={"Copper Ore",100,0,20} items[2318]={"Light Leather",15,0,20}
C_Item.GetItemInfoInstant=function(id) local c=classes[tonumber(id)] return id,nil,nil,nil,nil,c and c[1],c and c[2] end
local where={map=1448,x=40,y=40}
local inst
IsInInstance=function() return inst~=nil,inst and "party" or "none" end
C_Map={GetMapInfo=function(m) return ({[1448]={name="Felwood",mapType=3},[1429]={name="Elwynn Forest",mapType=3},[999]={name="The Deadmines",mapType=4}})[m] end,
    GetBestMapForUnit=function() return where.map end,GetPlayerMapPosition=function() return {x=where.x/100,y=where.y/100} end,
    CanSetUserWaypointOnMap=function() return true end,SetUserWaypoint=function(p) where.way=p end,
    GetWorldPosFromMapPos=function(map,v) return 1,{x=v.x*1000+(map==1429 and 5000 or 0),y=v.y*1000} end}
UiMapPoint={CreateFromCoordinates=function(m,x,y) return {m=m,x=x,y=y} end}
C_SuperTrack={SetSuperTrackedUserWaypoint=function() end}
CreateVector2D=function(x,y) return {x=x,y=y} end
GetRealZoneText=function() return "Felwood" end
LibForeverData=nil
HuntMasterShared=nil
bags={}
local function count(text) local k=0 for _,p in ipairs(printed) do if p:find(text,1,true) then k=k+1 end end return k end
local function lootOf(list)
    local out={}
    for id,q in pairs(list) do out[id..":0"]={id=id,key=id..":0",suffix=0,n=q,link=link(id)} end
    return out
end
-- A saved hunt: kills {npc=n}, items {id=n}.
local function saved(id,kills,drops,secs,extra)
    local r={id=id,start=1,finish=server-id,seconds=secs,offset=0,loot=lootOf(drops),coins=1000,xp=500,kills=0,ledger={},nodes={},mode="Free",
        zone="Felwood",config={mobs={},items={},mode="Free",rule="All",minutes=0,goal=10}}
    for k,v in pairs(kills) do r.kills=r.kills+v r.ledger[k]={id=k,name="N"..k,n=v,looted=v,xp=10*v,rested=0,coins=0,items={},drops={}} end
    local total=r.coins
    for i,q in pairs(drops) do total=total+items[i][2]*q end
    r.allKills=r.kills
    r.value={total=total,lines={}}
    for k,v in pairs(extra or {}) do r[k]=v end
    return r
end
local function at(x,y) return {map=1448,x=x,y=y,n=50,mob="7150"} end

-- A version 5 save: the spot's old value becomes its loot, once, and follows today's prices.
local h1=saved(1,{["7150"]=30},{[2589]=100},3600,{spot=at(40,40)})
local h2=saved(2,{["7150"]=20},{[2589]=50},3600,{spot=at(41,40),nodes={o1731={key="o1731",kind="ore",n=12,items={["2770:0"]=24}}}})
local v5={version=5,mobs={},seeded={["Brute-Realm"]=true},nodes={o1731={kind="ore",n=12,hunts=1,items={[2770]=24}}},nodeNames={},dungeons={},chases={},deaths={},
    spots={{map=1448,x=40.5,y=40,w=100,hunts=3,seconds=10800,value=h1.value.total+h2.value.total+7000,xp=0,kills=90,mobs={["7150"]=90},last=server,zone="Felwood"}}}
HuntMasterShared=v5
boot({version=11,serial=2,history={h1,h2},pace={}})
local sp=HuntMasterShared.spots[1]
assert(HuntMasterShared.version==7 and d.version==14 and d.settings.recap and d.settings.alertTrial)
assert(near(sp.value,7000) and sp.coins==2000 and sp.loot[2589]==150,"what no saved hunt explains keeps its old value")
local before=H.spotRates(sp)
assert(near(before,(7000+2000+150*13)/3))
assert(HuntMasterShared.nodes.o1731.tn==12 and HuntMasterShared.nodes.o1731.secs==3600)
reload()
sp=HuntMasterShared.spots[1]
assert(near(sp.value,7000) and sp.loot[2589]==150 and HuntMasterShared.nodes.o1731.tn==12,"only once")
items[2589][2]=113 H.worthReset() H.farmsReset()
assert(near(H.spotRates(sp),(9000+150*113)/3),"a new price moves the spot")
items[2589][2]=13 H.worthReset() H.farmsReset()
-- A second character converts its own hunts only.
UnitName=function() return "Other" end
HuntMasterShared.seeded["Other-Realm"]=true
HuntMasterShared.spots[1].value=HuntMasterShared.spots[1].value+h1.value.total
boot({version=11,serial=1,history={saved(1,{["7150"]=30},{[2589]=100},3600,{spot=at(40,40)})},pace={}})
assert(near(HuntMasterShared.spots[1].value,7000) and HuntMasterShared.spots[1].loot[2589]==250)
UnitName=function() return "Brute" end

-- Deleting a hunt leaves the account data as it was before the hunt.
local function state()
    local Sh=HuntMasterShared
    local out={}
    for id,m in pairs(Sh.mobs) do out["m"..id]=m.n..":"..m.looted..":"..m.xp..":"..m.hunts for i,x in pairs(m.items) do out["m"..id.."i"..i]=x.q..":"..x.d end end
    for k,m in pairs(Sh.nodes) do out["n"..k]=m.n..":"..m.hunts..":"..(m.tn or 0)..":"..(m.secs or 0) for i,q in pairs(m.items) do out["n"..k.."i"..i]=q end end
    for i,s in ipairs(Sh.spots) do
        out["s"..i]=table.concat({s.map,s.x,s.y,s.hunts,s.seconds,s.value,s.coins or 0,s.xp,s.kills,s.last or 0,s.rate or 0},":")
        for iid,q in pairs(s.loot or {}) do out["s"..i.."i"..iid]=q end
        for id,q in pairs(s.mobs) do out["s"..i.."m"..id]=q end
    end
    for k,e in pairs(Sh.dungeons) do
        out["d"..k]=table.concat({e.runs,e.seconds,e.value,e.xp,e.kills,e.bosses,e.best and e.best.value or 0,e.rate or 0},":")
        for iid,q in pairs(e.drops) do out["d"..k.."i"..iid]=q end
    end
    return out
end
local function same(a,b)
    for k,v in pairs(a) do if b[k]~=v then return false,k.." "..tostring(v).." became "..tostring(b[k]) end end
    for k,v in pairs(b) do if a[k]==nil then return false,k.." is new: "..tostring(v) end end
    return true
end
HuntMasterShared=nil
local function run(value) return {name="The Deadmines",kind="party",uiMap=999,start=100,active=900,bosses={{name="X",at=5}},kills=40,hidden=0,coins=value,xp=50,loot=lootOf({[2589]=10})} end
boot({version=12,serial=5,pace={},history={saved(2,{["7150"]=20},{[2589]=50},3600,{spot=at(40,40)}),
    saved(3,{["3104"]=9},{},1800,{runs={run(5000)},zone="The Deadmines"})}})
local was=state()
for _,r in ipairs({
    saved(1,{["7150"]=30,["7151"]=4},{[2589]=100,[2318]=3},3600,{spot=at(42,41),nodes={o1731={key="o1731",kind="ore",n=6,items={["2770:0"]=9}}}}),
    saved(1,{["7151"]=30},{[2318]=3},3600,{spot={map=1448,x=80,y=80,n=9,mob="7151"}}),
    saved(1,{["3104"]=12},{},1800,{runs={run(90000),run(100)},zone="The Deadmines"}),
    saved(1,{["7150"]=3},{[2589]=1},200),
}) do
    r.ledger[next(r.ledger)].items["2589:0"],r.ledger[next(r.ledger)].drops[2589]=4,2
    table.insert(d.history,1,r)
    H.absorb(r)
    assert(not same(was,state()))
    H.forget(r)
    local ok,why=same(was,state())
    assert(ok,why)
end
-- The oldest hunt goes too, and the last one at a spot takes the spot along.
H.forget(d.history[1])
assert(#HuntMasterShared.spots==0 and HuntMasterShared.mobs["7150"]==nil and HuntMasterShared.dungeons["The Deadmines"].runs==1)
H.forget(d.history[1])
assert(next(HuntMasterShared.dungeons)==nil and next(HuntMasterShared.mobs)==nil)
-- A hunt that was never counted takes nothing.
d.history={saved(50,{["7150"]=5},{},600,{spot=at(40,40)})}
H.rebuildShared()
H.clearShared()
wait(100)
local r=saved(1,{["7150"]=5},{},600,{spot=at(40,40)})
table.insert(d.history,1,r) H.absorb(r)
H.forget(d.history[2])
assert(HuntMasterShared.spots[1].hunts==1 and HuntMasterShared.mobs["7150"].n==5,"from before the data was cleared")

-- Older hunts become spots at their main mob's camp, in the zone they were in.
HuntMasterShared=nil
local function olds()
    return {saved(1,{["7150"]=50,["7151"]=20},{[2589]=100},3600),       -- most kills: wolves
        saved(2,{["7150"]=10,["7151"]=9,["1"]=9},{},3600),              -- no mob with 40%
        saved(3,{["7150"]=50},{},3600,{zone="Elsewhere"}),               -- not a zone it lives in
        saved(4,{["7150"]=50},{},100),saved(5,{["7150"]=50},{},3600,{partial=true}),
        saved(6,{["7150"]=50},{},3600,{zone="Elwynn Forest"})}
end
boot({version=12,serial=6,pace={},history=olds()})
tick(1) tick(1) tick(1)
assert(#HuntMasterShared.spots==0 and d.history[1].placed==nil,"nothing without the database")
LibForeverData=lib
H.dbReset()
tick(1) tick(1) tick(1) tick(1)
local spots=HuntMasterShared.spots
assert(#spots==2,#spots)
local fel=spots[1].map==1448 and spots[1] or spots[2]
assert(fel.guess and fel.hunts==1 and near(fel.x,40.3,.06) and near(fel.y,40.3,.06) and fel.loot[2589]==100 and fel.config)
assert(d.history[1].spot.guess and d.history[2].spot==nil and d.history[2].placed and d.history[3].spot==nil and d.history[4].spot==nil and d.history[5].spot==nil)
tipLines,tipText=0,"" H.pinTip(GameTooltip,{kind="spot",spot=fel})
assert(tipText:find("Place estimated",1,true))
reload() for _=1,4 do tick(1) end
assert(#HuntMasterShared.spots==2 and HuntMasterShared.spots[1].hunts==1,"not twice")
-- A measured hunt sets the real place; a guess never moves it.
fel=HuntMasterShared.spots[1].map==1448 and HuntMasterShared.spots[1] or HuntMasterShared.spots[2]
H.absorb(saved(1,{["7150"]=5},{},600,{spot=at(42,42)}))
assert(fel.guess==nil and fel.x==42 and fel.hunts==2)
H.absorb(saved(1,{["7150"]=5},{},600,{spot={map=1448,x=40.3,y=40.3,n=1,guess=true}}))
assert(fel.x==42 and fel.hunts==3)

-- Herbs and ore in Find item and the Coach: at your own nodes per hour, with a place.
HuntMasterShared=nil
boot({version=12,serial=5,pace={},history={
    saved(1,{["7150"]=10},{},3600,{nodes={o1731={key="o1731",kind="ore",n=12,items={["2770:0"]=24}},m7151={key="m7151",kind="skin",n=2,items={["2318:0"]=2}}}})}})
H.shared.nodeNames.o1731="Copper Vein"
local rows=H.findItem(2770,30)
assert(#rows==1 and rows[1].kind=="node" and rows[1].name=="Copper Vein" and near(rows[1].per,2) and rows[1].kills==15 and near(rows[1].pace,12) and near(rows[1].time,15*300))
assert(rows[1].place.map==1448 and near(rows[1].place.x,20.3,.06) and rows[1].zone=="Felwood" and rows[1].dist and near(rows[1].valueHour,2*100*12))
local skin=H.findItem(2318,5)
assert(skin[1].kind=="node" and skin[1].time==nil and skin[1].pace==nil and skin[1].kills==5 and skin[1].place.x==60,"two nodes are too few for a time")
H.shared.nodes.fishing={kind="fish",n=20,hunts=1,items={[6303]=20},tn=20,secs=3600}
H.byNode=nil
local fish=H.findItem(6303,5)
assert(fish[1].kind=="node" and fish[1].time and fish[1].place==nil,"open water has no place")
H.farmsReset()
rows=H.coach({minutes=60,want="Item",item=2770,goal=30})
assert(#rows==1 and rows[1].kind=="node" and rows[1].travel and near(rows[1].rate,24) and rows[1].basis:find("your 12 nodes",1,true) and rows[1].basis:find("2 per node",1,true),rows[1].basis)
tipLines,tipText=0,"" H.coachTip(GameTooltip,rows[1])
assert(tipText:find("12 nodes/h",1,true))
d.coach={minutes=60,want="Item",item={id=2770,name="Copper Ore"},goal=30}
assert(H.coachUse(rows[1])==nil and #d.mobs==0 and d.items[1].id==2770 and d.items[1].goal==30,"an item goal and no mob")
d.items={}
-- Plan: typing its name finds it; Hunt, Go and Map.
H.book("Plan")
local pl=HuntMasterJournal.pages.Plan
H.planView("Find item")
H.planSearch("copper o")
assert(pl.item and pl.item.id==2770 and pl.sub.text:find("1 source",1,true),pl.sub.text)
local row=pl.find.rows and pl.find.rows[1]
assert(row.name.text=="Copper Vein" and row.drop.text=="2 each" and row.kills.text==math.ceil(pl.goal/2).." nodes",row.kills.text)
assert(tipOf(row):find("You gathered=12 nodes",1,true))
row.click(row)
assert(not pl.go.disabled and not pl.map.disabled and not pl.hunt.disabled)
where.way=nil click(pl.go) assert(where.way and near(where.way.x,.203,.001))
local opened OpenWorldMap=function(m) opened=m end
click(pl.map) assert(opened==1448 and #H.mapPins(1448)>=3 and H.mapPins(1448)[1].kind=="preview")
tipLines,tipText=0,"" H.pinTip(GameTooltip,H.mapPins(1448)[1]) assert(tipText:find("Copper Vein",1,true))
H.setPreview(nil)
click(pl.hunt) assert(#d.mobs==0 and d.items[1].id==2770)
d.items={}
H.book("Plan",2318)
row=pl.find.rows[1]
assert(row.time.text=="—" and tipOf(row):find("once you have gathered 5",1,true))
H.closeBook()

-- The recap: in New Hunt's place after a saved hunt.
HuntMasterShared=nil
LibForeverData=nil
fresh({mobs={},items={},rule="All",mode="Free"})
d.settings.idleMinutes=0
local S,R=HuntMasterSetup,HuntMasterRecap
local n=0
local function slay(npc) n=n+1 event("PARTY_KILL",units.player,"Creature-0-1-2-3-"..npc.."-"..(600000+n)) end
local function farm(minutes,copper) for _=1,minutes do tick(60) slay("7150") if copper>0 then chat("CHAT_MSG_MONEY","You loot "..copper.." Copper") end end end
H.learn("7150","Felwood Wolf")
H.run("free")
assert(not S.shown and not R.shown)
farm(12,1000) loot(2589,10)
H.run("stop")
assert(R.shown and not S.shown and R.record==d.history[1] and R.data.usual==nil and not R.stats[1].arrow.shown,"a first hunt has nothing to compare with")
assert(R.name.text:find("Felwood",1,true) and R.name.text:find("Felwood Wolf",1,true) and R.stats[2].total.text=="12 kills" and not R.stats[3].total.shown)
assert(R.lines[1].label.text=="Best drop" and R.lines[1].text.text:find("Linen Cloth",1,true) and R.lines[2].text.text:find("coins",1,true) and not R.lines[3].text.shown)
click(R.details) assert(HuntMasterJournal.shown) H.closeBook()
d.mobs={mob(7)} d.mode="Individual"
click(R.again)
assert(d.state=="running" and d.mode=="Free" and not R.shown,"a quick Free hunt again")
farm(12,2000)
H.run("stop")
assert(d.mode=="Individual" and d.mobs[1].goal==7,"the New Hunt setup is untouched")
d.mobs,d.mode={},"Free"
click(R.new) assert(S.shown and not R.shown)
S:Hide()
-- Compared with the same spot first, then the zone, then your last hunts.
H.run("free") farm(12,3000) H.run("stop")
local x=R.data
assert(x.usual.n==2 and x.usual.where=="here" and x.valueDiff>50 and R.stats[1].arrow.shown and R.stats[1].diff.text:find("above your usual here",1,true),R.stats[1].diff.text)
assert(R.stats[2].diff.text=="about your usual" and not R.stats[2].arrow.shown)
where.x,where.y=80,80 H.hereReset()
H.run("free") farm(12,500) H.run("stop")
assert(R.data.usual.where=="in Felwood" and R.stats[1].diff.text:find("below your usual",1,true))
local function lineOf(label) for _,l in ipairs(R.data.lines) do if l.label==label then return l.text end end end
assert(lineOf("Usual")=="the middle of your 3 other hunts in Felwood",lineOf("Usual"))
GetRealZoneText=function() return "Elwynn Forest" end where.map=1429 H.hereReset()
H.run("free") farm(12,500) H.run("stop")
assert(R.data.usual.where=="hunt" and lineOf("Usual")=="the middle of your last 4 other hunts",lineOf("Usual"))
GetRealZoneText=function() return "Felwood" end where.map,where.x,where.y=1448,40,40 H.hereReset()
H.run("free") farm(5,500) H.run("stop")
assert(R.shown and R.data.usual==nil,"under 10 minutes: no comparison")
-- Net value, spending, goals.
d.settings.netValue=true
d.history[1].spent={repair=200} d.history[1].quest=50
H.recap(d.history[1])
assert(R.data.value==2500+50-200 and R.stats[1].total.text:find("net",1,true) and R.lines[1].text.text:find("spent",1,true),R.lines[1].text.text)
d.settings.netValue=false
d.mode="Individual" d.mobs={{id="7150",name="Felwood Wolf",goal=3,n=0}} d.items={item(2589,5)} d.rule="All"
H.run("start") farm(3,100) H.run("stop")
local goals for _,l in ipairs(R.data.lines) do if l.label=="Goals" then goals=l.text end end
assert(goals=="1 of 2",goals)
click(R.again) assert(d.state=="running" and d.mode=="Individual" and d.mobs[1].goal==3 and d.items[1].id==2589)
H.run("discard") assert(not R.shown and S.shown,"a discarded hunt has no recap") S:Hide()
d.mode,d.mobs,d.items="Free",{},{}
-- Too short to save, or turned off: New Hunt as before.
H.run("free") tick(5) H.run("stop") assert(not R.shown and S.shown) S:Hide()
d.settings.recap=false
H.run("free") farm(3,100) H.run("stop") assert(not R.shown and S.shown) S:Hide()
d.settings.recap=true
-- In a fight it waits; a new hunt in the meantime wins.
local fight=true
InCombatLockdown=function() return fight end
H.run("free") farm(3,100) H.run("stop")
assert(not R.shown and not S.shown and said("The recap opens after the fight."))
fight=false event("PLAYER_REGEN_ENABLED") assert(R.shown)
fight=true
H.run("free") farm(3,100) H.run("stop") H.run("free")
fight=false event("PLAYER_REGEN_ENABLED") assert(not R.shown)
InCombatLockdown=nil
farm(2,100)
-- Opening New Hunt another way closes it.
H.run("stop") assert(R.shown) S.scripts.OnShow(S) assert(not R.shown)
-- Auto-finish and a Hardcore death.
local resting=false
IsResting=function() return resting end
d.settings.autoFinish=5
H.run("free") farm(3,100) resting=true tick(1) tick(301)
assert(d.state=="setup" and R.shown) resting=false
d.settings.autoFinish=0
C_GameRules={IsHardcoreActive=function() return true end}
H.run("free") farm(3,100) assert(not R.shown) event("PLAYER_DEAD")
assert(d.state=="setup" and R.shown and R.record.outcome=="Died")
C_GameRules,IsResting=nil,nil
H.recapHide()

-- A spot trial: 15 active minutes, then stay, move or nothing to compare with.
HuntMasterShared=nil
fresh({mobs={},items={},rule="All",mode="Free"})
d.settings.idleMinutes=0
S,R=HuntMasterSetup,HuntMasterRecap
local T=HuntMasterTracker
local mini=T.mini.move
where.x,where.y=40,40 H.hereReset()
H.learn("7150","Felwood Wolf")
S:Show() H.refresh() assert(S.try.shown)
click(S.try)
assert(d.state=="running" and d.mode=="Free" and H.trialOn() and not S.shown and mini.hit.shown and mini.left.text:find("Trial  15:00",1,true),mini.left.text)
assert(mini.right.text=="" and mini.color=="dim" and not mini.check.shown)
farm(5,1000)
H.timer()
assert(mini.left.text:find("10:00",1,true) and mini.right.text:find("/h",1,true))
assert(tipOf(mini.hit):find("Measured=",1,true))
H.action("pause") tick(600) assert(H.trialOn()) H.action("resume")
-- It survives a reload.
reload()
H.action("resume")
S,R,T=HuntMasterSetup,HuntMasterRecap,HuntMasterTracker mini=T.mini.move
assert(H.trialOn())
SlashCmdList.HUNTMASTER("try") assert(said("A trial is running"))
farm(9,1000) assert(H.trialOn())
local msgs=count("Spot trial: ")
fight=true InCombatLockdown=function() return fight end
farm(1,1000) tick(1)
local t=d.session.trial
assert(t.verdict=="first" and near(t.rate,60000,100) and mini.left.text:find("first spot here",1,true) and mini.color=="good" and mini.check.shown)
assert(count("Spot trial: ")==msgs,"never in a fight")
fight=false event("PLAYER_REGEN_ENABLED") InCombatLockdown=nil
assert(count("Spot trial: ")==msgs+1 and said("no other spot on this continent"))
farm(5,1000) tick(1) assert(H.stripShown()==false and d.session.trial.hidden,"the result goes after 5 minutes")
H.run("stop")
local line for _,l in ipairs(R.data.lines) do if l.label=="Trial" then line=l.text end end
assert(line and line:find("no other spot",1,true))
-- With another spot on the continent.
local function other(gold,secs)
    secs=secs or 1200
    HuntMasterShared.spots={{map=1448,x=80,y=80,w=9,hunts=2,seconds=secs,value=gold*10000*secs/3600,coins=0,loot={},xp=0,kills=9,mobs={["7151"]=9},last=server,zone="Felwood"}}
    H.farmsReset()
end
H.learn("7151","Felwood Bear")
other(5)
H.run("free") H.try() farm(15,1000) tick(1)
t=d.session.trial
assert(t.verdict=="stay" and t.name=="Felwood Bear" and mini.left.text=="Stay: beats your best spot" and mini.right.text:find("6g/h",1,true) and mini.right.text:find("vs",1,true),mini.right.text)
assert(tipOf(mini.hit):find("Trial: stay here",1,true))
H.stripClick("RightButton") assert(t.hidden and not mini.hit.shown)
H.try() assert(H.trialOn() and d.session.trial~=t,"another one")
T.full:Show() d.expanded=true H.refresh()
assert(T.try.shown and T.try.text=="End try" and T.move.hit.shown)
click(T.try) assert(not H.trialOn() and d.session.trial==nil and T.try.text=="Try")
d.expanded=nil H.refresh()
H.run("stop") assert(d.history[1].trial==nil)
other(6.3)
H.run("free") H.try() farm(15,1000) tick(1)
assert(d.session.trial.verdict=="stay" and mini.left.text=="Stay: as good as your best","under 10% more is no reason to go")
H.run("stop")
other(20,7200)
H.run("free") H.try() farm(15,1000) tick(1)
t=d.session.trial
assert(t.verdict=="move" and mini.color=="accent" and mini.left.text:find("→",1,true) and mini.right.text:find("20g/h",1,true) and not mini.check.shown)
assert(said("Spot trial: Move: 6g"))
where.way=nil mini.hit.scripts.OnClick(mini.hit,"LeftButton") assert(where.way and near(where.way.x,.8))
-- One strip at a time: the better spot line takes over once the result is gone.
farm(6,1000)
assert(t.hidden and H.moveShown() and mini.hit.shown and mini.left.text:find("→",1,true) and H.stripTip()==H.moveTip)
H.try() assert(H.stripTip()==H.trialTip and mini.left.text:find("Trial",1,true))
H.stripClick("RightButton") H.run("stop")
-- One big item made most of it; loot from before the trial does not count.
H.run("free") loot(5001,1) farm(1,0) H.try() farm(14,100) loot(5001,1) farm(1,100) tick(1)
t=d.session.trial
assert(near(t.rate,(1500+200000)*4,1000) and t.most:find("Rare Pelt",1,true) and tipOf(mini.hit):find("Mostly one drop",1,true))
H.run("stop")
-- XP when the Coach was asked for XP.
d.coach.want="XP" xpNow=0 event("PLAYER_XP_UPDATE","player")
H.run("free") H.try()
for i=1,15 do tick(60) xpNow=i*10 event("PLAYER_XP_UPDATE","player") end
tick(1)
assert(d.session.trial.want=="XP" and near(d.session.trial.rate,600,1) and mini.right.text:find("XP/h",1,true),mini.right.text)
d.coach.want="Gold"
H.run("stop")
-- Not in a dungeon, and no message when it is off.
inst=true
SlashCmdList.HUNTMASTER("try") assert(d.state=="setup" and said("does not work in dungeons"))
inst=nil
d.settings.alertTrial=false
msgs=count("Spot trial: ")
H.run("free") H.try() farm(15,1000) tick(1)
assert(d.session.trial.verdict and count("Spot trial: ")==msgs+1,"only the line at the start")
H.run("stop") H.recapHide() S:Hide()

-- Settings.
H.book("Settings")
local St=HuntMasterJournal.pages.Settings
for page,k in pairs({Hunting="recap",Alerts="alertTrial"}) do
    d.settings[k]=false
    click(St.catButtons[page]) click(St.sections[page].defaults)
    assert(d.settings[k]==true,k)
end
H.closeBook()
fakeNpcs[7150],fakeNpcs[7151]=nil,nil
UnitLevel,IsInInstance,C_Map,UiMapPoint,C_SuperTrack,CreateVector2D,GetRealZoneText,OpenWorldMap,LibForeverData,C_Item.GetItemInfoInstant=nil,nil,nil,nil,nil,nil,nil,nil,nil,nil
pass("5.1: spots at today's prices, conversion, deleting, older hunts as spots; herbs and ore in Find item and the Coach; the recap and its comparisons; spot trials; settings")
end
---------------------------------------------------------------- 32. Farm loops (5.2)
do
local near=function(a,b,e) return math.abs(a-b)<(e or 1e-6) end
local nop=function() end
-- Route.lua against a full search: every choice of up to 6 camps in every order.
do
    local seed=7
    local function rnd(n) seed=(seed*16807)%2147483647 return seed%n+1 end
    local function orders(t,n,fn)
        if n<=1 then return fn(t) end
        for i=1,n do t[i],t[n]=t[n],t[i] orders(t,n-1,fn) t[i],t[n]=t[n],t[i] end
    end
    for trial=1,30 do
        local camps={}
        for i=1,6 do local n=rnd(5) camps[i]={x=rnd(900),y=rnd(900),n=n,g=n,f=n*18,ids={}} end
        local o={speed=9,detour=1.3,respawn=({150,300,600})[trial%3+1]}
        local best=0
        for mask=1,63 do
            local s={}
            for i=1,6 do if math.floor(mask/2^(i-1))%2==1 then s[#s+1]=camps[i] end end
            orders(s,#s,function(t) best=math.max(best,(H.routeRate(t,o))) end)
        end
        local _,rate=H.routePlan(camps,o,nop)
        assert(rate>=best*.98,"trial "..trial..": "..rate.." of "..best)
    end
    -- A whole zone: 600 spawns in small steps, the same result every time, no spawn lost.
    local points={}
    for i=1,600 do points[i]={x=rnd(4000),y=rnd(3000),id="1",g=1,f=20} end
    local steps=0
    local camps=H.routeCamps(points,40,function() steps=steps+1 end)
    local n=0
    for _,c in ipairs(camps) do n=n+c.n end
    assert(n==600 and steps>600)
    local o={speed=9,detour=1.3,respawn=300}
    local a,ra,lap=H.routePlan(camps,o,nop)
    local b,rb=H.routePlan(H.routeCamps(points,40,nop),o,nop)
    assert(ra==rb and #a==#b and #a<=25 and lap>=200)
    assert(H.routeLength({{x=0,y=0}})==0 and H.routeLength({{x=0,y=0},{x=3,y=4}})==10 and H.routePlan({},o,nop)==nil)
end

-- A zone of 4000 x 3000 yards. Six camps of four wolves on a ring of 120 yards.
local level=50
UnitLevel=function() return level end
local fakeNpcs=atlas.npcs
local function ring(n,r,each)
    local out={}
    for i=0,n-1 do
        local a=i*2*math.pi/n
        local x,y=50+r*math.cos(a)/40,50+r*math.sin(a)/30
        for k=1,each do out[#out+1]=x+(k%2)*.2 out[#out+1]=y+math.floor(k/3)*.3 end
    end
    return out
end
fakeNpcs[7150]={name="Felwood Wolf",minLevel=50,maxLevel=50,rank=0,spawns={[1448]=ring(6,120,4)}}
fakeNpcs[7151]={name="Felwood Bear",minLevel=50,maxLevel=51,rank=0,spawns={[1448]=ring(5,700,1)}}
fakeNpcs[7152]={name="Lone Yeti",minLevel=50,maxLevel=50,rank=0,spawns={[1448]={20,20,20.1,20}}}
atlas.items[2401]={name="Wolf Fang",sources={{kind="npc",id=7150,chance=50},{kind="npc",id=7151,chance=50},{kind="npc",id=7107,chance=50}}}
items[2401]={"Wolf Fang",2000,0,20}
local where={map=1448,x=50,y=50}
local inst,war=false,false
IsInInstance=function() return inst,inst and "party" or "none" end
InCombatLockdown=function() return war end
local hook
hooksecurefunc=function(t,k,fn) if t==C_Map and k=="SetUserWaypoint" then hook=fn end end
C_Map={GetMapInfo=function(m) return ({[1448]={name="Felwood",mapType=3},[999]={name="The Deadmines",mapType=4}})[m] end,
    GetBestMapForUnit=function() return where.map end,GetPlayerMapPosition=function() return {x=where.x/100,y=where.y/100} end,
    GetMapWorldSize=function() return 4000,3000 end,
    CanSetUserWaypointOnMap=function() return true end,
    SetUserWaypoint=function(p) where.way=p where.set=(where.set or 0)+1 if hook then hook(p) end end,
    ClearUserWaypoint=function() where.way=nil end,
    GetWorldPosFromMapPos=function(map,v) return 1,{x=-v.y*3000,y=-v.x*4000} end}
UiMapPoint={CreateFromCoordinates=function(m,x,y) return {m=m,x=x,y=y} end}
C_SuperTrack={SetSuperTrackedUserWaypoint=nop}
CreateVector2D=function(x,y) return {x=x,y=y} end
local opened
OpenWorldMap=function(m) opened=m end
local menu
MenuUtil={CreateContextMenu=function(_,fn)
    menu={}
    fn(nil,{CreateTitle=function(_,t) menu.title=t end,CreateButton=function(_,t,f) menu[t]=f menu[#menu+1]=t end})
end}
LibForeverData=atlas.lib
HuntMasterShared=nil
bags={}
fresh({mobs={},items={},rule="All",mode="Free"})
d.settings.idleMinutes,d.settings.skipShort=0,false
local function pump() for i=1,400 do frame.scripts.OnUpdate(frame,0) end end
local function count(text) local k=0 for _,p in ipairs(printed) do if p:find(text,1,true) then k=k+1 end end return k end
local dead=0
local function slay(npc) dead=dead+1 event("PARTY_KILL",units.player,"Creature-0-1-2-3-"..npc.."-"..(800000+dead)) end
local function to(x,y) where.x,where.y=x,y end
local function stop(i) local s=d.session.loop.stops[i or d.session.loop.i] to(s.x,s.y) end
local function fights(n,npc,secs)
    for i=1,n do event("PLAYER_REGEN_DISABLED") war=true tick(secs or 10) slay(npc or "7150") war=false event("PLAYER_REGEN_ENABLED") end
end

-- Fight time: the seconds in combat before a kill, without the way there.
H.run("free")
assert(near(H.mobFight("7150"),18),"60% of the assumed pace")
for i=1,20 do tick(20) fights(1,"7150",10) end
local k=d.session.ledger["7150"]
assert(k.fn==20 and near(k.fs,200) and near(H.mobFight("7150"),10),"measured: "..tostring(k.fs))
event("PLAYER_REGEN_DISABLED") tick(6) event("PLAYER_REGEN_ENABLED") tick(30) fights(1,"7150",4)
assert(near(k.fs,210),"a fight that came before the kill counts too")
H.run("stop") H.recapHide()
assert(d.pace["7150"].fn==21 and near(d.pace["7150"].fs,210) and near(H.mobFight("7150"),10))
d.history,d.pace={},{}
HuntMasterShared.mobs,HuntMasterShared.spots={},{}
H.farmsReset()

-- One mob: six stops in ring order, about as long as a lap takes.
local P,why
local function plan(o) P,why=nil,nil H.loopPlan(o,function(p,w) P,why=p,w end) pump() return P,why end
plan({kind="mob",id="7150"})
assert(P and #P.stops==6 and P.map==1448 and P.zone=="Felwood" and P.name=="Felwood Wolf" and P.plan.src=="assumed",why)
local walk=0
for i,s in ipairs(P.stops) do
    local t=P.stops[i%6+1]
    local far=math.sqrt(((s.x-t.x)*40)^2+((s.y-t.y)*30)^2)
    assert(far<160 and s.n==4 and s.ids["7150"]==4 and s.name=="Felwood Wolf","neighbors follow each other: "..far)
    walk=walk+far
end
assert(near(P.plan.lap,walk*1.3/9+24*21+6*14,3) and near(P.plan.kills,24*3600/P.plan.lap,.1))
plan({kind="mob",id="7152"}) assert(not P and why:find("One camp is enough for Lone Yeti",1,true))
plan({kind="mob",id="3106"}) assert(not P and why:find("No known place",1,true))
plan({kind="mob",id="7150",skip={{53,50}}})
assert(#P.stops==5,"a dropped place stays out")
-- A newer request replaces the one that is still planned.
local first,second=0,0
H.loopPlan({kind="mob",id="7150"},function() first=first+1 end)
H.loopPlan({kind="mob",id="7150"},function() second=second+1 end)
pump() assert(first==0 and second==1)
-- However many steps a frame allows, the plan is the same.
plan({kind="mob",id="7150"})
local one=P
local clock=0
debugprofilestop=function() clock=clock+1 return clock end
plan({kind="mob",id="7150"})
for i=1,6 do assert(P.stops[i].x==one.stops[i].x and P.stops[i].y==one.stops[i].y) end
debugprofilestop=nil

-- The best of the zone: mobs near your level, no elites, by value; needs the index.
H.dbStart() for i=1,400 do H.dbStep(1) end
assert(H.dbReady())
H.zoneLoop("Gold") pump()
local z=H.zoneLoop("Gold")
assert(z and z.kind=="zone" and z.name=="Felwood" and z.plan.value>0)
local function has(p,id) for _,s in ipairs(p and p.stops or {}) do if s.ids[id] then return true end end return false end
assert(has(z,"7150"),"the wolves pay best")
for _,s in ipairs(z.stops) do assert(not s.ids["7107"],"no elites") end
d.ignore["7150"]=true H.loopReset() H.zoneLoop("Gold") pump()
z=H.zoneLoop("Gold")
for _,s in ipairs(z and z.stops or {}) do assert(not s.ids["7150"],"no ignored mobs") end
d.ignore["7150"]=nil H.loopReset()
H.zoneLoop("XP") pump()
local none,reason=H.zoneLoop("XP")
assert(not none and reason:find("XP is only known",1,true),reason)
C_GameRules={IsHardcoreActive=function() return true end}
HuntMasterShared.deaths["7150"]={n=1,last=server,lv=50,name="Felwood Wolf"}
H.loopReset() H.zoneLoop("Gold") pump() z=H.zoneLoop("Gold")
for _,s in ipairs(z and z.stops or {}) do assert(not s.ids["7150"],"on Hardcore not the mob that killed you") end
C_GameRules=nil HuntMasterShared.deaths={} H.loopReset()

-- Walking it. Start at the nearest stop, in a new Free hunt.
plan({kind="mob",id="7150"})
to(P.stops[4].x,P.stops[4].y-2)
printed={}
assert(not H.loopStart(P) and d.state=="running" and H.mode()=="Free")
local l=d.session.loop
local mini=HuntMasterTracker.mini.move
assert(l.i==4 and near(where.way.x*100,P.stops[4].x) and said("Loop: Felwood Wolf, 6 stops") and not said("Waypoint:"))
tick(1)
assert(H.stripShown() and mini.hit.shown and mini.left.text=="Loop 4/6  Felwood Wolf" and mini.right.text=="60 yd" and mini.color=="dim",mini.right.text)
assert(tipOf(mini.hit):find("starts at the first stop",1,true) and tipOf(mini.hit):find("(assumed)",1,true))
-- At the stop: what is left, and no new waypoint in a fight.
stop() tick(1)
assert(l.at and mini.right.text=="4 left" and l.lapAt)
local set=where.set
fights(3) assert(l.got==3 and mini.right.text=="1 left")
war=true slay("7150") tick(1) tick(1) tick(1)
assert(l.i==4 and l.got==4 and where.set==set and mini.right.text=="done","waits for the fight to end")
war=false tick(1) tick(1) tick(1)
assert(l.i==5 and not l.at and where.set==set+1 and near(where.way.x*100,l.stops[5].x),"then the next stop")
-- The old stop is still near: it is not joined again.
for i=1,8 do tick(1) end assert(l.i==5)
-- An empty camp: 8 quiet seconds, then on.
stop() tick(1) for i=1,7 do tick(1) end assert(l.i==5) tick(1) tick(1) assert(l.i==6,"empty: go on")
-- Passing another stop changes nothing; staying there, or a kill, does.
to(l.stops[2].x,l.stops[2].y) tick(1) tick(1) tick(1) assert(l.i==6,"just passing")
to(50,50) tick(1)
to(l.stops[1].x,l.stops[1].y) tick(1) fights(1) tick(1)
assert(l.i==1 and l.at,"a kill there: this is your stop now")
-- Walking off in the middle goes on as well, and says nothing about respawns.
to(l.stops[1].x+5,l.stops[1].y) tick(1) assert(l.i==2 and l.stops[1].cleared==nil)
-- Skip, reverse, jump, drop.
H.stripClick("LeftButton") assert(l.i==3)
H.stripClick("RightButton",mini.hit)
assert(menu.title=="Felwood Wolf loop" and menu[1]=="Reverse" and #menu==5)
menu.Reverse() assert(l.dir==-1 and l.i==2)
SlashCmdList.HUNTMASTER("loop skip") assert(l.i==1)
SlashCmdList.HUNTMASTER("loop reverse") assert(l.dir==1 and l.i==2)
H.loopTo(5) assert(l.i==5 and near(where.way.x*100,l.stops[5].x))
local gone=l.stops[5]
menu["Drop this stop"]() assert(#l.stops==5 and l.i==5 and l.stops[5]~=gone and l.skip[1][1]==gone.x)
H.loopDrop(5) assert(l.i==1,"past the end is the first")
H.loopDrop(3) H.loopDrop(3) assert(#l.stops==2 and H.loopDrop()=="A loop needs 2 stops. End it instead.")
menu["Show on map"]() assert(opened==1448)
-- Your own waypoint is respected until you click.
tick(1)
C_Map.SetUserWaypoint({x=.1,y=.1}) tick(1)
assert(l.held and near(where.way.x,.1) and mini.left.text=="Loop: click to go on")
H.loopTick() assert(near(where.way.x,.1))
H.stripClick("LeftButton") assert(not l.held and near(where.way.x*100,l.stops[l.i].x))
-- Ending it clears its waypoint; yours would stay.
printed={}
SlashCmdList.HUNTMASTER("loop") assert(not d.session.loop and where.way==nil and said("Loop ended: 0 laps") and d.session.looped.stops==2)
assert(not H.stripShown() and H.loopSkip()=="No loop is running.")
H.run("stop") H.recapHide()

-- A bot walks it: yards at 9 a second with the detour, 10 seconds a fight, mobs back after R.
local function bot(laps,R,speed)
    l=d.session.loop
    local back={}
    local function steps(tx,ty)
        local far=math.sqrt(((tx-where.x)*40)^2+((ty-where.y)*30)^2)*1.3
        local fx,fy,n=where.x,where.y,math.max(1,math.ceil(far/(speed or 9)))
        for i=1,n do to(fx+(tx-fx)*i/n,fy+(ty-fy)*i/n) tick(1) end
    end
    local guard=0
    while l.laps<laps do
        guard=guard+1 assert(guard<400,"the loop does not go on")
        local s=l.stops[l.i]
        steps(s.x,s.y)
        if not back[s] then back[s]=-1e9 end
        if l.stops[l.i]==s and now-back[s]>=R then fights(s.n) back[s]=now end
        for i=1,12 do if l.stops[l.i]==s then tick(1) end end
    end
end
local function walkLoop(o) plan(o or {kind="mob",id="7150"}) assert(P,why) to(P.stops[1].x,P.stops[1].y) assert(not H.loopStart(P)) end
d.settings.loopTune=false
walkLoop()
bot(1,60)
-- The bot needs 10 seconds a mob, no looting: the way (104 s), 24 fights, 2 s at each stop.
assert(l.laps==1 and l.best==l.last and near(l.last,104+240+12,15),l.last.." seconds")
-- A pause stops the lap clock.
local lapAt,before=l.lapAt,d.elapsed
H.action("pause") tick(1) tick(300) assert(d.elapsed==before and l.lapAt==lapAt and H.loopShown()) H.action("resume")
bot(3,60)
local tip=tipOf(mini.hit)
assert(l.laps==3 and l.best<=l.last and tip:find("3  •  last",1,true) and tip:find("kills/h",1,true))
assert(l.tot.kills==d.session.ledger["7150"].n,"every kill is booked once")
-- /reload in the middle of a lap goes on.
local i,laps=l.i,l.laps
reload() tick(1)
l=d.session.loop mini=HuntMasterTracker.mini.move
assert(l and l.i==i and l.laps==laps and near(where.way.x*100,l.stops[i].x))
-- Saved, from the menu, then credited as you go on.
H.stripClick("RightButton",mini.hit) menu["Save loop"]()
local rec=HuntMasterShared.loops[1]
assert(rec and rec.id==l.saved and rec.laps==3 and rec.kills==l.tot.kills and rec.name=="Felwood Wolf" and rec.stops[1].cleared==nil)
assert(H.loopSave():find("saved already",1,true))
bot(4,60)
H.loopTip(GameTooltip)
assert(rec.laps==4 and rec.kills==l.tot.kills and near(rec.seconds,l.tot.secs))
-- The recap has its line, and the saved hunt keeps no route.
H.run("stop")
local r=d.history[1]
assert(r.loop==nil and r.looped.laps==4 and r.cells==nil)
local line for _,x in ipairs(H.recapData(r).lines) do if x.label=="Loop" then line=x.text end end
assert(line and line:find("4 laps, best ",1,true) and line:find("kills/h",1,true),line)
assert(not H.recapFrame.keep.shown,"saved already")
H.recapHide()
-- At today's prices, as a spot is.
rec.loot,rec.coins,rec.seconds={[2401]=10},0,3600
H.farmsReset()
assert(near(H.spotRates(rec),20000))
items[2401][2]=4000 H.worthReset() H.farmsReset()
assert(near(H.spotRates(rec),40000),"a new price counts for what you looted before")
items[2401][2]=2000 H.worthReset() H.farmsReset()

-- From the recap: a loop not saved yet.
walkLoop() bot(1,60) H.run("stop")
assert(H.loopUnsaved(d.history[1]) and H.recapFrame.keep.shown)
click(H.recapFrame.keep)
assert(#HuntMasterShared.loops==2 and not H.recapFrame.keep.shown and HuntMasterShared.loops[2].laps==1)
H.recapHide()
H.loopDelete(HuntMasterShared.loops[2]) assert(#HuntMasterShared.loops==1)

-- Coach: the loop competes, and the spot of the same mob is not listed next to it.
rec.seconds,rec.kills=7200,300
HuntMasterShared.spots={{map=1448,x=50,y=50,w=50,hunts=2,seconds=7200,value=0,coins=0,loot={[2401]=4},xp=0,kills=100,last=server,zone="Felwood",mobs={["7150"]=100}}}
H.farmsReset()
local rows=H.coach({minutes=60,want="Gold"})
local kinds={}
for _,x in ipairs(rows) do kinds[x.kind]=(kinds[x.kind] or 0)+1 end
assert(kinds.loop==1 and not kinds.spot)
local row for _,x in ipairs(rows) do if x.loop then row=x end end
H.setup:Show() H.drawSetup()
local C=H.setup.coach
assert(not C.value.loop and C.use.text=="Use")
for i=1,2 do if not C.value.loop then click(C.next) end end
assert(C.value.loop and C.use.text=="Start" and C.use.tip[1]=="Start")
assert(row.name=="Felwood Wolf loop" and row.basis:find("4 laps",1,true) and near(row.rate,10000))
assert(not H.coachUse(row) and d.session.loop.saved==rec.id,"Start walks it")
H.run("stop") H.recapHide()
HuntMasterShared.loops,HuntMasterShared.spots={},{}
H.farmsReset()

-- Respawn: your visits decide, one odd one does not.
HuntMasterShared.respawn["1448:7150"]={120,0,200,0,240,0}
local R,src,n=H.respawnOf(1448,"7150")
assert(R==300 and src=="assumed" and n==3)
for _,want in ipairs({180,420,900}) do
    local e={}
    for _,f in ipairs({.5,.8,1.1,.7,1.3,.9,1.6,.6}) do
        e[#e+1],e[#e+2]=math.floor(want*f),math.floor(math.max(0,math.min(1,(f-.85)/.15))*100)
    end
    e[#e+1],e[#e+2]=math.floor(want*1.5),0 -- somebody else was here
    HuntMasterShared.respawn["1448:7150"]=e
    R,src=H.respawnOf(1448,"7150")
    assert(src=="visits" and math.abs(R-want)<=want*.15,want.." read as "..R)
end
-- The bot's visits teach it: mobs back after 400 seconds.
HuntMasterShared.respawn={}
walkLoop() bot(6,400)
local learned=HuntMasterShared.respawn["1448:7150"]
assert(learned and #learned>=10 and #learned<=24,"visits noted, 12 at most")
R,src=H.respawnOf(1448,"7150") assert(src=="visits",R)
assert(tipOf(mini.hit):find("your 12 visits",1,true))
H.run("stop") H.recapHide()
H.rebuildShared() assert(HuntMasterShared.respawn["1448:7150"],"rebuilding leaves it")
HuntMasterShared.respawn={}

-- Tuning: offered once, only when clearly better, and never in a fight.
d.settings.loopTune=true
walkLoop()
H.loopDrop(6) H.loopDrop(5) l=d.session.loop l.skip={}
local function slow() HuntMasterShared.respawn["1448:7150"]={600,0,600,0,700,0,800,0,800,0,900,0,900,0,900,0,1000,100,1000,100,1100,100,1100,100} end
slow()
bot(1,60) pump() tick(1)
assert(l.offer and #l.offer.stops==6 and mini.color=="accent" and mini.left.text:find("Loop: +2 stops, about +",1,true) and mini.right.text=="click",mini.left.text)
assert(tipOf(mini.hit):find("right-click to keep yours",1,true))
H.stripClick("RightButton") assert(not l.offer and l.refused and #l.stops==4)
bot(2,60) pump() tick(1) assert(not l.offer,"asked once")
l.refused=nil slow() bot(3,60) pump() tick(1) assert(l.offer)
H.stripClick("LeftButton") assert(#l.stops==6 and not l.offer and not l.lapAt and mini.left.text:find("/6",1,true))
slow() bot(4,60) pump() tick(1) assert(not l.offer,"its own plan is not offered again")
H.run("stop") H.recapHide()
HuntMasterShared.respawn={}

-- From this hunt, without the database: three places, not how often you cleared them.
LibForeverData=nil
H.learn("7150","Felwood Wolf")
H.run("free")
assert(H.loopPlaces()==0)
plan({kind="hunt"}) assert(not P and why:find("3 places",1,true))
for round=1,3 do
    for _,p in ipairs({{42,42},{48,42},{45,49}}) do to(p[1],p[2]) tick(100) fights(3) end
end
assert(H.loopPlaces()==3)
plan({kind="hunt"})
assert(P and #P.stops==3 and P.name=="Felwood Wolf",P and P.name)
for _,s in ipairs(P.stops) do assert(s.n==3,"cleared three times, three mobs") end
assert(not H.loopStart(P) and d.session.loop.kind=="hunt")
H.run("stop") H.recapHide()
plan({kind="mob",id="7150"}) assert(not P and why:find("LibForeverData",1,true))
LibForeverData=atlas.lib
-- Standing in one place: mobs that came back do not count as more mobs.
H.run("free") to(30,30)
for i=1,60 do tick(10) fights(1) end
local most for _,c in pairs(d.session.cells) do most=math.max(most or 0,c.most) end
assert(most<=13,"a visit has an end: "..most)
H.run("stop") H.recapHide()

-- Not in dungeons, nor in a hunt that is over.
plan({kind="mob",id="7150"})
inst=true assert(H.loopStart(P):find("not in dungeons",1,true)) inst=false
H.run("free") d.state="complete" assert(H.loopStart(P):find("over",1,true)) d.state="running"
assert(not H.loopStart(P)) tick(1)
-- A discarded hunt takes its loop and waypoint along.
H.run("discard") tick(1) assert(d.state=="setup" and where.way==nil and not H.loopOn())

-- World map: numbered stops, lines, clicks.
d.settings.mapSpots=false
H.setPreview(nil)
H.setLoopPreview(P)
local pins=H.mapPins(1448)
assert(#pins==6 and pins[1].kind=="loop" and not pins[1].next and #H.mapLines(1448)==6 and #H.mapLines(1429)==0)
tipLines,tipText=0,"" H.pinTip(GameTooltip,pins[2])
H.pinClick(pins[2],"LeftButton") assert(near(where.way.x*100,P.stops[2].x),"a planned loop: a waypoint")
to(P.stops[1].x,P.stops[1].y)
H.loopStart(P) l=d.session.loop
pins=H.mapPins(1448)
assert(pins[1].next and not pins[2].next and pins[1].loop==l)
local amber for _,e in ipairs(H.mapLines(1448)) do if e.next then amber=e end end
assert(amber and near(amber[3],l.stops[1].x) and near(amber[4],l.stops[1].y),"the way to the next stop")
H.loopReverse() for _,e in ipairs(H.mapLines(1448)) do if e.next then amber=e end end
assert(near(amber[1],l.stops[l.i].x),"walked the other way") H.loopReverse()
H.pinClick(pins[4],"LeftButton") assert(l.i==4)
H.pinClick(pins[6],"RightButton") assert(#l.stops==5 and #H.mapPins(1448)==5)
d.settings.loopMap=false assert(#H.mapPins(1448)==0 and #H.mapLines(1448)==0) d.settings.loopMap=true

-- Minimap: right and up from its middle, turned with you, held at the edge.
local x,y,out=H.miniPlace(50,0,100,0) assert(near(x,.5) and near(y,0) and not out,"east is right")
x,y=H.miniPlace(0,50,100,math.pi/2) assert(near(x,.5) and near(y,0),"facing west, north is right")
x,y,out=H.miniPlace(300,400,100,0) assert(out and near(math.sqrt(x*x+y*y),.92) and near(y/x,4/3))
x,y,out=H.miniPlace(90,90,100,0,true) assert(not out) x,y,out=H.miniPlace(90,90,100,0) assert(out,"round cuts the corners")
UnitPosition=function() return -where.y*30,-where.x*40,0,1 end
C_Minimap={GetViewRadius=function() return 200 end}
reload() d.settings.loopMini=false tick(1) l=d.session.loop mini=HuntMasterTracker.mini.move
local dots={}
local create=CreateFrame
CreateFrame=function(...) local f=create(...) f.CreateTexture=function() local t=make() t.SetPoint=function(_,_,_,_,x,y) t.px,t.py=x,y end dots[#dots+1]=t return t end f.SetPoint=nop return f end
to(50,50) d.settings.loopMini=true tick(1)
CreateFrame=create
-- Minimap is 150 wide here: 75 from its middle is 200 yards.
assert(#dots==3 and dots[1].shown and dots[3].shown)
H.loopTo(1) H.miniTick()
local s=l.stops[1]
assert(dots[1].px and near(dots[1].px,(s.x-50)*40/200*75,.5) and near(dots[1].py,-(s.y-50)*30/200*75,.5),"where the stop is")
d.settings.loopMini=false H.miniTick() assert(not dots[1].shown,"off") d.settings.loopMini=true
H.miniTick() C_Map.SetUserWaypoint({x=.1,y=.1}) H.miniTick() assert(l.held and not dots[1].shown,"none while you follow your own waypoint")
H.run("stop") H.miniTick() H.recapHide() assert(not dots[2].shown,"and none after the hunt")
UnitPosition,C_Minimap=nil,nil

-- Strip order: the loop first; a trial shows in its hover.
H.loopStart(P) l=d.session.loop
H.try() tick(1)
assert(H.trialOn() and mini.left.text:find("Loop ",1,true) and tipOf(mini.hit):find("Trial  1",1,true))
H.loopEnd(true) tick(1) H.refresh() assert(mini.left.text:find("Trial",1,true))
H.run("stop") H.recapHide()

-- Plan → Loops, and the Loop button in Best farms.
H.planView("Loops") H.book("Plan") pump() H.redraw()
local pl=HuntMasterJournal.pages.Plan
assert(pl.zone.shown and pl.loops.shown and pl.zone.name.text=="Best loop in Felwood" and pl.zone.what.text:find("stops",1,true) and pl.zone.note.text:find("Estimated",1,true),pl.zone.what.text)
assert(not pl.fromHunt.shown and not pl.sub.shown and pl.hunt.text=="Start" and pl.loop.shown==false)
opened=nil click(pl.zone.map) assert(opened==1448 and H.loopDrawn()==pl.zone.value)
click(pl.zone.start) assert(d.session.loop.kind=="zone" and d.session.loop.want=="Gold")
H.loopSave() H.run("stop") H.recapHide()
H.planView("Loops") H.book("Plan")
assert(#pl.loops.data==1)
hover(pl.loops.rows[1])
click(pl.loops.rows[1]) click(pl.hunt) assert(d.session.loop.saved==HuntMasterShared.loops[1].id)
H.book("Plan") assert(pl.fromHunt.shown and pl.fromHunt.disabled)
H.run("stop") H.recapHide()
H.book("Plan") click(pl.loops.rows[1]) click(pl.drop) assert(pl.drop.text=="Sure?" and #HuntMasterShared.loops==1)
click(pl.drop) assert(#HuntMasterShared.loops==0 and #pl.loops.data==0)
H.planView("Best farms") H.book("Plan")
local at for i,x in ipairs(pl.farms.data) do if x.id=="7150" then at=i end end
assert(at and not pl.zone.shown and pl.loop.shown)
click(pl.farms.rows[at]) click(pl.loop) pump()
assert(d.session and d.session.loop and d.session.loop.id=="7150" and not HuntMasterJournal.shown)
H.run("stop") H.recapHide()
-- /hm loop: the best one of the zone, then its end.
SlashCmdList.HUNTMASTER("loop") pump() assert(d.session.loop.kind=="zone")
SlashCmdList.HUNTMASTER("loop") assert(not d.session.loop)
H.run("stop") H.recapHide()

-- Settings, and a 5.1 save.
H.book("Settings")
local St=HuntMasterJournal.pages.Settings
for _,k in ipairs({"loopMap","loopMini","loopTune"}) do
    d.settings[k]=false
    click(St.catButtons.Planner) click(St.sections.Planner.defaults)
    assert(d.settings[k]==true,k)
end
H.closeBook()
HuntMasterShared={version=6,mobs={},seeded={},nodes={},nodeNames={},spots={},dungeons={},chases={},deaths={},priced={}}
boot({version=12,serial=4,state="running",elapsed=50,mode="Free",rule="All",goal=10,minutes=0,mobs={},pace={["7150"]={n=20,s=600,lv=50}},history={},coach={minutes=60,want="Gold"},
    settings={recap=false},session={id=4,loot={},xp=0,coins=0,start=1,offset=0,ledger={},killXP=0,rested=0,skip={},nodes={},spent={},quest=0,cells={["1448:12:12"]={5,250,250}},runs={},hidden=0,rep={},timeline={}}})
assert(d.version==14 and HuntMasterShared.version==7 and #HuntMasterShared.loops==0 and d.settings.loopMap and d.settings.recap==false)
assert(H.loopPlaces()==0 and near(H.mobFight("7150"),18),"old positions and paces still read")
to(50,50) tick(1) slay("7150") assert(d.session.cells["1448:12:12"][1]==6 or next(d.session.cells))

fakeNpcs[7150],fakeNpcs[7151],fakeNpcs[7152],atlas.items[2401]=nil,nil,nil,nil
UnitLevel,IsInInstance,InCombatLockdown,C_Map,UiMapPoint,C_SuperTrack,CreateVector2D,OpenWorldMap,MenuUtil,LibForeverData=nil,nil,nil,nil,nil,nil,nil,nil,nil,nil
hooksecurefunc=nop
pass("5.2: loop maths against a full search; fight time; loops for a mob, the zone and this hunt; following, skipping, reversing, dropping; respawns and better plans from your laps; saved loops, Coach, recap; maps, minimap, Plan → Loops, settings, upgrade")
end

---------------------------------------------------------------- 39. 5.3: the minute chart
do
local oldLeather,oldGem=items[5003],items[5000]
items[5003],items[5000]={"Heavy Leather",100,0,20},{"Fine Gem",150000,0,20}
local oldMax,oldXP=xpMax,xpNow
xpMax,xpNow=1000,0
local function start()
    fresh({mode="Free",mobs={}})
    d.settings.valuation="Vendor"
    d.settings.idleMinutes,d.settings.recap=0,false
    SlashCmdList.HUNTMASTER("go")
    assert(d.state=="running" and d.session.minutes and next(d.session.minutes)==nil)
end
local function at(e) d.elapsed=e end
start()
local s=d.session
local mini,full=HuntMasterTracker.mini.chart,HuntMasterTracker.chart

-- Each gain lands in its own active minute.
at(10) kill() kill()
at(130) chat("CHAT_MSG_MONEY","You loot 2 Silver") loot(5003,3)
assert(s.minutes[1].k==2 and not s.minutes[2] and s.minutes[3].c==200 and s.minutes[3].loot["5003:0"]==3)
assert(s.timeline[1].k==2 and s.timeline[1].c==200,"the 5-minute blocks still count")
H.run("pause") tick(1) wait(600) tick(1) H.run("resume") kill()
assert(math.floor(H.activeSecs(s)/60)==2 and s.minutes[3].k==1 and not s.minutes[4],"a pause leaves no gap")

-- Numbers: 500 copper in the third minute; empty and early minutes; the average.
at(180)
local c=H.chartData()
assert(c.measure=="Value" and c.n==30 and #c.bars==30)
assert(c.bars[30].now and c.bars[30].v==0 and c.bars[29].v==500 and c.bars[28].v==0 and c.bars[27].v==0 and c.bars[26]==false)
assert(math.abs(c.avg-500*60/180)<1e-6)
assert(c.top==500,"below four averages nothing is cut")
-- A lucky drop is cut at four averages.
at(1190) loot(5000,1) at(1200)
c=H.chartData()
assert(c.bars[29].v==150000 and math.abs(c.avg-150500/20)<1e-6 and math.abs(c.top-4*c.avg)<1e-6)
-- When the visible minutes are all poor, the average still fits in the plot.
at(3000) c=H.chartData()
assert(c.top>=c.avg and c.bars[1].v==0)
-- Prices are today's.
at(1200)
items[5003][2]=200 H.valueReset()
assert(H.chartData().bars[12].v==800)
assert(H.blockValue(s.timeline[1],H.value(s))==800,"the Timeline is priced the same way")
items[5003][2]=100 H.valueReset()

-- XP and kills, and the click that goes through them.
s.minutes[20].xp,s.xp=90,90
assert(H.chartNext()=="XP" and H.chartData().bars[29].v==90)
assert(H.chartNext()=="Kills" and H.chartData().bars[10].v==2 and H.chartData().bars[12].v==1)
assert(H.chartNext()=="Value")
xpMax=0
assert(H.chartNext()=="Kills","no XP at the level cap")
d.settings.chartMeasure="XP" assert(H.chartMeasure()=="Value")
xpMax=1000 d.settings.chartMeasure="Value"

-- Off by default; /hm chart; both views, with the strip below.
H.refresh() assert(d.settings.chart==false and not mini.hit.shown and not full.hit.shown)
SlashCmdList.HUNTMASTER("chart")
assert(d.settings.chart and mini.hit.shown and said("Minute chart on"))
assert(mini.left.text=="Value, last 30 min" and mini.right.text:find("avg ",1,true) and mini.right.text:find("/min",1,true))
assert(mini.bars[29].h==38 and mini.cuts[1].shown and mini.bars[28].h==1 and not mini.bars[1].shown and mini.bars[11].shown)
assert(mini.dashes[1].shown)
d.expanded=true H.refresh()
assert(full.hit.shown and full.left.text=="Value, last 30 min" and full.bars[29].h==38)
d.expanded=nil H.refresh()
click(mini.hit) assert(d.settings.chartMeasure=="XP" and mini.left.text:find("^XP"))
click(mini.hit) assert(mini.right.text:find("kills/min",1,true))
click(mini.hit)
local strip=H.stripShown
H.stripShown=function() return true end
H.refresh()
local tracker=HuntMasterTracker
assert(tracker.mini.move.hit.oy<=mini.hit.oy-H.CHART_H,"the strip is below the chart")
H.stripShown=strip H.refresh()

-- Hover: the bar under the mouse, at the tracker's scale.
local cursor=0
local oldCursor=GetCursorPosition
function GetCursorPosition() return cursor,0 end
function mini.hit:GetLeft() return 100 end
function mini.hit:GetEffectiveScale() return 2 end
local function over(i) cursor=(100+(i-.5)*mini.w/mini.data.n)*2 return tipOf(mini.hit) end
local t=over(29)
assert(t:find("1 active minute ago",1,true) and t:find("Fine Gem",1,true),t)
assert(over(30):find("so far",1,true) and over(28):find("Nothing gained",1,true) and over(1):find("Before this hunt",1,true))
cursor=0 tipOf(mini.hit) assert(not mini.over and not mini.mark.shown)
mini.hit.scripts.OnEnter(mini.hit) assert(mini.at==1)
cursor=1e6 mini.hit.scripts.OnUpdate(mini.hit) assert(mini.at==30,"follows the mouse, kept inside")
mini.hit.scripts.OnLeave(mini.hit)
GetCursorPosition=oldCursor

-- Range: fewer bars hide the rest.
d.settings.chartRange=60 H.refresh() assert(mini.bars[60].shown)
d.settings.chartRange=15 H.refresh() assert(mini.bars[15].shown and not mini.bars[16].shown and not mini.bars[60].shown)
d.settings.chartRange=30

-- Only the last 60 minutes are kept; a reload keeps them; a saved hunt drops them.
at(80*60+5) kill()
assert(s.minutes[81] and not s.minutes[20] and not s.minutes[1] and s.timeline[1])
reload() s=d.session
assert(s.minutes[81].k==1 and d.settings.chart)
H.run("stop")
assert(d.history[1].minutes==nil and d.history[1].timeline[1].k==3)

-- Settings, and Defaults for the page.
H.book("Settings")
local St=HuntMasterJournal.pages.Settings
click(St.catButtons.Tracker)
click(St.chartRange.buttons[3]) assert(d.settings.chartRange==60)
click(St.chartMeasure.buttons[3]) assert(d.settings.chartMeasure=="Kills")
click(St.sections.Tracker.defaults)
assert(d.settings.chart==false and d.settings.chartRange==30 and d.settings.chartMeasure=="Value")
H.closeBook()

-- A 5.2 save with a running hunt: the chart starts empty, then fills.
start()
at(700) kill()
local old=H.copy(HuntMasterDB)
old.session.minutes=nil
old.settings.chart,old.settings.chartRange,old.settings.chartMeasure=nil,nil,nil
boot(old) s=d.session
assert(d.settings.chart==false and s.minutes==nil)
SlashCmdList.HUNTMASTER("chart") assert(H.chartData().bars[30].v==0)
H.run("resume") kill()
assert(s.minutes[12].k==1)
xpMax,xpNow,items[5003],items[5000]=oldMax,oldXP,oldLeather,oldGem
pass("5.3: the minute chart: gains per active minute, average, cut bars, prices, measures, range, hover, both views, 60 minutes kept, settings, upgrade")
end

---------------------------------------------------------------- 32. XP (5.4.0)
do
local oldXP,oldMax=xpNow,xpMax
local level,cap,pool,group,war=23,60,nil,false,false
function UnitLevel() return level end
function GetMaxLevelForPlayerExpansion() return cap end
function GetXPExhaustion() return pool end
function IsInGroup() return group end
function InCombatLockdown() return war end
local letter=5
-- About 5 pixels a letter; colors take no room and "•" and "→" count once.
function methods:GetUnboundedStringWidth()
    return letter*#(plain(self.text or ""):gsub("[\128-\191]",""))
end
local function near(a,b,e) return a and math.abs(a-b)<=(e or 1e-6) end
local function gain(n) xpNow=xpNow+n event("PLAYER_XP_UPDATE","player") end
local function xpKill(id,n,rested)
    killOf(id)
    event("CHAT_MSG_COMBAT_XP_GAIN",H.db.names[id].." dies, you gain "..n.." experience."..(rested and (" (+"..rested.." exp Rested bonus)") or ""))
    gain(n)
end
local function ding(now,max)
    level=level+1 xpNow,xpMax=now,max
    event("PLAYER_XP_UPDATE","player") event("PLAYER_LEVEL_UP",level)
end
local function begin(t)
    t=t or {} t.mobs=t.mobs or {} t.items=t.items or {} t.rule=t.rule or "All" t.mode=t.mode or "Free"
    fresh(t)
    d.settings.idleMinutes=0
    H.learn("3020","Scorpid") H.learn("3021","Boar")
    event("PLAYER_ENTERING_WORLD")
    local err=H.action("start")
    assert(err==nil,err)
    H.refresh()
end
local T,line
local function views() T=HuntMasterTracker line=T.mini.stats.xp end

-- The % on both views, by width; the bar with rested ahead.
xpNow,xpMax,pool=12960,30000,6000
begin() views()
assert(near(H.xpState().pct,43.2) and H.xpPct(99.99)=="99.9%" and H.xpPct(43.2)=="43.2%")
tick(60)
gain(240) H.refresh()
assert(plain(line.left.text)=="14,400 XP/h  •  44.0%",line.left.text)
for _,w in ipairs({200,260,480}) do
    d.layout.compact={w=w,rows=6} d.layout.details={w=w,rows=5}
    H.refresh()
    assert((plain(line.left.text):find("44.0%",1,true)~=nil)==(w>200) and line.left.text:find("14,400 XP/h",1,true),"never cut: "..w)
    assert(line.left:GetUnboundedStringWidth()<=w-116)
    d.expanded=true H.refresh()
    assert(T.stats.xp.right.text=="44.0%" and T.stats.xp.bar.shown)
    d.expanded=nil
end
d.layout={} H.refresh()
assert(line.bar.shown and line.bar.old.shown and line.bar.rest.shown and not line.bar.gain.shown)
local with=T.mini.stats.earned.left.oy
d.settings.xpBar=false H.refresh()
assert(not line.bar.shown and T.mini.stats.earned.left.oy==with+6,"the bar takes 6 pixels")
d.settings.xpBar=true d.settings.xpPercent=false H.refresh()
assert(line.left.text=="14,400 XP/h")
d.expanded=true H.refresh() assert(T.stats.xp.right.text=="") d.expanded=nil
d.settings.xpPercent=true H.refresh()

-- The panel, live while open and gone afterwards.
line.hit.scripts.OnEnter(line.hit)
local P=H.xpPanelFrame
assert(P.shown and P.title.text=="Level 23" and P.pct.text=="44.0%" and P.have.text=="13,200 / 30,000 XP" and P.left.text=="16,800 to go" and P.bar.gain.shown)
gain(300) tick(1)
assert(P.pct.text=="45.0%","follows while open")
line.hit.scripts.OnLeave(line.hit)
assert(not P.shown)
line.hit.scripts.OnEnter(line.hit) T.stats.xp.hit.scripts.OnHide(T.stats.xp.hit) assert(P.shown,"the other view's line")
line.hit.scripts.OnHide(line.hit) assert(not P.shown,"gone with its line")

-- Secret values: no %, no bar, no error.
local mark={}
local real=UnitXP
UnitXP=function() return mark end
issecretvalue=function(x) return x==mark end
H.refresh() assert(H.xpState()==nil and line.left.text:find("XP/h$") and not line.bar.old.shown)
panelOf(line.hit)
UnitXP,issecretvalue=real,nil

-- Under a minute there is no level time.
xpNow,xpMax,pool=0,10000,nil
begin() tick(30) gain(100)
assert(select(2,H.xpInfo())==nil)
tick(30) assert(select(2,H.xpInfo()))

-- Quest XP: in XP/h, not in the level time, whichever event comes first; paused apart.
begin() xpNow=0 event("PLAYER_ENTERING_WORLD")
tick(600) gain(600)
local _,before=H.xpInfo()
event("QUEST_TURNED_IN",77,1000,0) gain(1000)
gain(500) event("QUEST_TURNED_IN",78,500,0)
local rate,after=H.xpInfo()
assert(rate==12600 and near(before,9400) and near(after,7900),"only the XP to go changed")
H.action("pause") event("QUEST_TURNED_IN",79,250,0) gain(250) H.action("resume")
assert(d.session.xp==2100 and d.session.questXP==1500 and d.session.questPaused==250)
local text=panelOf(HuntMasterTracker.mini.stats.xp.hit)
assert(text:find("Quests=1,500",1,true) and text:find("Handed in while paused=250",1,true),text)

-- After 15 minutes the last 15 count.
tick(901) gain(100)
assert(near(select(2,H.xpInfo()),(10000-xpNow)*3600/400))

-- Kills to level, with and without the rested pool; a reload falls back to the hunt.
xpNow,xpMax=0,10000
begin() tick(60)
xpKill("3020",100) xpKill("3020",100)
assert(H.killsToLevel()==98)
pool=3000 assert(H.killsToLevel()==98,"no rested kill seen: the bonus is not assumed")
xpKill("3020",200,100)
assert(H.killsToLevel()==81,"9,600 to go: 3,000 at 200 each, 6,600 at 100")
reload() assert(H.killsToLevel()==81)
pool=nil

-- Best XP mobs, the Details rows and the mob hover.
begin() tick(60)
for i=1,5 do tick(10) xpKill("3020",240) end
xpKill("3021",60)
local best=H.xpMobs(d.session,3)
assert(#best==2 and best[1].id=="3020" and best[1].each==240 and best[1].hour>best[2].hour)
views() d.layout.details={w=480,rows=5} d.expanded=true H.refresh()
assert(T.rows[1].info.text:find("240 XP",1,true),T.rows[1].info.text)
assert(tipOf(T.rows[1]):find("XP per kill=240",1,true))
letter=7 d.layout.details={w=280,rows=5} H.refresh()
assert(T.rows[1].info:GetUnboundedStringWidth()<=216 and not T.rows[1].info.text:find("240 XP",1,true),"no room, no XP")
letter=5
-- Outleveled: five solo kills at both levels, clearly less XP.
ding(0,12000)
group=true for i=1,6 do xpKill("3020",60) end group=false
assert(H.outleveled("3020")==nil,"group kills split their XP")
for i=1,4 do xpKill("3020",180) end assert(H.outleveled("3020")==nil)
xpKill("3020",180)
local was,is,since=H.outleveled("3020")
assert(was==240 and is==180 and since==24)
assert(panelOf(T.stats.xp.hit):find("Scorpid outleveled=240 → 180 since level 24",1,true))
d.expanded=nil

-- The level log over two hunts; the message waits for the fight to end.
level,xpNow,xpMax=23,0,1000
begin() for i=1,60 do tick(10) end xpKill("3020",400) H.run("stop")
assert(d.levelRun.lv==23 and near(d.levelRun.secs,600) and d.levelRun.kills==1 and d.levelRun.xp==400 and #d.levels==0)
assert(H.levelText(d.history[1])=="+40.0% of level 23" and d.history[1].lvBase==nil)
local lines={} for _,l in ipairs(H.recapData(d.history[1]).lines) do lines[l.label]=l.text end
assert(lines.Level=="+40.0% of level 23")
H.action("free") tick(600) xpKill("3020",400) H.action("discard")
assert(near(d.levelRun.secs,600),"a discarded hunt does not count")
xpNow=400 event("PLAYER_ENTERING_WORLD")
H.action("free") tick(600) xpKill("3020",550)
for i=#printed,1,-1 do printed[i]=nil end
war=true ding(50,2000)
assert(not said("Level 24!") and #d.levels==1)
war=false event("PLAYER_REGEN_ENABLED")
assert(said("Level 24! 20m hunting, 2 kills, 3,150 XP/h."),table.concat(printed,"/"))
local e=d.levels[1]
assert(e.lv==24 and e.secs==1200 and e.kills==2 and e.xp==1050 and not H.levelPartly(e) and d.levelRun.lv==24 and d.levelRun.secs==0)
tick(120) H.run("stop")
assert(near(d.levelRun.secs,120,1) and H.levelText(d.history[1])=="level 23 → 24")
d.settings.alertLevel=false for i=#printed,1,-1 do printed[i]=nil end
ding(0,3000) assert(#d.levels==2 and H.levelPartly(d.levels[1]) and not said("Level 25!"))
H.book("Records")
local Re=HuntMasterJournal.pages.Records
assert(Re.cards[1].shown and not Re.list.shown)
click(Re.tabs.buttons[2])
assert(Re.list.shown and not Re.cards[1].shown and Re.list.rows[2].level.text=="23 → 24" and Re.list.rows[1].part.text:find("partly",1,true) and Re.list.rows[2].part.text=="")
click(Re.tabs.buttons[1]) assert(Re.cards[1].shown) H.closeBook()

-- Level goal: from New Hunt, its row, time, finish and Hunt Again.
level,xpNow,xpMax=23,500,1000
fresh({mobs={},items={},rule="All",mode="Individual"})
d.settings.idleMinutes=0
event("PLAYER_ENTERING_WORLD")
local Su=HuntMasterSetup Su:Show()
assert(H.validate()~=nil)
local function put(v) Su.xp.text=tostring(v) Su.xp.scripts.OnTextChanged(Su.xp,true) end
put(23) assert(H.validate():find("level 23 already",1,true))
put(61) assert(H.validate():find("highest level is 60",1,true))
put(24) assert(H.validate()==nil and d.xpGoal.n==24 and H.config().xpGoal.n==24)
H.run("start") views()
assert(d.state=="running" and H.detailTab()=="Items" and T.mini.rows[1].name.text=="Reach level 24")
tick(100) gain(250) H.refresh()
local t=H.xpTarget()
assert(near(t.n,25) and near(t.goal,50) and near(H.xpEta(t),100) and near(H.huntEta(),100),tostring(H.xpEta(t)))
assert(T.mini.rows[1].count.text:find("23, 75%",1,true) and T.mini.sub.text:find("goal 24",1,true))
assert(tipOf(T.mini.rows[1]):find("Reached in",1,true))
for i=#printed,1,-1 do printed[i]=nil end
ding(20,2000)
assert(d.state=="complete" and said("Level 24 goal reached") and not said("reached ("))
H.run("reset") assert(d.state=="running" and d.xpGoal.n==25 and #d.history==1,"Hunt Again goes for the next level")
H.action("stop")
-- Two levels away: no time, half way after one level.
d.xpGoal={kind="Level",n=26} xpNow=0 event("PLAYER_ENTERING_WORLD") H.action("start")
tick(100) gain(1000)
t=H.xpTarget() assert(near(t.n,50) and near(t.goal,200) and H.xpEta(t)==nil and H.huntEta()==nil)
ding(0,3000) t=H.xpTarget() assert(near(t.n,100))
-- Edit Hunt: a goal already reached completes at once; a reached cap counts as reached.
H.action("stop") cap=26 d.xpGoal={kind="Level",n=26} assert(H.action("start")==nil)
ding(0,0) assert(d.state=="complete" and H.maxLevel())
assert(H.action("reset")~=nil and d.state=="complete" and d.session,"nothing left to reach: the hunt is kept")
cap=60

-- XP goal under every rule, in presets, and in a Free hunt.
local function goal(rule,opts)
    level,xpNow,xpMax=23,0,100000
    local t={rule=rule,mode="Individual",xpGoal={kind="XP",n=500}}
    for k,v in pairs(opts or {}) do t[k]=v end
    begin(t)
end
goal("All") gain(499) assert(d.state=="running") gain(1) assert(d.state=="complete" and H.remaining()==0)
goal("Loot") gain(500) assert(d.state=="complete")
goal("Any",{mobs={mob(5)}}) gain(500) assert(d.state=="complete")
goal("All",{mobs={mob(1)}}) gain(500) assert(d.state=="running" and H.remaining()==1) kill() assert(d.state=="complete")
goal("Kills",{mobs={mob(1)}}) gain(500) assert(d.state=="running") kill() assert(d.state=="complete")
goal("Time",{minutes=1}) gain(500) assert(d.state=="running")
H.action("stop")
local preset=H.config() preset.xpGoal=nil
H.loadPreset(preset) assert(d.xpGoal.n==0,"older presets have no XP goal")
d.xpGoal={kind="XP",n=700} H.action("free") assert(d.xpGoal.n==0) H.action("stop") assert(d.xpGoal.n==700)

-- Reports, and nothing at the cap.
level,xpNow,xpMax=23,0,1000
begin() tick(60) gain(380) H.refresh()
assert(H.reportText():find("+38.0% of level 23",1,true))
for i=#printed,1,-1 do printed[i]=nil end
SlashCmdList.HUNTMASTER("stats") assert(said("level 23, 38.0%"))
level=60 H.refresh() tick(1) tick(1)
views() assert(not T.mini.stats.xp.bar.shown and not T.mini.stats.xp.left.shown and H.reportText():find("level 23 → 60",1,true))
H.action("stop") H.action("free") tick(60) kill() assert(not H.reportText():find("level",1,true),"a hunt at the cap says nothing about levels")

-- A running 5.3 hunt loads, and counts for its level from now on.
level,xpNow=23,0
begin() tick(300) xpKill("3020",100)
local old=H.copy(HuntMasterDB)
old.version=13
for _,k in ipairs({"xpGoal","levels","levelRun","mobXP"}) do old[k]=nil end
for _,k in ipairs({"lv0","lvBase","questXP"}) do old.session[k]=nil end
for _,k in ipairs({"xpPercent","xpBar","alertLevel"}) do old.settings[k]=nil end
boot(old)
assert(d.version==14 and d.xpGoal.n==0 and #d.levels==0 and d.session.lvBase.x==100 and d.settings.xpBar and d.settings.xpPercent)
event("PLAYER_ENTERING_WORLD") H.action("resume") tick(60) gain(100) H.refresh() panelOf(HuntMasterTracker.mini.stats.xp.hit)
H.action("stop") assert(d.levelRun.xp==100) assert(H.levelText(d.history[1])==nil)
H.book("History") local Hi=HuntMasterJournal.pages.History tipOf(Hi.list.rows[1]) H.closeBook()

UnitLevel,GetMaxLevelForPlayerExpansion,GetXPExhaustion,IsInGroup,InCombatLockdown=nil,nil,nil,nil,nil
methods.GetUnboundedStringWidth=nil
xpNow,xpMax=oldXP,oldMax
pass("5.4: level % and bar by width, hover panel, rested and quest XP in the level time, kills to level, best mobs, outleveled, level log and message, level and XP goals, reports, cap, secret values, upgrade")
end
