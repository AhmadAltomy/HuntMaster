local _,H=...
local U=H.U
-- Journal → Plan: Find item (which mobs drop it and how long your goal takes), Best farms
-- (what pays most near your level) and My spots (where you hunted, best first). The
-- buttons below act on the selected row: Hunt, Go (waypoint) and Map.
local VIEWS={"Find item","Best farms","My spots"}
local VIEW_TIP={["Find item"]={"Find item","Which mobs drop an item, how often, and how long your goal takes at your pace."},
    ["Best farms"]={"Best farms","Mobs near your level by loot value per hour, at your prices and pace."},
    ["My spots"]={"My spots","Where your saved hunts happened, best value per hour first."}}
local SRC_TIP={you="From your own kills.",mixed="Your kills blended with the database.",db="From the database (LibForeverData): no drops of yours yet."}
local GOAL=20
local LIST_Y=126
local ROW=20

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
    pl.view,pl.goal="Find item",GOAL
    pl.band,pl.solo,pl.sort="near",false,"value"
    local draw
    local function redraw() if H.redraw then H.redraw() end end

    pl.views=U.at(U.segment(pl,90,22,VIEWS,function() return pl.view end,function(v)
        pl.view,pl.sel=v,nil
        for _,l in ipairs({pl.find,pl.farms,pl.spots,pl.pick}) do l:top() end
        redraw()
    end,VIEW_TIP),pl,10,66)
    pl.sub=U.at(U.text(pl,"small","dim"),pl,10,96)

    ------------------------------------------------------------ Find item controls
    local input=U.input(pl,200,22,false)
    pl.input=input
    pl.amount=U.input(pl,50,22,true,function(v) if v>=1 then pl.goal=v redraw() end end)
    pl.amount.tip={"Amount","How many you want. Kills and time are for this amount."}
    local function choose(id,name,link)
        pl.item={id=id,name=name,link=link}
        pl.picks,pl.sel=nil,nil
        for _,g in ipairs(d.items) do
            if g.id==id and not H.isTypeGoal(g) then pl.goal=math.max(1,g.goal-(g.n or 0)) end
        end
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
    pl.bandSeg=U.segment(pl,88,22,{"Near me","All levels"},function() return pl.band=="all" and "All levels" or "Near me" end,
        function(v) pl.band=v=="All levels" and "all" or "near" pl.sel=nil pl.farms:top() redraw() end,
        {["Near me"]={"Near your level","Mobs from 3 levels below you to 2 above."},["All levels"]={"All levels","Every mob with loot you or the database know."}})
    pl.soloCheck=U.check(pl,"Solo",function() return pl.solo end,function(v) pl.solo=v pl.sel=nil redraw() end,
        {"Solo","Normal mobs only: no elites or rares."})
    pl.sortSeg=U.segment(pl,62,22,{"Value/h","XP/h"},function() return pl.sort=="xp" and "XP/h" or "Value/h" end,
        function(v) pl.sort=v=="XP/h" and "xp" or "value" pl.sel=nil redraw() end,
        {["Value/h"]={"Value per hour","Loot value per kill times your usual kills per hour."},
         ["XP/h"]={"XP per hour","Only for mobs you have killed: XP per kill times your usual kills per hour."}})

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
    pl.findHead=U.columns(pl.find,{{6,200,"LEFT","Mob"},{388,44,"RIGHT","Level",true},{254,130,"LEFT","Where",true},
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

    ------------------------------------------------------------ Footer
    pl.status=U.text(pl,"small","dim")
    pl.status:SetPoint("BOTTOMLEFT",pl,"BOTTOMLEFT",10,18)
    local function selected()
        local l=pl.view=="Best farms" and pl.farms or pl.view=="My spots" and pl.spots or pl.find
        for _,x in ipairs(l.data or {}) do if x.key==pl.sel then return x end end
    end
    pl.selected=selected
    -- Hunt: adds the mob (and the item goal) to New Hunt, or to the running hunt.
    local function hunt(x)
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
        if not dungeon and not H.find(x.id) then
            local pace=H.usualPace()
            local goal=x.kills or math.max(10,math.floor(pace/10+.5)*10)
            local err=H.add(x.id,x.name,math.min(999999,goal))
            if err then H.say(err) return end
        end
        H.refresh()
        if d.state=="setup" then open("Goals") else H.editHunt() end
    end
    local function go(x)
        if x.spot then H.waypoint(x.spot.map,x.spot.x,x.spot.y,x.name)
        else H.goTo(x.id,x.name) end
    end
    local function map(x)
        if x.kind=="dungeon" then
            if InCombatLockdown and InCombatLockdown() then H.say("The map opens after combat.") return end
            if x.uiMap and OpenWorldMap then OpenWorldMap(x.uiMap) end
        elseif x.spot then
            if InCombatLockdown and InCombatLockdown() then H.say("The map opens after combat.") return end
            if OpenWorldMap then OpenWorldMap(x.spot.map) end
            H.mapRefresh()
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
    -- Chase: the item shown in Find item, tried for with or without a hunt (Journal → Goals).
    pl.chase=U.button(pl,64,22,"Chase",function()
        if not pl.item then return end
        local c,err=H.chaseAdd(pl.item.link or pl.item.id)
        if not c then H.say(err) return end
        H.say("Chasing "..(c.link or c.name)..". Journal → Goals shows your tries and luck.")
        open("Chases")
    end,{"Chase","Counts every try at this item across hunts and characters: your chance by now, and a celebration when it drops."})
    pl.chase:SetPoint("BOTTOMRIGHT",pl,"BOTTOMRIGHT",-206,12)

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
    H.planReady=function() H.farmsReset() if pl:IsShown() then draw() end end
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
                if e.config then tip:AddLine("Load: your best hunt here, from "..(e.char or "this account")..".",.56,.6,.66,true) end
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
            local s=x.src or src
            if s and SRC_TIP[s] then tip:AddLine(SRC_TIP[s],.56,.6,.66,true) end
            if x.dungeon then tip:AddLine("Lives in a dungeon.",.95,.6,.3) end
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
                local db=#H.dbDrops(x.id)
                r.info:SetText((n>0 and (n.." yours") or "")..(n>0 and db>0 and ", " or "")..(db>0 and (db.." db") or ""))
                r.sel:Hide()
            end,"No item with that name is known yet.")
            return
        end
        if not pl.item then
            pl.sub:SetText("Drag an item here, shift-click one, or type its name, then Find.")
            pl.find:set({},function() end,"Pick an item to see every mob that drops it, its drop rate and the time your goal takes.")
            return
        end
        local rows,pace,assumed=H.findItem(pl.item.id,pl.goal)
        for _,x in ipairs(rows) do x.key=x.id end
        local name=H.itemLabel(pl.item.id,pl.item.name)
        pl.sub:SetText(("%s  ×%s  •  %d mob%s drop it  •  at %s kills/h%s"):format(name,H.group(pl.goal),#rows,#rows==1 and "" or "s",
            H.num(pace),assumed and " (assumed)" or ""))
        pl.find:set(rows,function(r,x)
            local dungeon=x.kind=="dungeon"
            r.name:SetText(x.name..((x.rare and U.paint("warn","  rare")) or (x.elite and U.paint("warn","  elite")) or "")
                ..(x.dungeon and U.paint("dim","  dungeon") or ""))
            r.level:SetText(x.level or "—")
            r.where:SetText(dungeon and U.paint("dim","inside") or ((x.zone or "—")..(x.dist and ("  "..H.group(math.floor(x.dist/10+.5)*10).." yd") or "")))
            r.drop:SetText((dungeon and (x.perRun>=1 and ("%.1f/run"):format(x.perRun) or ("1/%.1f runs"):format(1/x.perRun)) or H.pct(x.chance))..tag(x.src))
            r.kills:SetText(dungeon and (H.group(x.runs).." run"..(x.runs==1 and "" or "s")) or H.group(x.kills))
            r.time:SetText(H.shortTime(x.time))
            r.vh:SetText(x.valueHour and H.short(x.valueHour) or "—")
            r.enter=function(self) tipRow(self,x) end
            mark(r,x)
        end,"Nothing you or the database know drops "..name.." yet.")
    end
    local function drawFarms()
        local rows,pace,assumed=H.bestFarms({band=pl.band,solo=pl.solo,sort=pl.sort})
        for _,x in ipairs(rows) do x.key=x.id end
        local level=UnitLevel and UnitLevel("player")
        pl.sub:SetText(("%d mob%s  •  value per kill × %s kills/h%s"):format(#rows,#rows==1 and "" or "s",H.num(pace),assumed and " (assumed)" or "")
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
            or "Spots and dungeons come from hunts saved from 4.0 and 4.1 on.")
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
    draw=function()
        H.dbStart()
        local v=pl.view
        local find,farms,spots=v=="Find item",v=="Best farms",v=="My spots"
        for _,w in ipairs({input,pl.amount,pl.findButton}) do w:SetShown(find) end
        for _,w in ipairs({pl.bandSeg,pl.soloCheck,pl.sortSeg}) do w:SetShown(farms) end
        pl.find:SetShown(find and not pl.picks)
        for _,c in ipairs(pl.findHead) do c:SetShown(find and not pl.picks) end
        pl.pick:SetShown(find and pl.picks~=nil)
        for _,c in ipairs(pl.pickHead) do c:SetShown(find and pl.picks~=nil) end
        pl.farms:SetShown(farms)
        for _,c in ipairs(pl.farmHead) do c:SetShown(farms) end
        pl.spots:SetShown(spots)
        for _,c in ipairs(pl.spotHead) do c:SetShown(spots) end
        pl.views:refresh()
        pl.bandSeg:refresh()
        pl.sortSeg:refresh()
        pl.soloCheck:refresh()
        U.number(pl.amount,pl.goal)
        if find then drawFind() elseif farms then drawFarms() else drawSpots() end
        local x=selected()
        local dungeon=x and x.kind=="dungeon"
        U.enable(pl.hunt,x~=nil)
        U.enable(pl.go,x~=nil and not dungeon)
        U.enable(pl.map,x~=nil and (not dungeon or x.uiMap~=nil))
        pl.chase:SetShown(find and pl.item~=nil and not pl.picks)
        local chased=pl.item and H.chase(pl.item.id)
        U.enable(pl.chase,pl.item~=nil and not (chased and not chased.done))
        local load=spots or (farms and dungeon)
        pl.hunt:SetText(load and "Load" or "Hunt")
        pl.hunt.tip=load and {"Load","Loads the best hunt here into New Hunt."}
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
        pl.view="Find item"
        input:SetText(text or "")
        search()
    end
    local function layout(w,h)
        local iw=w-20
        U.at(input,pl,290,66)
        input:SetWidth(math.max(120,iw-290-130))
        U.right(pl.amount,pl,80,66)
        U.right(pl.findButton,pl,10,66)
        U.at(pl.bandSeg,pl,290,66)
        U.at(pl.soloCheck,pl,474,68)
        pl.soloCheck:SetWidth(60)
        U.right(pl.sortSeg,pl,10,66)
        pl.sub:SetWidth(iw)
        pl.status:SetWidth(iw-290)
        local rows=math.floor((h-LIST_Y-44)/ROW)
        for _,l in ipairs({pl.find,pl.pick,pl.farms,pl.spots}) do l:resize(iw,rows) end
    end
    return draw,layout
end
