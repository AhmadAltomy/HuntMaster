local _,H=...
local U=H.U
-- Journal → Plan: Coach (the best three hunts for your time), Find item (what yields it and how long your goal takes), Best farms
-- (what pays most near your level), My spots (where you hunted, best first) and Loops (a
-- planned round through a zone, and the ones you saved). The buttons below act on the
-- selected row: Hunt, Loop, Go (waypoint) and Map.
local VIEWS={"Coach","Find item","Best farms","My spots","Loops"}
local VIEW_W={46,62,72,64,50}
local VIEW_TIP={Coach={"Coach","The best three hunts for the time you have, the trip included."},
    ["Find item"]={"Find item","What yields an item (mobs, dungeons, and the nodes you have gathered), how often, and how long your goal takes at your pace."},
    ["Best farms"]={"Best farms","Mobs near your level by loot value per hour, at your prices and pace."},
    ["My spots"]={"My spots","Where your saved hunts happened, best value per hour first."},
    Loops={"Loops","A round that takes about as long as the mobs need to come back: the best one of this zone, one from your hunt, and the ones you saved."}}
local SRC_TIP={you="From your own kills.",mixed="Your kills blended with the database.",db="From the database (LibForeverData): no drops of yours yet."}
local GOAL=20
local LIST_Y=126
local X=310 -- where each view's controls start, right of the views
local CARD_Y,CARD_H=142,74
local LOOP_Y=192 -- the saved loops, under the card of this zone's loop
local TIMES={["30m"]=30,["1h"]=60,["2h"]=120,Open=0}
local ROW=20
local USE_TIP={"Use","Fills New Hunt with this hunt, and your time as the timer. Nothing starts until you click Start Hunt."}

local function tag(src)
    if src=="db" then return U.paint("dim"," db") end
    if src=="mixed" then return U.paint("dim"," ~") end
    return ""
end
local function itemID(text)
    return tonumber(text:match("item:(%d+)") or text:match("^%s*(%d+)%s*$"))
end

function H.buildPlan(pl,open)
    local d=H.db
    pl.view,pl.goal,pl.item="Coach",d.coach.goal or GOAL,d.coach.item
    pl.band,pl.solo,pl.sort="near",false,"value"
    local draw
    local function redraw() if H.redraw then H.redraw() end end

    pl.views=U.at(U.segment(pl,VIEW_W,22,VIEWS,function() return pl.view end,function(v)
        pl.view,pl.sel=v,nil
        pl.sure=nil
        for _,l in ipairs({pl.find,pl.farms,pl.spots,pl.pick,pl.loops}) do l:top() end
        redraw()
    end,VIEW_TIP),pl,10,66)
    pl.sub=U.at(U.text(pl,"small","dim"),pl,10,96)

    ------------------------------------------------------------ Find item controls
    local input=U.input(pl,200,22,false)
    pl.input=input
    pl.amount=U.input(pl,50,22,true,function(v) if v>=1 then pl.goal,d.coach.goal=v,v redraw() end end)
    pl.amount.tip={"Amount","How many you want. Kills and time are for this amount."}
    local function choose(id,name,link)
        pl.item={id=id,name=name,link=link}
        d.coach.item=pl.item
        pl.picks,pl.sel=nil,nil
        for _,g in ipairs(d.items) do
            if g.id==id and not H.isTypeGoal(g) then pl.goal=math.max(1,g.goal-(g.n or 0)) end
        end
        d.coach.goal=pl.goal
        pl.find:top()
        H.setPreview(nil)
        redraw()
    end
    -- An item link or ID picks it; text searches the names you have looted and the database's.
    local function search()
        local text=input:GetText() or ""
        input:ClearFocus()
        local id=itemID(text)
        if id then
            local name,link=C_Item.GetItemInfo(id)
            if not name and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
            choose(id,name,link)
            return
        end
        if #text<3 then H.say("Type at least 3 letters, drag an item here, or shift-click one.") return end
        local low,seen,out=text:lower(),{},{}
        for iid,mobs in pairs(H.dropIndex()) do
            local nm
            for mid in pairs(mobs) do
                local x=H.shared.mobs[mid].items[iid]
                nm=nm or (x and x.nm)
            end
            local name=H.itemLabel(iid,nm)
            if name:lower():find(low,1,true) then seen[iid]=true out[#out+1]={id=iid,name=name} end
        end
        -- Herbs, ore, leather and fish you have gathered.
        for iid in pairs(H.nodeIndex()) do
            local name=H.itemLabel(iid)
            if not seen[iid] and name:lower():find(low,1,true) then seen[iid]=true out[#out+1]={id=iid,name=name} end
        end
        for _,x in ipairs(H.dbSearch(text,40)) do
            if not seen[x.id] then seen[x.id]=true out[#out+1]=x end
        end
        table.sort(out,function(a,b)
            if a.name~=b.name then return a.name<b.name end
            return a.id<b.id
        end)
        if #out==1 then choose(out[1].id,out[1].name) return end
        pl.picks,pl.item=out,nil
        pl.pick:top()
        redraw()
    end
    pl.search=search
    input:SetScript("OnEnterPressed",search)
    local function drop(self)
        local kind,id,link=GetCursorInfo()
        if kind=="item" then
            self:SetText(link or tostring(id))
            ClearCursor()
            search()
        end
    end
    input:SetScript("OnReceiveDrag",drop)
    input:SetScript("OnMouseUp",drop)
    local function paste(link)
        if pl:IsShown() and input:HasFocus() and type(link)=="string" and link:find("|Hitem:",1,true) then
            input:SetText(link)
            search()
            return true
        end
    end
    if hooksecurefunc then
        if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink",paste) end
        if HandleModifiedItemClick then hooksecurefunc("HandleModifiedItemClick",function(link)
            if IsModifiedClick and IsModifiedClick("CHATLINK") then paste(link) end
        end) end
    end
    pl.findButton=U.button(pl,60,22,"Find",search,{"Find","Drag an item here, shift-click one, or type part of its name or its ID."},"primary")

    ------------------------------------------------------------ Best farms controls
    pl.bandSeg=U.segment(pl,80,22,{"Near me","All levels"},function() return pl.band=="all" and "All levels" or "Near me" end,
        function(v) pl.band=v=="All levels" and "all" or "near" pl.sel=nil pl.farms:top() redraw() end,
        {["Near me"]={"Near your level","Mobs from 3 levels below you to 2 above."},["All levels"]={"All levels","Every mob with loot you or the database know."}})
    pl.soloCheck=U.check(pl,"Solo",function() return pl.solo end,function(v) pl.solo=v pl.sel=nil redraw() end,
        {"Solo","Normal mobs only: no elites or rares."})
    pl.sortSeg=U.segment(pl,56,22,{"Value/h","XP/h"},function() return pl.sort=="xp" and "XP/h" or "Value/h" end,
        function(v) pl.sort=v=="XP/h" and "xp" or "value" pl.sel=nil redraw() end,
        {["Value/h"]={"Value per hour","Loot value per kill times your kills per hour of that mob."},
         ["XP/h"]={"XP per hour","Only for mobs you have killed: XP per kill times your kills per hour of that mob."}})

    ------------------------------------------------------------ Coach: what you have, then three cards
    local function ask(k,v) d.coach[k]=v redraw() if H.drawSetup then H.drawSetup() end end
    pl.timeLabel=U.text(pl,"small","dim")
    pl.timeLabel:SetText("I have")
    pl.timeSeg=U.segment(pl,46,22,{"30m","1h","2h","Open"},function()
        for k,v in pairs(TIMES) do if v==d.coach.minutes then return k end end
    end,function(v) ask("minutes",TIMES[v]) end,{["30m"]={"30 minutes","A short trip counts more than a better rate far away."},
        ["1h"]={"1 hour"},["2h"]={"2 hours"},Open={"Open","No time limit: shown per hour, and no timer is set."}})
    pl.wantLabel=U.text(pl,"small","dim")
    pl.wantLabel:SetText("I want")
    pl.wantSeg=U.segment(pl,50,22,{"Gold","XP","Item"},function()
        return d.coach.want=="XP" and H.maxLevel() and "Gold" or d.coach.want
    end,function(v) ask("want",v) end,{Gold={"Gold","The most loot value, at your prices."},XP={"XP","The most experience. Only for mobs and places you know."},
        Item={"Item","The most of one item. Pick it in the box above."}})
    pl.cards={}
    for i=1,3 do
        local c=CreateFrame("Button",nil,pl,"BackdropTemplate")
        c:SetHeight(CARD_H)
        U.skin(c,"raised","line")
        c.rank=U.at(U.text(c,"title","accent","CENTER",20),c,8,11)
        c.rank:SetText(i)
        c.name=U.at(U.text(c,"normal","text"),c,34,10)
        c.where=U.at(U.text(c,"small","dim"),c,34,30)
        c.basis=U.at(U.text(c,"small","dim"),c,34,48)
        c.total=U.right(U.text(c,"number","gold","RIGHT",130),c,158,16)
        c.per=U.right(U.text(c,"small","dim","RIGHT",130),c,158,38)
        c.use=U.right(U.button(c,66,22,"Use",function()
            local x=c.value
            local err=x and H.coachUse(x)
            if err then H.say(err) return end
            if x and x.loop then return end
            H.refresh()
            open("Goals")
        end,USE_TIP,"primary"),c,78,26)
        c.go=U.right(U.button(c,60,22,"Go",function()
            local x=c.value
            if not x then return end
            if x.place then H.waypoint(x.place.map,x.place.x,x.place.y,x.name) elseif x.uiMap then H.openMap(x.uiMap) end
        end),c,12,26)
        c:SetScript("OnEnter",function(self)
            U.skin(self,"raised","accentDim")
            if self.value then U.tooltip(self,function(tip) H.coachTip(tip,self.value) end) end
        end)
        c:SetScript("OnLeave",function(self) U.skin(self,"raised","line") U.leave() end)
        pl.cards[i]=c
    end
    pl.none=U.text(pl,"small","dim")
    pl.none:SetWordWrap(true)
    local GOALS={Gold="loot value",XP="XP"}
    local function drawCoach()
        local want=pl.wantSeg.buttons[2].selected and "XP" or d.coach.want=="Item" and "Item" or "Gold"
        local rows=(want~="Item" or pl.item) and H.coach(H.coachAsk()) or {}
        for i,c in ipairs(pl.cards) do
            local x=rows[i]
            c.value=x
            c:SetShown(x~=nil)
            if x then
                c.name:SetText(x.name..(x.kind=="dungeon" and U.paint("dim","  ×"..x.runs) or ""))
                local trip=H.travelText(x)
                local where=x.zone~=x.name and x.zone or nil
                c.where:SetText(x.kind=="dungeon" and (H.shortTime(x.runLength).." a run") or (where or "")..(where and trip and "  •  " or "")..(trip or ""))
                c.basis:SetText(((x.deaths or 0)>0 and U.paint("bad",H.deathText(x.deaths)).."  •  " or "")..x.basis)
                local total,per=H.coachTotal(x,d.coach.minutes)
                c.total:SetText(total)
                c.per:SetText(per)
                c.use:SetText(x.loop and "Start" or "Use")
                c.use.tip=x.loop and {"Start","Walks this loop, in the running hunt or a new Free hunt."} or USE_TIP
                c.go:SetText(x.kind=="dungeon" and "Map" or "Go")
                c.go.tip=x.kind=="dungeon" and {"Map","Opens the dungeon's map."} or {"Go","Sets the waypoint arrow to it."}
                U.enable(c.go,x.place~=nil or x.uiMap~=nil)
            end
        end
        pl.sub:SetText(#rows==0 and "" or want=="Item" and ("Most %s%s, trips included."):format(H.itemLabel(pl.item.id,pl.item.name),d.coach.minutes>0 and " for your time" or "")
            or ("Best by %s%s, trips included."):format(GOALS[want],d.coach.minutes>0 and " for your time" or "")
                ..(want=="Gold" and H.selfFound() and "  Self-Found: vendor prices." or ""))
        pl.none:SetShown(#rows==0)
        pl.none:SetText(want=="Item" and (pl.item and "Nothing to suggest for "..H.itemLabel(pl.item.id,pl.item.name).." yet. Find item lists every known source."
                or "Drag an item into the box above, shift-click one, or type its name, then Find.")
            or H.lfd() and not H.dbReady() and "Reading the database…"
            or "Nothing to suggest yet. Save a few hunts of 10 minutes or more, or install LibForeverData (Polestar) for mobs you have not killed.")
    end

    ------------------------------------------------------------ Loops: this zone's, or one from your hunt
    pl.loopWant="Gold"
    pl.loopSeg=U.segment(pl,56,22,{"Value/h","XP/h"},function() return pl.loopWant=="XP" and "XP/h" or "Value/h" end,
        function(v) pl.loopWant=v=="XP/h" and "XP" or "Gold" H.setLoopPreview(nil) redraw() end,
        {["Value/h"]={"Value per hour","The round with the most loot value, at your prices."},
         ["XP/h"]={"XP per hour","The round with the most experience. Only mobs you have killed: XP is not in the database."}})
    pl.fromHunt=U.button(pl,96,22,"From this hunt",function() H.loopGo({kind="hunt"}) end,
        {"Loop from this hunt","A round through the places where you killed in this hunt. Needs 3 places, and no database."})
    local z=CreateFrame("Frame",nil,pl,"BackdropTemplate")
    z:SetHeight(62)
    U.skin(z,"raised","line")
    z.name=U.at(U.text(z,"normal","text"),z,12,9)
    z.what=U.at(U.text(z,"small","text"),z,12,28)
    z.note=U.at(U.text(z,"small","dim"),z,12,44)
    z.start=U.right(U.button(z,66,22,"Start",function()
        local err=z.value and H.loopStart(z.value)
        if err then H.say(err) end
    end,{"Start","Walks this loop, in the running hunt or a new Free hunt. The last line of the tracker guides you."},"primary"),z,78,20)
    z.map=U.right(U.button(z,60,22,"Map",function()
        if z.value then H.setLoopPreview(z.value) H.openMap(z.value.map) end
    end,{"Map","Shows the stops and the way on the world map."}),z,12,20)
    pl.zone=z
    local function loopLine(p)
        return table.concat({#p.stops.." stops","~"..H.shortTime(p.plan.lap).." a lap","~"..H.num(p.plan.kills).." kills/h",
            p.plan.value>0 and "~"..H.short(p.plan.value).."/h" or nil},"  •  ")..(p.want=="XP" and p.plan.xp>0 and "  •  ~"..H.num(p.plan.xp).." XP/h" or "")
    end

    ------------------------------------------------------------ Lists
    local function selectable(r)
        r.sel=r:CreateTexture(nil,"BORDER")
        r.sel:SetAllPoints()
        r.sel:SetColorTexture(1,.76,.3,.14)
        r.sel:Hide()
        r.click=function(self)
            if not self.value then return end
            pl.sel=self.value.key
            draw()
        end
    end
    local function list(build)
        return U.at(U.list(pl,12,ROW,680,function(r) selectable(r) build(r) end),pl,10,LIST_Y)
    end
    -- Find item: one row per mob that drops the item.
    pl.find=list(function(r)
        r.name=U.flex(r,6,436)
        r.level=U.rcell(r,388,44)
        r.where=U.rcell(r,254,130,"LEFT","small","dim")
        r.drop=U.rcell(r,186,64)
        r.kills=U.rcell(r,132,50)
        r.time=U.rcell(r,72,56)
        r.vh=U.rcell(r,4,64,"RIGHT","small","gold")
    end)
    pl.findHead=U.columns(pl.find,{{6,200,"LEFT","Source"},{388,44,"RIGHT","Level",true},{254,130,"LEFT","Where",true},
        {186,64,"RIGHT","Drop",true},{132,50,"RIGHT","Kills",true},{72,56,"RIGHT","Time",true},{4,64,"RIGHT","Value/h",true}})
    -- Several items match the text: pick one.
    pl.pick=list(function(r)
        r.icon=r:CreateTexture(nil,"ARTWORK")
        r.icon:SetSize(16,16)
        r.icon:SetPoint("LEFT",r,"LEFT",4,0)
        r.icon:SetTexCoord(.08,.92,.08,.92)
        r.name=U.flex(r,24,120)
        r.info=U.rcell(r,4,110,"RIGHT","small","dim")
        r.click=function(self) if self.value then choose(self.value.id,self.value.name) end end
    end)
    pl.pickHead=U.columns(pl.pick,{{24,200,"LEFT","Matching items"},{4,110,"RIGHT","Known sources",true}})
    pl.farms=list(function(r)
        r.name=U.flex(r,6,496)
        r.level=U.rcell(r,452,40)
        r.where=U.rcell(r,348,100,"LEFT","small","dim")
        r.per=U.rcell(r,292,52)
        r.vh=U.rcell(r,228,60,"RIGHT","small","gold")
        r.xp=U.rcell(r,168,56)
        r.top=U.rcell(r,44,120,"LEFT","small","dim")
        r.src=U.rcell(r,4,36,"LEFT","small","dim")
    end)
    pl.farmHead=U.columns(pl.farms,{{6,200,"LEFT","Mob"},{452,40,"RIGHT","Level",true},{348,100,"LEFT","Where",true},
        {292,52,"RIGHT","Per kill",true},{228,60,"RIGHT","Value/h",true},{168,56,"RIGHT","XP/h",true},{44,120,"LEFT","Top drops",true},
        {4,36,"LEFT","From",true}})
    pl.spots=list(function(r)
        r.name=U.flex(r,6,514)
        r.zone=U.rcell(r,380,130,"LEFT","small","dim")
        r.hunts=U.rcell(r,332,44)
        r.time=U.rcell(r,268,60)
        r.vh=U.rcell(r,200,64,"RIGHT","small","gold")
        r.xp=U.rcell(r,136,60)
        r.kills=U.rcell(r,78,54)
        r.last=U.rcell(r,4,70,"RIGHT","small","dim")
    end)
    pl.spotHead=U.columns(pl.spots,{{6,200,"LEFT","Spot"},{380,130,"LEFT","Zone",true},{332,44,"RIGHT","Hunts",true},
        {268,60,"RIGHT","Time",true},{200,64,"RIGHT","Value/h",true},{136,60,"RIGHT","XP/h",true},{78,54,"RIGHT","Kills/h",true},
        {4,70,"RIGHT","Last",true}})

    pl.loops=U.at(U.list(pl,9,ROW,680,function(r)
        selectable(r)
        r.name=U.flex(r,6,470)
        r.zone=U.rcell(r,362,104,"LEFT","small","dim")
        r.stops=U.rcell(r,312,44)
        r.laps=U.rcell(r,268,40)
        r.best=U.rcell(r,208,56)
        r.kills=U.rcell(r,148,56)
        r.vh=U.rcell(r,78,64,"RIGHT","small","gold")
        r.last=U.rcell(r,4,70,"RIGHT","small","dim")
    end),pl,10,LOOP_Y)
    pl.loopHead=U.columns(pl.loops,{{6,200,"LEFT","Saved loops"},{362,104,"LEFT","Zone",true},{312,44,"RIGHT","Stops",true},{268,40,"RIGHT","Laps",true},
        {208,56,"RIGHT","Best lap",true},{148,56,"RIGHT","Kills/h",true},{78,64,"RIGHT","Value/h",true},{4,70,"RIGHT","Last",true}})

    ------------------------------------------------------------ Footer
    pl.status=U.text(pl,"small","dim")
    pl.status:SetPoint("BOTTOMLEFT",pl,"BOTTOMLEFT",10,18)
    local function selected()
        local l=pl.view=="Best farms" and pl.farms or pl.view=="My spots" and pl.spots or pl.view=="Loops" and pl.loops or pl.find
        for _,x in ipairs(l.data or {}) do if x.key==pl.sel then return x end end
    end
    pl.selected=selected
    -- Hunt: adds the mob (and the item goal) to New Hunt, or to the running hunt.
    local function hunt(x)
        if x.loop then
            local err=H.loopStart(x.loop,x.loop)
            if err then H.say(err) end
            return
        end
        local dungeon=x.kind=="dungeon"
        if pl.view=="My spots" or (dungeon and pl.view=="Best farms") then
            local config=dungeon and x.dungeonInfo and x.dungeonInfo.config or x.spot and x.spot.config
            if d.state~="setup" then H.say("Stop the running hunt first, then load this "..(dungeon and "dungeon's hunt." or "spot.")) return end
            if not config then H.say("This "..(dungeon and "dungeon" or "spot").." has no hunt of 5 minutes or more to load.") return end
            H.loadPreset(config)
            open("Goals")
            return
        end
        if pl.view=="Find item" and pl.item then
            local have
            for _,g in ipairs(d.items) do if g.id==pl.item.id then have=true end end
            if not have then
                local name,link=C_Item.GetItemInfo(pl.item.id)
                local err=H.addItem({id=pl.item.id,item=true,name=name or pl.item.name or ("Item #"..pl.item.id),link=link,goal=pl.goal,bags=false})
                if err then H.say(err) return end
            end
        end
        if not dungeon and x.kind~="node" and not H.find(x.id) then
            local pace=H.mobPace(x.id)
            local goal=x.kills or math.max(10,math.floor(pace/10+.5)*10)
            local err=H.add(x.id,x.name,math.min(999999,goal))
            if err then H.say(err) return end
        end
        H.refresh()
        if d.state=="setup" then open("Goals") else H.editHunt() end
    end
    local function go(x)
        if x.loop then H.waypoint(x.loop.map,x.loop.stops[1].x,x.loop.stops[1].y,x.name)
        elseif x.spot then H.waypoint(x.spot.map,x.spot.x,x.spot.y,x.name)
        else H.goTo(x.id,x.name) end
    end
    local function map(x)
        if x.loop then H.setLoopPreview(x.loop) H.openMap(x.loop.map)
        elseif x.kind=="dungeon" then H.openMap(x.uiMap)
        elseif x.spot then H.openMap(x.spot.map)
        else H.showOnMap(x.id,x.name) end
    end
    local function act(xr,w,text,fn,tip,kind)
        local b=U.button(pl,w,22,text,function() local x=selected() if x then fn(x) end end,tip,kind)
        b:SetPoint("BOTTOMRIGHT",pl,"BOTTOMRIGHT",-xr,12)
        return b
    end
    pl.map=act(10,56,"Map",map,{"Map","Opens the world map where it lives, with its spawns marked."})
    pl.go=act(70,56,"Go",go,{"Go","Sets the waypoint arrow to where it lives, near you first."})
    pl.hunt=act(130,70,"Hunt",hunt,{"Hunt","Adds it to New Hunt (or the running hunt) with a kill goal for your amount."},"primary")
    pl.loop=act(206,56,"Loop",function(x) H.loopGo({kind="mob",id=x.id}) end,
        {"Loop","Plans a round through this mob's camps that takes about as long as it needs to come back, and starts it: in the running hunt, or a new Free hunt."})
    -- A saved loop goes after a second click.
    pl.drop=act(206,56,"Delete",function(x)
        if pl.sure~=x.key then pl.sure=x.key draw() return end
        pl.sure,pl.sel=nil,nil
        H.loopDelete(x.loop)
        draw()
    end,{"Delete","Forgets this saved loop. Your hunts stay."})
    -- Chase: the item shown in Find item, tried for with or without a hunt (Journal → Goals).
    pl.chase=U.button(pl,64,22,"Chase",function()
        if not pl.item then return end
        local c,err=H.chaseAdd(pl.item.link or pl.item.id)
        if not c then H.say(err) return end
        H.say("Chasing "..(c.link or c.name)..". Journal → Goals shows your tries and luck.")
        open("Chases")
    end,{"Chase","Counts every try at this item across hunts and characters: your chance by now, and a celebration when it drops."})
    pl.chase:SetPoint("BOTTOMRIGHT",pl,"BOTTOMRIGHT",-266,12)

    ------------------------------------------------------------ Drawing
    local function status()
        local pace,assumed=H.usualPace()
        local parts={"Pace "..H.num(pace).." kills/h"..(assumed and " (assumed until you save a 10-minute hunt)" or " (your median)")}
        if not d.settings.useDatabase then parts[#parts+1]="database off"
        elseif not H.lfd() then parts[#parts+1]="install LibForeverData (Polestar) for mobs you have not killed"
        else
            local ready,share=H.dbProgress()
            parts[#parts+1]=ready and ("database "..(H.dbVersion() or "on")) or ("reading the database "..math.floor(share*100).."%")
        end
        pl.status:SetText(table.concat(parts,"  •  "))
    end
    H.planProgress=function() if pl:IsShown() then status() end end
    H.planReady=function()
        H.farmsReset()
        if pl:IsShown() then draw() end
        if H.drawSetup then H.drawSetup() end
    end
    local function dungeonTip(r,x)
        U.tooltip(r,function(tip)
            local e=x.dungeonInfo
            tip:SetText(x.name,1,1,1)
            tip:AddLine((e and e.kind=="raid") and "Raid" or "Dungeon",.56,.6,.66)
            if x.perRun then
                tip:AddDoubleLine(pl.view=="Find item" and "Drops per run" or "Value per run",
                    pl.view=="Find item" and H.perRunText(x.perRun) or H.short(x.perRun),.8,.8,.8,1,1,1)
            end
            if x.runs then
                tip:AddDoubleLine("For "..H.group(pl.goal),H.group(x.runs).." runs  •  "..H.shortTime(x.time),.8,.8,.8,1,1,1)
                tip:AddDoubleLine("A run",H.shortTime(x.runLength)..(x.lenAssumed and " (assumed)" or " (resets included)"),.8,.8,.8,1,1,1)
            end
            if e then
                local vh,xh,_,perRun=H.dungeonRates(e)
                tip:AddLine(" ")
                tip:AddDoubleLine("Your runs",H.group(e.runs).."  •  "..H.duration(e.seconds),.8,.8,.8,1,1,1)
                tip:AddDoubleLine("Per run",H.short(perRun),.8,.8,.8,1,.84,.3)
                if vh>0 then tip:AddDoubleLine("Per hour",H.short(vh).."  (resets included)",.8,.8,.8,1,.84,.3) end
                if xh>0 then tip:AddDoubleLine("XP per hour",H.num(xh),.8,.8,.8,1,1,1) end
                if e.best then tip:AddDoubleLine("Best run",H.short(e.best.value).."  in "..H.duration(e.best.seconds),.8,.8,.8,1,1,1) end
                if e.config then tip:AddLine("Load: your best hunt here, from "..(e.char and H.charName(e.char) or "this account")..".",.56,.6,.66,true) end
            end
            local src=x.src
            if src and SRC_TIP[src] then tip:AddLine(SRC_TIP[src],.56,.6,.66,true) end
        end)
    end
    local function tipRow(r,x)
        if x.kind=="dungeon" then return dungeonTip(r,x) end
        U.tooltip(r,function(tip)
            tip:SetText(x.name,1,1,1)
            if x.level then tip:AddLine("Level "..x.level..(x.elite and "  elite" or "")..(x.rare and "  rare" or ""),.56,.6,.66) end
            if x.zone then tip:AddLine(x.zone..(x.dist and ("  •  "..H.group(math.floor(x.dist+.5)).." yd") or ""),.56,.6,.66) end
            if x.per then
                tip:AddDoubleLine("Drop rate",H.perKillText(x.per),.8,.8,.8,1,1,1)
                tip:AddDoubleLine("For "..H.group(pl.goal),H.group(x.kills).." kills  •  "..H.shortTime(x.time),.8,.8,.8,1,1,1)
            end
            local v,src=H.mobPerKill(x.id)
            if v and v>0 then tip:AddDoubleLine("Loot per kill","~"..H.short(v),.8,.8,.8,1,.84,.3) end
            for _,t in ipairs(H.topDrops(x.id,4)) do
                tip:AddDoubleLine(H.itemLabel(t.id),H.pct(t.chance)..(t.src=="db" and "  db" or ""),.7,.7,.7,.8,.8,.8)
            end
            local pace,from=H.mobPace(x.id)
            tip:AddDoubleLine("Pace",H.num(pace).." kills/h",.8,.8,.8,1,1,1)
            tip:AddLine("Pace from "..H.PACE_FROM[from]..".",.56,.6,.66,true)
            local s=x.src or src
            if s and SRC_TIP[s] then tip:AddLine(SRC_TIP[s],.56,.6,.66,true) end
            if x.dungeon then tip:AddLine("Lives in a dungeon.",.95,.6,.3) end
        end)
    end
    local function nodeTip(r,x)
        U.tooltip(r,function(tip)
            local function line(k,v,g) tip:AddDoubleLine(k,v,.8,.8,.8,1,g and .84 or 1,g and .3 or 1) end
            tip:SetText(x.name,1,1,1)
            if x.zone then tip:AddLine(x.zone..(x.dist and ("  •  "..H.group(math.floor(x.dist+.5)).." yd") or ""),.56,.6,.66) end
            line("You gathered",H.group(x.gathered).." node"..(x.gathered==1 and "" or "s"))
            line("Yields",H.perNodeText(x.per))
            line("For "..H.group(pl.goal),H.group(x.kills).." nodes"..(x.time and ("  •  "..H.shortTime(x.time)) or ""))
            if x.pace then line("Pace",H.num(x.pace).." nodes/h") end
            if x.valueHour then line("Value",H.short(x.valueHour).."/h",true) end
            tip:AddLine(x.pace and "Pace over every hunt in which you gathered it, fighting included."
                or "The time shows once you have gathered 5 of them.",.56,.6,.66,true)
            if not x.place then tip:AddLine("No known place for it.",.56,.6,.66,true) end
        end)
    end
    local function mark(r,x) r.sel:SetShown(x.key==pl.sel) end
    local function drawFind()
        if pl.picks then
            pl.sub:SetText(#pl.picks==0 and "No item with that name is known yet." or (#pl.picks.." items match. Pick one."))
            pl.pick:set(pl.picks,function(r,x)
                r.icon:SetTexture(U.itemIcon(x.id))
                r.name:SetText(x.name)
                local n=0
                for _ in pairs(H.dropIndex()[x.id] or {}) do n=n+1 end
                for _ in pairs(H.nodeIndex()[x.id] or {}) do n=n+1 end
                local db=#H.dbDrops(x.id)
                r.info:SetText((n>0 and (n.." yours") or "")..(n>0 and db>0 and ", " or "")..(db>0 and (db.." db") or ""))
                r.sel:Hide()
            end,"No item with that name is known yet.")
            return
        end
        if not pl.item then
            pl.sub:SetText("Drag an item here, shift-click one, or type its name, then Find.")
            pl.find:set({},function() end,"Pick an item to see what yields it, how often, and the time your goal takes.")
            return
        end
        local rows=H.findItem(pl.item.id,pl.goal)
        for _,x in ipairs(rows) do x.key=x.id end
        local name=H.itemLabel(pl.item.id,pl.item.name)
        pl.sub:SetText(("%s  ×%s  •  %d source%s  •  at your pace for each"):format(name,H.group(pl.goal),#rows,#rows==1 and "" or "s"))
        pl.find:set(rows,function(r,x)
            local dungeon,node=x.kind=="dungeon",x.kind=="node"
            r.name:SetText(x.name..((x.rare and U.paint("warn","  rare")) or (x.elite and U.paint("warn","  elite")) or "")
                ..(x.dungeon and U.paint("dim","  dungeon") or ""))
            r.level:SetText(x.level or "—")
            r.where:SetText(dungeon and U.paint("dim","inside") or ((x.zone or "—")..(x.dist and ("  "..H.group(math.floor(x.dist/10+.5)*10).." yd") or "")))
            r.drop:SetText((node and (("%.1f"):format(x.per):gsub("%.0$","").." each") or dungeon and (x.perRun>=1 and ("%.1f/run"):format(x.perRun) or ("1/%.1f runs"):format(1/x.perRun)) or H.pct(x.chance))..tag(x.src))
            r.kills:SetText(node and (H.group(x.kills)..(x.kills<1000 and " node"..(x.kills==1 and "" or "s") or "")) or dungeon and (H.group(x.runs).." run"..(x.runs==1 and "" or "s")) or H.group(x.kills))
            r.time:SetText(x.time and H.shortTime(x.time) or "—")
            r.vh:SetText(x.valueHour and H.short(x.valueHour) or "—")
            r.enter=function(self) if node then nodeTip(self,x) else tipRow(self,x) end end
            mark(r,x)
        end,"Nothing you or the database know yields "..name.." yet. Herbs and ore show once you have gathered one.")
    end
    local function drawFarms()
        local rows=H.bestFarms({band=pl.band,solo=pl.solo,sort=pl.sort})
        for _,x in ipairs(rows) do x.key=x.id end
        local level=UnitLevel and UnitLevel("player")
        pl.sub:SetText(("%d mob%s  •  value per kill × your pace for each"):format(#rows,#rows==1 and "" or "s")
            ..(pl.band=="near" and type(level)=="number" and ("  •  levels "..math.max(1,level-3).."-"..(level+2)) or ""))
        pl.farms:set(rows,function(r,x)
            r.name:SetText(x.name..(x.elite and U.paint("warn","  elite") or ""))
            r.level:SetText(x.level or "—")
            r.where:SetText(x.zone or "—")
            r.per:SetText(H.short(x.perKill or x.perRun or 0)..(x.kind=="dungeon" and U.paint("dim","/r") or ""))
            r.vh:SetText(H.short(x.valueHour))
            r.xp:SetText(x.xpHour and H.num(x.xpHour) or "—")
            local tops={}
            for _,t in ipairs(x.top) do tops[#tops+1]=H.itemLabel(t.id) end
            r.top:SetText(table.concat(tops,", "))
            r.src:SetText(x.src or "")
            r.enter=function(self) tipRow(self,x) end
            mark(r,x)
        end,H.lfd() and not H.dbReady() and "Reading the database…"
            or "Nothing to rank yet. Save a few hunts, or install LibForeverData (Polestar) for mobs you have not killed.")
    end
    local function drawSpots()
        local rows={}
        for i,spot in ipairs(H.spots()) do
            local name,mob=H.spotName(spot)
            local v,xp,k=H.spotRates(spot)
            rows[#rows+1]={key="spot"..i..":"..spot.map..":"..spot.x..":"..spot.y,spot=spot,name=name,id=mob,v=v,xp=xp,k=k}
        end
        local spots=#rows
        for _,e in ipairs(H.dungeons()) do
            local v,xp,k,perRun=H.dungeonRates(e)
            rows[#rows+1]={key="dungeon:"..e.name,kind="dungeon",dungeonInfo=e,name=e.name,uiMap=e.uiMap,v=v,xp=xp,k=k,perRun=perRun}
        end
        table.sort(rows,function(a,b) if a.v~=b.v then return a.v>b.v end return a.key<b.key end)
        local dungeons=#rows-spots
        pl.sub:SetText(#rows>0 and ("%d spot%s and %d dungeon%s from your saved hunts on all characters. Coins on the world map mark the spots."):format(
            spots,spots==1 and "" or "s",dungeons,dungeons==1 and "" or "s")
            or "Spots and dungeons come from your saved hunts.")
        pl.spots:set(rows,function(r,x)
            local spot,e=x.spot,x.dungeonInfo
            r.name:SetText(x.name..(e and U.paint("dim",e.kind=="raid" and "  raid" or "  dungeon") or ""))
            r.zone:SetText(e and U.paint("dim",H.short(x.perRun).." a run") or spot.zone or H.mapName(spot.map) or "—")
            r.hunts:SetText(e and (H.group(e.runs).." runs") or H.group(spot.hunts))
            r.time:SetText(H.duration((e or spot).seconds))
            r.vh:SetText(H.short(x.v))
            r.xp:SetText(x.xp>0 and H.num(x.xp) or "—")
            r.kills:SetText(H.num(x.k))
            local last=(e or spot).last
            r.last:SetText(last and H.ago(H.now()-last) or "")
            r.enter=function(self)
                if e then dungeonTip(self,x)
                else U.tooltip(self,function(tip) H.pinTip(tip,{kind="spot",spot=spot}) end) end
            end
            mark(r,x)
        end,"No spots yet. Finish a hunt and it appears here: spots outside, dungeons from their runs.")
    end
    local function drawLoops()
        local want=pl.loopWant=="XP" and not H.maxLevel() and "XP" or "Gold"
        local p,why=H.zoneLoop(want)
        z.value=p
        local map=H.here()
        z.name:SetText("Best loop"..(map and H.mapName(map) and " in "..H.mapName(map) or " of this zone"))
        z.what:SetText(p and loopLine(p) or why or "")
        -- Who is on it, most first.
        local n,list={},{}
        for _,s in ipairs(p and p.stops or {}) do
            if not n[s.name] then list[#list+1]=s.name end
            n[s.name]=(n[s.name] or 0)+1
        end
        table.sort(list,function(a,b) if n[a]~=n[b] then return n[a]>n[b] end return a<b end)
        while #list>3 do table.remove(list) end
        z.note:SetText(p and "Estimated. "..table.concat(list,", ") or "")
        U.enable(z.start,p~=nil)
        U.enable(z.map,p~=nil)
        pl.fromHunt:SetShown(d.state~="setup")
        U.enable(pl.fromHunt,H.loopPlaces()>=3)
        pl.loopSeg:refresh()
        U.enable(pl.loopSeg.buttons[2],not H.maxLevel())
        local rows={}
        for _,l in ipairs(H.loops()) do
            local v,xp,k=H.spotRates(l)
            rows[#rows+1]={key="loop"..l.id,loop=l,name=l.name,v=v,xp=xp,k=k}
        end
        pl.loops:set(rows,function(r,x)
            local l=x.loop
            r.name:SetText(x.name)
            r.zone:SetText(l.zone or "—")
            r.stops:SetText(#l.stops)
            r.laps:SetText(H.group(l.laps))
            r.best:SetText(l.best and H.lapText(l.best) or "—")
            r.kills:SetText(l.seconds>=60 and H.num(x.k) or "—")
            r.vh:SetText(l.seconds>=60 and H.short(x.v) or "—")
            r.last:SetText(l.last and H.ago(H.now()-l.last) or "")
            r.enter=function(self) U.tooltip(self,function(tip)
                local function line(k,v,g) tip:AddDoubleLine(k,v,.8,.8,.8,1,g and .84 or 1,g and .3 or 1) end
                tip:SetText(x.name.." loop",1,1,1)
                if l.zone then tip:AddLine(l.zone,.56,.6,.66) end
                line("Planned","~"..H.lapText(l.plan.lap).." a lap")
                line("Walked",H.group(l.laps).." lap"..(l.laps==1 and "" or "s").."  •  "..H.duration(l.seconds))
                if l.seconds>=60 then
                    line("Value",H.short(x.v).."/h",true)
                    if x.xp>0 then line("XP",H.num(x.xp).."/h") end
                end
                if l.char then line("Saved by",H.charName(l.char)) end
            end) end
            mark(r,x)
        end,"No saved loops yet. Right-click the loop in the tracker, or use the recap after a hunt, to keep one.")
    end
    draw=function()
        H.dbStart()
        local v=pl.view
        local find,farms,spots,coach,loops=v=="Find item",v=="Best farms",v=="My spots",v=="Coach",v=="Loops"
        local box=find or (coach and d.coach.want=="Item")
        local cards=coach and not (box and pl.picks)
        for _,w in ipairs({input,pl.amount,pl.findButton}) do w:SetShown(box) end
        for _,w in ipairs({pl.timeLabel,pl.timeSeg,pl.wantLabel,pl.wantSeg}) do w:SetShown(cards) end
        for _,w in ipairs({pl.map,pl.go,pl.hunt}) do w:SetShown(not coach) end
        pl.none:Hide()
        if not cards then for _,c in ipairs(pl.cards) do c:Hide() end end
        U.at(pl.sub,pl,10,cards and 124 or 96)
        for _,w in ipairs({pl.bandSeg,pl.soloCheck,pl.sortSeg}) do w:SetShown(farms) end
        pl.find:SetShown(find and not pl.picks)
        for _,c in ipairs(pl.findHead) do c:SetShown(find and not pl.picks) end
        pl.pick:SetShown(box and pl.picks~=nil)
        for _,c in ipairs(pl.pickHead) do c:SetShown(box and pl.picks~=nil) end
        pl.farms:SetShown(farms)
        for _,c in ipairs(pl.farmHead) do c:SetShown(farms) end
        pl.spots:SetShown(spots)
        for _,c in ipairs(pl.spotHead) do c:SetShown(spots) end
        for _,w in ipairs({pl.loops,pl.zone,pl.loopSeg,pl.fromHunt}) do w:SetShown(loops) end
        for _,c in ipairs(pl.loopHead) do c:SetShown(loops) end
        pl.sub:SetShown(not loops)
        pl.views:refresh()
        pl.bandSeg:refresh()
        pl.sortSeg:refresh()
        pl.soloCheck:refresh()
        U.number(pl.amount,pl.goal)
        if cards then
            pl.timeSeg:refresh()
            pl.wantSeg:refresh()
            U.enable(pl.wantSeg.buttons[2],not H.maxLevel())
            drawCoach()
        elseif box then drawFind() elseif farms then drawFarms() elseif loops then drawLoops() else drawSpots() end
        local x=selected()
        local dungeon=x and x.kind=="dungeon"
        U.enable(pl.hunt,x~=nil)
        local nowhere=x and x.kind=="node" and not x.place
        U.enable(pl.go,x~=nil and not dungeon and not nowhere)
        U.enable(pl.map,x~=nil and (not dungeon or x.uiMap~=nil) and not nowhere)
        pl.chase:SetShown(find and pl.item~=nil and not pl.picks)
        pl.loop:SetShown((find and not pl.picks) or farms)
        U.enable(pl.loop,x~=nil and not x.kind and not x.dungeon and H.lfd()~=nil)
        pl.drop:SetShown(loops)
        U.enable(pl.drop,x~=nil)
        pl.drop:SetText(x and pl.sure==x.key and "Sure?" or "Delete")
        pl.status:SetWidth(pl.iw-(pl.chase:IsShown() and 344 or 270))
        local chased=pl.item and H.chase(pl.item.id)
        U.enable(pl.chase,pl.item~=nil and not (chased and not chased.done))
        local load=spots or (farms and dungeon)
        pl.hunt:SetText(loops and "Start" or load and "Load" or "Hunt")
        pl.hunt.tip=loops and {"Start","Walks this loop, in the running hunt or a new Free hunt."}
            or load and {"Load","Loads the best hunt here into New Hunt."}
            or x and x.kind=="node" and {"Hunt","Adds the item goal to New Hunt, or to the running hunt."}
            or {"Hunt","Adds it to New Hunt (or the running hunt) with a kill goal for your amount."}
        status()
    end
    -- Opens on an item (from New Hunt or /hm plan).
    function H.planItem(id)
        pl.view="Find item"
        if id then
            local name,link=C_Item.GetItemInfo(id)
            if not name and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
            choose(id,name,link)
        end
    end
    function H.planView(v) pl.view,pl.sel=v,nil end
    function H.planSearch(text)
        if pl.view~="Coach" or d.coach.want~="Item" then pl.view="Find item" end
        input:SetText(text or "")
        search()
    end
    local function layout(w,h)
        local iw=w-20
        U.at(input,pl,X,66)
        input:SetWidth(math.max(120,iw-X-130))
        U.right(pl.amount,pl,80,66)
        U.right(pl.findButton,pl,10,66)
        U.at(pl.bandSeg,pl,X,66)
        U.at(pl.soloCheck,pl,X+166,68)
        pl.soloCheck:SetWidth(46)
        U.at(pl.timeLabel,pl,10,100)
        U.at(pl.timeSeg,pl,50,95)
        U.at(pl.wantLabel,pl,252,100)
        U.at(pl.wantSeg,pl,294,95)
        for i,c in ipairs(pl.cards) do
            U.at(c,pl,10,CARD_Y+(i-1)*(CARD_H+6))
            c:SetWidth(iw)
            for _,t in ipairs({c.name,c.where,c.basis}) do t:SetWidth(iw-34-158-136) end
        end
        U.at(pl.none,pl,10,CARD_Y+4)
        pl.none:SetWidth(iw)
        U.right(pl.sortSeg,pl,10,66)
        pl.sub:SetWidth(iw)
        pl.iw=iw
        U.right(pl.loopSeg,pl,10,66)
        U.right(pl.fromHunt,pl,128,66)
        U.at(pl.zone,pl,10,96)
        pl.zone:SetWidth(iw)
        for _,t in ipairs({z.name,z.what,z.note}) do t:SetWidth(iw-12-160) end
        pl.loops:resize(iw,math.floor((h-LOOP_Y-44)/ROW))
        local rows=math.floor((h-LIST_Y-44)/ROW)
        for _,l in ipairs({pl.find,pl.pick,pl.farms,pl.spots}) do l:resize(iw,rows) end
    end
    return draw,layout
end
