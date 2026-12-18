local _,H=...
local A=C_AuctionHouse
local function market()
    return (GetNormalizedRealmName and GetNormalizedRealmName() or "test").."/"..(UnitFactionGroup and UnitFactionGroup("player") or "?")
end
function H.variant(link)
    local raw=link:match("item:([%d:%-]+)")
    if not raw then return end
    local fields={}
    for part in (raw..":"):gmatch("(.-):") do fields[#fields+1]=part end
    local id,suffix=tonumber(fields[1]),tonumber(fields[7]) or 0
    if id then return id..":"..suffix,id,suffix end
end
local function query(fn,...)
    if type(fn)=="function" then
        local ok,x,y=pcall(fn,...)
        if ok then return x,y end
    end
end
H.MAX_AGE=7*86400
-- Settings → Prices: how old a quote may be (1, 3 or 7 days) and which sources count.
function H.maxAge()
    local S=H.db and H.db.settings
    return (S and S.quoteDays or 7)*86400
end
local function use(key)
    local S=H.db and H.db.settings
    return not S or S[key]~=false
end
local function quote(item)
    local now=H.now()
    local q={price=0,source="Unpriced"}
    local name,_,_,_,_,_,_,_,_,_,vendor,_,_,bind=C_Item.GetItemInfo(item.link)
    if not name then
        q.source="Loading"
        if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(item.id) end
        return q
    end
    if vendor and vendor>0 then q.price,q.source,q.vendor=vendor,"Vendor",vendor end
    if bind==1 or bind==4 or item.bound or H.selfFound() then return q end
    -- Quotes up to 7 days old are used: an older auction price is still closer than the vendor's.
    -- cached: 1 hour or older. old: over a day.
    local function offer(source,price,at)
        if type(price)~="number" or price<=0 or type(at)~="number" then return end
        if at>now or now-at>H.maxAge() or (q.at and at<=q.at) then return end
        q={price=price,source=source,at=at,cached=now-at>=3600,old=now-at>86400,auction=true,vendor=q.vendor}
    end
    local own=use("priceScans") and H.db.quotes[market().."/"..item.key]
    if own then offer("HuntMaster",own.price,own.at) end
    local n=use("priceNaowh") and NaowhForever
    if n then
        local fn=n.AuctionPrice
        if item.suffix~=0 then fn=n.AuctionSuffixPrice end
        offer("Naowh*",query(fn,item.id,item.link))
    end
    local api=Auctionator and Auctionator.API and Auctionator.API.v1
    if api and use("priceAuctionator") and item.suffix==0 and not q.auction then
        local price=query(api.GetAuctionPriceByItemID,"HuntMaster",item.id)
        local age=query(api.GetAuctionAgeByItemID,"HuntMaster",item.id)
        -- Whole-day buckets only establish an upper bound on age.
        if type(age)=="number" and age>=0 and age*86400<H.maxAge() and type(price)=="number" and price>0 then
            q={price=price,source="Auctionator",cached=true,old=age>=1,days=age,auction=true,vendor=q.vendor}
        end
    end
    return q
end
-- What an item is counted at. Auction prices are after the 5% Auction House cut.
-- Best: the higher of vendor and auction. Auction: auction when quoted, else vendor.
H.CUT=.95
local function worth(q)
    local mode=H.db.settings and H.db.settings.valuation or "Best"
    local vendor=q.vendor or 0
    local ah=q.auction and math.floor(q.price*H.CUT+.5) or 0
    if mode=="Vendor" then return vendor,false end
    if mode=="Auction" then
        if q.auction then return ah,true end
        return vendor,false
    end
    if ah>vendor then return ah,true end
    return vendor,false
end
-- Values are kept per hunt or run (weak keys), so drawing History never pushes out the
-- running hunt's value.
local values=setmetatable({},{__mode="k"})
function H.valueReset() values=setmetatable({},{__mode="k"}) end
function H.value(s,force)
    local now=H.now()
    local c=values[s]
    if not force and c and c.expires>now then return c.v end
    local v={total=s.coins,auction=0,vendor=0,missing=0,loading=0,junk=0,lines={}}
    local expires=now+30
    for key,item in pairs(s.loot) do
        local q=quote(item)
        if q.at then expires=math.min(expires,q.at+(q.old and H.maxAge()+1 or q.cached and 86401 or 3600)) end
        if q.source=="Loading" then expires=now+2 v.loading=v.loading+1 end
        local net,auction=worth(q)
        q.net,q.counted=net,auction and "Auction" or "Vendor"
        local amount=net*item.n
        local bucket=auction and "auction" or "vendor"
        v[bucket]=v[bucket]+amount
        v.total=v.total+amount
        if amount==0 then v.missing=v.missing+item.n end
        -- Gray (Poor quality) items: vendor trash, totalled and kept out of the top loot.
        q.junk=select(3,C_Item.GetItemInfo(item.link))==0 or nil
        if q.junk then v.junk=v.junk+amount end
        v.lines[key]=q
    end
    values[s]={v=v,expires=expires}
    return v
end
-- One item by ID at today's prices, for mob tooltips and the mob database.
local worthCache={}
function H.itemWorth(id)
    local now=GetTime()
    local c=worthCache[id]
    if c and now-c.t<60 then return c.v end
    local q=quote({id=id,key=id..":0",suffix=0,link="item:"..id})
    if q.source=="Loading" then return 0 end
    local v=worth(q)
    worthCache[id]={t=now,v=v}
    return v
end
function H.worthReset() worthCache={} end
-- Your own Auction House quotes older than a week are never used: drop them at login.
function H.pruneQuotes()
    local now=H.now()
    for k,q in pairs(H.db.quotes) do
        if type(q)~="table" or type(q.at)~="number" or now-q.at>H.MAX_AGE then H.db.quotes[k]=nil end
    end
end
-- One looted item at what it counts for, or nil while its details are loading.
function H.itemNet(item)
    local q=quote(item)
    if q.source=="Loading" then return end
    return (worth(q))
end
function H.money(v)
    v=math.floor(v+.5)
    return ("%dg %02ds %02dc"):format(math.floor(v/10000),math.floor(v/100)%100,v%100)
end
local function group(n)
    if BreakUpLargeNumbers then return BreakUpLargeNumbers(n) end
    local s=tostring(n)
    while true do
        local k
        s,k=s:gsub("^(-?%d+)(%d%d%d)","%1,%2")
        if k==0 then return s end
    end
end
H.group=group
-- Short money for tight spaces: 1,234g  24.5g  45s  12c
function H.short(v)
    v=math.floor((v or 0)+.5)
    if v>=1000000 then return group(math.floor(v/10000)).."g" end
    if v>=10000 then return (("%.1f"):format(v/10000):gsub("%.0$","")).."g" end
    if v>=100 then return math.floor(v/100).."s" end
    return v.."c"
end
-- Full money with coin icons where the client provides them.
function H.coins(v)
    v=math.floor((v or 0)+.5)
    if GetMoneyString then return GetMoneyString(v,true) end
    return H.money(v)
end
function H.duration(t)
    t=math.floor(t or 0)
    if t>=3600 then return ("%dh %02dm"):format(math.floor(t/3600),math.floor(t/60)%60) end
    if t>=60 then return ("%dm %02ds"):format(math.floor(t/60),t%60) end
    return t.."s"
end
function H.ago(t)
    t=math.max(0,t or 0)
    if t<60 then return "now" end
    if t<3600 then return math.floor(t/60).."m ago" end
    if t<86400 then return math.floor(t/3600).."h ago" end
    return math.floor(t/86400).."d ago"
end

-- One search in flight. Never publish partial scans or retimestamp a failed search.
local scan
local function stop(reason)
    scan=nil
    print("HuntMaster • "..reason)
    if H.redraw then H.redraw() end
end
local function send()
    if not scan or scan.pending then return end
    local item=table.remove(scan.queue)
    if not item then stop("Price refresh finished.") return end
    if not A.IsThrottledMessageSystemReady() then
        table.insert(scan.queue,item)
        return
    end
    local key=A.MakeItemKey(item.id,0,item.suffix,0)
    local sort=Enum.AuctionHouseSortOrder
    local commodity=item.suffix==0 and (C_Item.GetItemMaxStackSizeByID and (C_Item.GetItemMaxStackSizeByID(item.id) or 1)>1)
    if C_Container and ItemLocation then
        for bag=0,NUM_BAG_SLOTS do
            for slot=1,C_Container.GetContainerNumSlots(bag) do
                local link=C_Container.GetContainerItemLink(bag,slot)
                if link and H.variant(link)==item.key then
                    local loc=ItemLocation:CreateFromBagAndSlot(bag,slot)
                    commodity=A.GetItemCommodityStatus(loc)==Enum.ItemCommodityStatus.Commodity
                    if not commodity then key=A.GetItemKeyFromItem(loc) end
                    break
                end
            end
        end
    end
    scan.pending,scan.key,scan.untilTime=item,key,GetTime()+12
    -- The same sorts Naowh's working Listings.lua sends on Forever.
    local sorts=commodity and {{sortOrder=sort.Price,reverseSort=false}}
        or {{sortOrder=sort.Buyout,reverseSort=false},{sortOrder=sort.Bid,reverseSort=false}}
    A.SendSearchQuery(key,sorts,true)
end
function H.scanInfo()
    if scan then return #scan.queue+(scan.pending and 1 or 0) end
end
function H.scan(s)
    if scan then stop("Refresh cancelled.") return end
    if not H.house or not A or not A.SendSearchQuery then
        print("HuntMaster • Open the Auction House to refresh prices.") return
    end
    local v=H.value(s,true)
    local queue={}
    for k,i in pairs(s.loot) do
        local q=v.lines[k]
        local bind=select(14,C_Item.GetItemInfo(i.link))
        if (not q.auction or q.cached) and not i.bound and bind~=1 and bind~=4 then
            table.insert(queue,i)
        end
    end
    if #queue==0 then stop("No stale or missing auction prices.") return end
    scan={queue=queue,untilTime=GetTime()+12,market=market()}
    if not pcall(send) then stop("Search unavailable. Saved prices retained.") end
end
function H.pollScan()
    if not scan then return end
    if GetTime()>scan.untilTime then stop("Search timed out.")
    elseif not pcall(send) then stop("Search interrupted.") end
end
function H.unitBuyout(row)
    if row and row.unitPrice then return row.unitPrice end
    if row and row.buyoutAmount and row.buyoutAmount>0 then
        return row.buyoutAmount/math.max(row.quantity or 1,1)
    end
end
local function read(event,arg)
    local i=scan.pending
    local commodity=event=="COMMODITY_SEARCH_RESULTS_UPDATED"
    if (commodity and (arg~=i.id or i.suffix~=0)) or
       (not commodity and (arg.itemID~=i.id or (arg.itemSuffix or 0)~=(scan.key.itemSuffix or 0)
        or (arg.itemLevel or 0)~=(scan.key.itemLevel or 0))) then
        stop("Another search interrupted the refresh.") return
    end
    -- Rows arrive cheapest first, so the first page is enough. Wait only while
    -- nothing has arrived and more is still coming.
    local full=commodity and A.HasFullCommoditySearchResults or A.HasFullItemSearchResults
    local count=commodity and A.GetNumCommoditySearchResults or A.GetNumItemSearchResults
    local info=commodity and A.GetCommoditySearchResultInfo or A.GetItemSearchResultInfo
    if count(arg)==0 and full and not full(arg) then return end
    local best
    for j=1,count(arg) do
        local row=info(arg,j)
        local price=H.unitBuyout(row)
        if price and price>0 and (commodity or (row.itemLink and H.variant(row.itemLink)==i.key)) then
            best=math.min(best or price,price)
        end
    end
    if best then
        H.db.quotes[scan.market.."/"..i.key]={at=H.now(),price=best}
        H.valueReset()
    end
    scan.pending=nil
    scan.untilTime=GetTime()+12
    if #scan.queue==0 then stop("Price refresh finished.") end
end
function H.marketEvent(event,arg)
    if event=="AUCTION_HOUSE_SHOW" then H.house=true
    elseif event=="AUCTION_HOUSE_CLOSED" then
        H.house=false
        if scan then stop("Auction House closed.") end
    elseif scan and scan.pending and not pcall(read,event,arg) then stop("Could not read these listings.") end
end
