local _,H=...
local U=H.U
-- Default size and resize bounds.
-- MINH fits the tallest Settings column (Hunting) above the window's bottom edge.
local W0,H0,MINW,MINH,MAXW,MAXH=700,460,640,430,1100,900
local TABS={"Current","Plan","Chases","History","Records","Presets","Settings"}
-- Big drops: the raid-marker star (fonts may not have a star character).
local STAR="|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0|t"
local TAB_LABEL={Current="Current hunt",Plan="Plan",Chases="Goals",History="History",Records="Records",Presets="Presets",Settings="Settings"}
local SOURCE={HuntMaster="AH scan",["Naowh*"]="Naowh*",Auctionator="Auctionator",Vendor="Vendor",
    Unpriced="No price",Loading="Loading"}
local RECORDS={
    {"Estimated value","Best hunt value","money"},{"Value/hour","Best value per hour","money"},
    {"Best drop","Best item (each)","money"},{"Kills","Most kills","number"},
    {"Kills/hour","Best kills per hour","number"},{"XP/hour","Best XP per hour","number"},
    {"Active seconds","Longest hunt","time"},
}
local function sorted(map)
    local list={}
    for k in pairs(map) do list[#list+1]=k end
    table.sort(list,function(a,b) return a:lower()<b:lower() end)
    return list
end
local function rate(x,t) return t>0 and x*3600/t or 0 end
local function when(t) return date and t and date("%a %d %b  %H:%M",t) or "" end
local function day(t) return date and t and date("%d %b %H:%M",t) or "" end
local function signed(v) return (v>=0 and "+" or "-")..H.short(math.abs(v)) end

-- Name prompt shared by Save, Rename and Copy.
StaticPopupDialogs.HUNTMASTER_NAME={
    text="%s",button1=ACCEPT or "Accept",button2=CANCEL or "Cancel",hasEditBox=1,maxLetters=40,
    timeout=0,whileDead=true,hideOnEscape=true,
    OnShow=function(self,data)
        local e=self.editBox or self.EditBox or (self.GetEditBox and self:GetEditBox())
        if e and data then e:SetText(data.default or "") e:HighlightText() end
    end,
    OnAccept=function(self,data)
        local e=self.editBox or self.EditBox or (self.GetEditBox and self:GetEditBox())
        if e and data then data.done((e:GetText() or ""):match("^%s*(.-)%s*$")) end
    end,
    EditBoxOnEnterPressed=function(self)
        local p=self:GetParent()
        local b=p.button1 or (p.GetButton1 and p:GetButton1()) or (p.ButtonContainer and p.ButtonContainer.Button1)
        if b then b:Click() end
    end,
    EditBoxOnEscapePressed=function(self) self:GetParent():Hide() end,
}
local function ask(prompt,default,done)
    StaticPopup_Show("HUNTMASTER_NAME",prompt,nil,{default=default,done=done})
end

local function title(x)
    return x.name or (H.runsLabel and H.runsLabel(x)) or x.zone or ("Hunt #"..x.id)
end

function H.buildBook()
    local d=H.db
    local S=d.settings
    local f=U.window("HuntMasterJournal",W0,H0,"HuntMaster Journal")
    f:SetPoint("CENTER")
    local tab,record,draw="Current"
    local hp,hi,re,pr,st,drawMobs,drawPlan,layoutPlan,drawGoals,layoutGoals
    local pages,tabs={},{}
    local function open(t,r)
        if t=="Goals" then
            if d.state=="setup" then f:Hide() H.setup:Show() H.drawSetup() return end
            t="Current"
        end
        if t=="Loot" then t="Current" end
        -- The Plan tab can open on an item: r is its ID there, not a saved hunt.
        if t=="Plan" then
            if r then H.planItem(r) end
            r=nil
        end
        if t~=tab or r~=record then
            for _,l in ipairs({hp.list,hi.list,pr.list}) do l:top() end
        end
        tab,record=t,r
        f:Show()
        f:Raise()
        draw()
    end
    H.book=open
    H.closeBook=function() f:Hide() end
    for i,t in ipairs(TABS) do
        tabs[t]=U.at(U.button(f,84,22,TAB_LABEL[t],function() open(t) end),f,10+(i-1)*88,34)
        local p=CreateFrame("Frame",nil,f)
        p:SetPoint("TOPLEFT",f,"TOPLEFT",0,0)
        p:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",0,0)
        pages[t]=p
    end
    f.count=U.right(U.text(f.head,"small","dim","RIGHT",120),f.head,30,8)
    f.pages,f.tabs=pages,tabs

    ------------------------------------------------------------ Hunt view
    hp=pages.Current
    hp.title=U.at(U.text(hp,"title","text"),hp,10,66)
    hp.sub=U.at(U.text(hp,"small","dim"),hp,10,84)
    -- One line: the cards sit right below it.
    hp.sub:SetWordWrap(false)
    hp.back=U.right(U.button(hp,70,22,"Back",function() open("History") end,"Back to History"),hp,10,64)
    hp.delete=U.right(U.button(hp,96,22,"Delete",function()
        if hp.confirm==record then
            H.forget(record)
            open("History")
        else hp.confirm=record draw() end
    end,{"Delete this hunt","Removes it from history, and its kills, loot and value from your mob data, spots and dungeons. Records are rebuilt from the hunts that remain."},"danger"),hp,84,64)
    hp.rename=U.right(U.button(hp,70,22,"Rename",function()
        local r=record
        if not r then return end
        ask("Name this hunt:",r.name or r.zone or "",function(n)
            if n:find("|",1,true) or #n>40 then H.say("Use a name of up to 40 characters.") return end
            r.name=n~="" and n or nil
            draw()
        end)
    end,{"Rename","Give this hunt a name. Leave it empty to show the zone again."}),hp,184,64)
    hp.cards={}
    for i=1,6 do
        local c=CreateFrame("Frame",nil,hp,"BackdropTemplate")
        c:SetHeight(52)
        U.skin(c,"raised","line")
        c.label=U.at(U.text(c,"small","dim"),c,8,7)
        c.value=U.at(U.text(c,"number","gold"),c,8,20)
        c.sub=U.at(U.text(c,"small","dim"),c,8,37)
        c:EnableMouse(true)
        c:SetScript("OnEnter",function(self) U.tooltip(self,self.tip) end)
        c:SetScript("OnLeave",U.leave)
        hp.cards[i]=c
    end
    hp.list=U.at(U.list(hp,11,20,W0-20,function(r)
        r.icon=r:CreateTexture(nil,"ARTWORK")
        r.icon:SetSize(16,16)
        r.icon:SetPoint("LEFT",r,"LEFT",4,0)
        r.icon:SetTexCoord(.08,.92,.08,.92)
        r.name=U.flex(r,24,346)
        r.qty=U.rcell(r,290,50)
        r.each=U.rcell(r,202,84)
        r.total=U.rcell(r,112,86,"RIGHT","small","gold")
        r.source=U.rcell(r,4,100,"LEFT")
    end),hp,10,182)
    hp.head=U.columns(hp.list,{{24,200,"LEFT","Item"},{290,50,"RIGHT","Qty",true},{202,84,"RIGHT","Each",true},
        {112,86,"RIGHT","Total",true},{4,100,"LEFT","Price source",true}})
    local function header(texts)
        for i,c in ipairs(hp.head) do c:SetText(texts[i] or "") end
    end
    hp.scan=U.button(hp,150,22,"Refresh prices",function()
        H.scan(record or d.session)
        draw()
    end)
    hp.scan:SetPoint("BOTTOMLEFT",hp,"BOTTOMLEFT",10,12)
    hp.status=U.text(hp,"small","dim")
    hp.status:SetPoint("BOTTOMLEFT",hp,"BOTTOMLEFT",168,18)
    -- Per-mob view of the same hunt: kills, corpses looted, XP, coins and loot value.
    hp.mobs=U.at(U.list(hp,11,20,W0-20,function(r)
        r.name=U.flex(r,6,490)
        r.kills=U.rcell(r,440,44)
        r.looted=U.rcell(r,392,44)
        r.xp=U.rcell(r,328,60)
        r.coins=U.rcell(r,270,54)
        r.worth=U.rcell(r,208,58,"RIGHT","small","gold")
        r.each=U.rcell(r,150,54)
        r.drop=U.rcell(r,4,140,"LEFT","small","dim")
    end),hp,10,182)
    hp.mobHead=U.columns(hp.mobs,{{6,200,"LEFT","Mob"},{440,44,"RIGHT","Kills",true},{392,44,"RIGHT","Looted",true},
        {328,60,"RIGHT","XP",true},{270,54,"RIGHT","Coins",true},{208,58,"RIGHT","Value",true},{150,54,"RIGHT","Per kill",true},
        {4,140,"LEFT","Best drop",true}})
    -- Gathering view: each node type with what it yields.
    hp.nodes=U.at(U.list(hp,11,20,W0-20,function(r)
        r.name=U.flex(r,6,470)
        r.kind=U.rcell(r,414,50,"LEFT","small","dim")
        r.n=U.rcell(r,358,52)
        r.each=U.rcell(r,292,60)
        r.worth=U.rcell(r,216,70,"RIGHT","small","gold")
        r.per=U.rcell(r,150,60)
        r.best=U.rcell(r,4,140,"LEFT","small","dim")
    end),hp,10,182)
    hp.nodeHead=U.columns(hp.nodes,{{6,200,"LEFT","Node"},{414,50,"LEFT","Kind",true},{358,52,"RIGHT","Gathered",true},
        {292,60,"RIGHT","Items each",true},{216,70,"RIGHT","Value",true},{150,60,"RIGHT","Per node",true},{4,140,"LEFT","Main yield",true}})
    -- Runs view: each visit to a copy of a dungeon or raid during the hunt.
    hp.runs=U.at(U.list(hp,11,20,W0-20,function(r)
        r.n=U.cell(r,6,30,"LEFT","small","dim")
        r.name=U.flex(r,40,440)
        r.time=U.rcell(r,382,54)
        r.bosses=U.rcell(r,330,48)
        r.kills=U.rcell(r,262,64)
        r.worth=U.rcell(r,190,68,"RIGHT","small","gold")
        r.per=U.rcell(r,110,76)
        r.started=U.rcell(r,4,100,"RIGHT","small","dim")
    end),hp,10,182)
    hp.runHead=U.columns(hp.runs,{{6,30,"LEFT","#"},{40,200,"LEFT","Dungeon"},{382,54,"RIGHT","Time",true},{330,48,"RIGHT","Bosses",true},
        {262,64,"RIGHT","Kills",true},{190,68,"RIGHT","Value",true},{110,76,"RIGHT","Value/h",true},{4,100,"RIGHT","Started",true}})
    -- Timeline view: the hunt in 5-minute blocks of active time, a bar for the measure picked.
    hp.timeline=U.at(U.list(hp,11,20,W0-20,function(r)
        r.time=U.cell(r,6,50,"LEFT","small","dim")
        r.bar=U.bar(r,100,8)
        r.bar:ClearAllPoints()
        r.bar:SetPoint("LEFT",r,"LEFT",60,0)
        r.bar:SetPoint("RIGHT",r,"RIGHT",-250,0)
        r.bar:SetHeight(8)
        r.k=U.rcell(r,180,56)
        r.xp=U.rcell(r,96,80)
        r.v=U.rcell(r,4,88,"RIGHT","small","gold")
    end),hp,10,182)
    hp.timeHead=U.columns(hp.timeline,{{6,50,"LEFT","Time"},{60,120,"LEFT","5-minute blocks"},{180,56,"RIGHT","Kills",true},
        {96,80,"RIGHT","XP",true},{4,88,"RIGHT","Value",true}})
    hp.measure="Value"
    hp.metric=U.segment(hp,44,22,{"Kills","XP","Value"},function() return hp.measure end,function(v) hp.measure=v draw() end,
        {Kills={"Kills","Bars show kills in each 5 minutes."},XP={"XP","Bars show XP in each 5 minutes."},
         Value={"Value","Bars show coins plus items at today's prices in each 5 minutes."}})
    hp.metric:SetPoint("BOTTOMLEFT",hp,"BOTTOMLEFT",168,12)
    hp.mode="Items"
    hp.view=U.segment(hp,64,22,{"Items","Mobs","Gathering","Runs","Timeline"},function() return hp.mode end,function(v) hp.mode=v hp.list:top() hp.mobs:top() hp.nodes:top() hp.runs:top() hp.timeline:top() draw() end,
        {Items={"Items","Everything you looted, most valuable first."},
         Mobs={"Mobs","Every mob you killed: corpses looted, XP, coins, loot value per kill and the best drop rate."},
         Gathering={"Gathering","Herbs, veins, fishing and skinned corpses: how many, what each yields and its value."},
         Runs={"Runs","Each dungeon or raid run in this hunt: time inside, bosses, your group's kills and your loot."},
         Timeline={"Timeline","The hunt in 5-minute blocks of active time: kills, XP and value, to see when it paid best."}})
    hp.view:SetPoint("BOTTOMRIGHT",hp,"BOTTOMRIGHT",-22,12)
    hp.empty=U.at(U.text(hp,"normal","dim"),hp,10,110)

    local function sourceText(q)
        local name=SOURCE[q.source] or q.source
        local age=q.at and ("  "..H.ago(H.now()-q.at)) or ""
        if q.source=="Unpriced" then return U.paint("bad",name) end
        if not q.auction then return U.paint("dim",name) end
        if q.old then return U.paint("bad",name)..U.paint("dim",age~="" and age or "  older") end
        return U.paint(q.cached and "warn" or "good",name)..U.paint("dim",age)
    end
    local function priceTip(item,q,was)
        return function(tip)
            if item.link then tip:SetHyperlink(item.link) tip:AddLine(" ") else tip:SetText(tostring(item.id)) end
            tip:AddDoubleLine("Collected",H.group(item.n),.8,.8,.8,1,1,1)
            tip:AddDoubleLine("Quote each",q.price>0 and H.coins(q.price) or "none",.8,.8,.8,1,1,1)
            if (q.net or 0)>0 then
                tip:AddDoubleLine("Counted each",H.coins(q.net).."  ("..(q.counted=="Auction" and "auction, after 5% cut" or "vendor")..")",.8,.8,.8,1,1,1)
            end
            local src=SOURCE[q.source] or q.source
            if q.at then src=src..", "..H.ago(H.now()-q.at)..(q.old and " (older)" or q.cached and " (cached)" or "") end
            tip:AddDoubleLine("Source",src,.8,.8,.8,1,1,1)
            if q.source=="Naowh*" then tip:AddLine("Naowh prices may be a regional estimate.",.56,.6,.66,true) end
            if q.old then tip:AddLine("This quote is over a day old. Refresh prices at the Auction House for a current one.",.95,.6,.3,true) end
            if q.source=="Vendor" and not q.auction then tip:AddLine("No auction quote in the last 7 days: vendor price used.",.56,.6,.66,true) end
            if q.source=="Unpriced" then tip:AddLine("No vendor or auction price: not included in the estimate.",.95,.4,.35,true) end
            H.dropTip(tip,{id=item.id,goal=0,n=0})
            if was then
                tip:AddLine(" ")
                tip:AddDoubleLine("At finish",H.coins(was.price*item.n),.8,.8,.8,1,1,1)
                tip:AddDoubleLine("Price then",(SOURCE[was.source] or was.source)..(was.price>0 and (", "..H.short(was.price).." each") or ""),.8,.8,.8,1,1,1)
            end
        end
    end
    -- Five cards, or six when the hunt has spending or quest gold.
    function hp.placeCards()
        local n=hp.cardCount or 5
        local iw=hp.width or (W0-20)
        local cw=math.floor((iw-(n-1)*7)/n)
        for i,c in ipairs(hp.cards) do
            c:SetWidth(cw)
            U.at(c,hp,10+(i-1)*(cw+7),104)
            for _,t in ipairs({c.label,c.value,c.sub}) do t:SetWidth(cw-14) end
        end
    end
    local function card(i,label,value,sub,tip)
        local c=hp.cards[i]
        c.label:SetText(label)
        c.value:SetText(value)
        c.sub:SetText(sub or "")
        c.tip=tip
    end
    local function tags(x)
        local t={}
        if x.continued then t[#t+1]="continued" end
        if x.edited then t[#t+1]="edited" end
        if x.partial then t[#t+1]="partial" end
        return t
    end
    local function mobTip(k,v,s)
        return function(tip)
            tip:SetText(k.name)
            tip:AddDoubleLine("Kills",H.group(k.n),.8,.8,.8,1,1,1)
            if k.looted then tip:AddDoubleLine("Corpses looted",H.group(k.looted),.8,.8,.8,1,1,1) end
            if (k.xp or 0)>0 then
                tip:AddDoubleLine("XP",H.group(k.xp)..((k.rested or 0)>0 and ("  (rested "..H.group(k.rested)..")") or ""),.8,.8,.8,1,1,1)
            end
            if (k.coins or 0)>0 then tip:AddDoubleLine("Coins",H.coins(k.coins),.8,.8,.8,1,1,1) end
            local items={}
            for key,n in pairs(k.items or {}) do items[#items+1]={key=key,n=n} end
            table.sort(items,function(a,b) return a.n>b.n end)
            if #items>0 then tip:AddLine(" ") end
            for _,x in ipairs(items) do
                local item=s.loot[x.key]
                local q=v.lines[x.key]
                local rate=item and k.looted and k.looted>0 and k.drops[item.id] and (" "..math.floor(100*k.drops[item.id]/k.looted+.5).."%") or ""
                tip:AddDoubleLine((item and U.itemName(item.link) or x.key).."  x"..x.n..U.paint("dim",rate),
                    q and H.short(q.net*x.n) or "",.8,.8,.8,1,.84,.3)
            end
            tip:AddDoubleLine("NPC ID",k.id or "?",.56,.6,.66,.56,.6,.66)
        end
    end
    -- Hunts saved before 3.0 only know each goal mob's kills.
    local function ledger(s)
        if s.ledger then return H.kills(s) end
        local out={}
        for _,m in ipairs(s.mobs or {}) do out[#out+1]={id=m.id,name=m.name,n=m.n} end
        return out
    end
    function drawMobs(s,v)
        hp.mobs:set(ledger(s),function(r,k)
            local value=H.mobValue(k,v)
            r.name:SetText(k.name)
            r.kills:SetText(H.group(k.n))
            r.looted:SetText(k.looted and H.group(k.looted) or U.paint("dim","-"))
            r.xp:SetText((k.xp or 0)>0 and H.group(k.xp) or U.paint("dim","-"))
            r.coins:SetText((k.coins or 0)>0 and H.short(k.coins) or U.paint("dim","-"))
            r.worth:SetText(value>0 and H.short(value) or U.paint("dim","-"))
            r.each:SetText(k.n>0 and value>0 and H.short(value/k.n) or U.paint("dim","-"))
            local best,rate
            for id,n in pairs(k.drops or {}) do
                if k.looted and k.looted>0 and (not rate or n/k.looted>rate) then best,rate=id,n/k.looted end
            end
            local link
            if best then for _,item in pairs(s.loot) do if item.id==best then link=item.link break end end end
            r.drop:SetText(best and (U.itemName(link,tostring(best)).."  "..math.floor(100*rate+.5).."%") or "")
            r.enter=function(self) U.tooltip(self,mobTip(k,v,s)) end
            r.click=nil
        end,"No kills yet.")
    end
    local function drawNodes(s,v)
        local st=H.gatherStats(s,v)
        hp.nodes:set(st.list,function(r,e)
            local x=e.x
            r.name:SetText(H.nodeLabel(e.key,x))
            r.kind:SetText(H.KIND_LABEL[x.kind] or "")
            r.n:SetText(H.group(x.n))
            local items,best,most=0,nil,nil
            for key,q in pairs(x.items) do
                items=items+q
                if not most or q>most then best,most=key,q end
            end
            r.each:SetText(x.n>0 and ("%.1f"):format(items/x.n) or "-")
            r.worth:SetText(e.value>0 and H.short(e.value) or U.paint("dim","-"))
            r.per:SetText(e.each>0 and H.short(e.each) or U.paint("dim","-"))
            local item=best and s.loot[best]
            r.best:SetText(best and (U.itemName(item and item.link,H.itemLabel(H.itemOf(best))).."  "..("%.1f"):format(most/math.max(1,x.n))) or "")
            r.enter=function(self)
                U.tooltip(self,function(tip)
                    tip:SetText(H.nodeLabel(e.key,x))
                    tip:AddDoubleLine("Gathered",H.group(x.n),.8,.8,.8,1,1,1)
                    tip:AddDoubleLine("Value",H.coins(e.value).."  ("..H.short(e.each).." per node)",.8,.8,.8,1,.84,.3)
                    tip:AddLine(" ")
                    for key,q in pairs(x.items) do
                        local it=s.loot[key]
                        local line=v.lines[key]
                        tip:AddDoubleLine((it and U.itemName(it.link) or key).."  x"..q..U.paint("dim",("  %.1f each"):format(q/math.max(1,x.n))),
                            line and H.short((line.net or 0)*q) or "",.8,.8,.8,1,.84,.3)
                    end
                end)
            end
            r.click=nil
        end,"Nothing gathered yet.")
        return #st.list>0
    end
    local function drawRuns(s)
        local runs=s.runs or {}
        hp.runs:set(runs,function(r,run)
            local i
            for k,x in ipairs(runs) do if x==run then i=k end end
            local v,t,perHour=H.runStats(run)
            r.n:SetText(tostring(i or ""))
            r.name:SetText(run.name..((run.out or s~=d.session) and "" or U.paint("good","  now")))
            r.time:SetText(H.clock(t))
            r.bosses:SetText(H.group(#run.bosses))
            r.kills:SetText(H.group(run.kills)..(run.hidden>0 and U.paint("dim"," ("..run.hidden..")") or ""))
            r.worth:SetText(v>0 and H.short(v) or U.paint("dim","-"))
            r.per:SetText(perHour and H.short(perHour) or U.paint("dim","-"))
            r.started:SetText(when(run.start))
            r.enter=function(self)
                U.tooltip(self,function(tip)
                    tip:SetText(run.name.."  •  run "..(i or ""),1,1,1)
                    tip:AddDoubleLine("Time inside",H.clock(t),.8,.8,.8,1,1,1)
                    tip:AddDoubleLine("Coins",H.coins(run.coins),.8,.8,.8,1,1,1)
                    tip:AddDoubleLine("XP",H.group(run.xp),.8,.8,.8,1,1,1)
                    tip:AddDoubleLine("Kills",H.group(run.kills)..(run.hidden>0 and ("  ("..run.hidden.." the game hid)") or ""),.8,.8,.8,1,1,1)
                    for _,b in ipairs(run.bosses) do tip:AddDoubleLine(b.name,H.clock(b.at),.8,.8,.8,1,1,1) end
                    local items={}
                    for _,item in pairs(run.loot) do items[#items+1]=item end
                    table.sort(items,function(a,b) if a.n~=b.n then return a.n>b.n end return a.key<b.key end)
                    if #items>0 then tip:AddLine(" ") end
                    for k,item in ipairs(items) do
                        if k>8 then break end
                        tip:AddDoubleLine(U.itemName(item.link).."  x"..item.n,"",.8,.8,.8)
                    end
                    tip:AddLine("Value/h counts the time inside. The hunt's per hour includes resets.",.56,.6,.66,true)
                end)
            end
            r.click=nil
        end,"No runs in this hunt.")
        return #runs>0
    end
    -- The hunt's 5-minute blocks, empty ones included: {i, k, xp, c, value, loot}.
    local function blocks(s,v)
        local t=s.timeline or {}
        local n=math.floor(H.activeSecs(s)/H.BUCKET)+1
        for i in pairs(t) do if type(i)=="number" and i>n then n=i end end
        local out={}
        for i=1,n do
            local b=t[i] or {k=0,xp=0,c=0,loot={}}
            out[i]={i=i,k=b.k or 0,xp=b.xp or 0,c=b.c or 0,value=H.blockValue(b,v),loot=b.loot or {}}
        end
        return out
    end
    hp.blocks=blocks
    local function stamp(m) return ("%d:%02d"):format(math.floor(m/60),m%60) end
    local function drawTimeline(s,v)
        local list=blocks(s,v)
        local key=hp.measure=="Kills" and "k" or hp.measure=="XP" and "xp" or "value"
        local top=0
        for _,b in ipairs(list) do top=math.max(top,b[key]) end
        local live=s==d.session and d.state~="setup"
        hp.timeline:set(list,function(r,b)
            local from=(b.i-1)*H.BUCKET/60
            r.time:SetText(stamp(from))
            U.fill(r.bar,top>0 and b[key]/top or 0)
            local c=U.C.accent
            r.bar:SetStatusBarColor(c[1],c[2],c[3])
            r.k:SetText(b.k>0 and H.group(b.k) or U.paint("dim","-"))
            r.xp:SetText(b.xp>0 and H.group(b.xp) or U.paint("dim","-"))
            r.v:SetText(b.value>0 and H.short(b.value) or U.paint("dim","-"))
            r.enter=function(self)
                U.tooltip(self,function(tip)
                    tip:SetText(stamp(from).." - "..stamp(from+H.BUCKET/60).." active"..((live and b.i==#list) and "  (now)" or ""),1,1,1)
                    tip:AddDoubleLine("Kills",H.group(b.k),.8,.8,.8,1,1,1)
                    tip:AddDoubleLine("XP",H.group(b.xp),.8,.8,.8,1,1,1)
                    tip:AddDoubleLine("Coins",H.coins(b.c),.8,.8,.8,1,.84,.3)
                    tip:AddDoubleLine("Value",H.coins(b.value),.8,.8,.8,1,.84,.3)
                    local items=H.blockItems(b,v)
                    if #items>0 then tip:AddLine(" ") end
                    for i=1,math.min(6,#items) do
                        local it=s.loot[items[i].key]
                        tip:AddDoubleLine(U.itemName(it and it.link,items[i].key).."  x"..items[i].q,H.short(items[i].worth),.8,.8,.8,1,.84,.3)
                    end
                end)
            end
            r.click=nil
        end,"Nothing yet: blocks fill as you hunt.")
    end
    local function runsStatus(s)
        local sum=H.runsSummary(s)
        if not sum then return end
        return ("%d run%s  •  %s a run  •  %s between runs%s"):format(sum.n,sum.n==1 and "" or "s",H.short(sum.perRun),H.clock(sum.between),
            sum.perHour and ("  •  hunt "..H.short(sum.perHour).."/h, resets included") or "")
    end
    local function drawHunt()
        local s=record or d.session
        for _,w in ipairs({hp.title,hp.sub,hp.scan,hp.status}) do w:SetShown(s~=nil) end
        local spent,quest=s and H.spentTotal(s) or 0,s and s.quest or 0
        local six=spent>0 or quest>0
        if (six and 6 or 5)~=hp.cardCount then hp.cardCount=six and 6 or 5 hp.placeCards() end
        for i,c in ipairs(hp.cards) do c:SetShown(s~=nil and (i<6 or six)) end
        hp.back:SetShown(record~=nil)
        hp.delete:SetShown(record~=nil)
        hp.rename:SetShown(record~=nil)
        hp.view:refresh()
        hp.view:SetShown(s~=nil)
        local hasNodes=s~=nil and s.nodes~=nil and next(s.nodes)~=nil
        if hp.mode=="Gathering" and not hasNodes then hp.mode="Items" hp.view:refresh() end
        hp.view.buttons[3]:SetShown(hasNodes)
        local hasRuns=s~=nil and s.runs~=nil and #s.runs>0
        if hp.mode=="Runs" and not hasRuns then hp.mode="Items" hp.view:refresh() end
        hp.view.buttons[4]:SetShown(hasRuns)
        -- The timeline needs at least two blocks, and hunts saved before 4.3 have none.
        local hasTime=s~=nil and s.timeline~=nil and next(s.timeline)~=nil and H.activeSecs(s)>=H.BUCKET
        if hp.mode=="Timeline" and not hasTime then hp.mode="Items" hp.view:refresh() end
        hp.view.buttons[5]:SetShown(hasTime)
        local mobs,nodes,runs,timeline=hp.mode=="Mobs",hp.mode=="Gathering",hp.mode=="Runs",hp.mode=="Timeline"
        hp.timeline:SetShown(s~=nil and timeline)
        hp.metric:SetShown(s~=nil and timeline)
        hp.list:SetShown(s~=nil and not mobs and not nodes and not runs and not timeline)
        hp.mobs:SetShown(s~=nil and mobs)
        hp.nodes:SetShown(s~=nil and nodes)
        hp.runs:SetShown(s~=nil and runs)
        hp.empty:SetShown(s==nil)
        hp.empty:SetText("No hunt is running. Start one from New Hunt, or open a saved hunt in History.")
        if not s then return end
        local v=H.value(s)
        local t=H.activeSecs(s)
        if record then
            hp.title:SetText(title(record).."   "..U.paint("dim","#"..record.id.."  "..when(record.finish)))
            local outcome=record.outcome or "Stopped"
            if record.left and record.left>0 then outcome=outcome..", "..record.left.." goal"..(record.left==1 and "" or "s").." left" end
            local extra=tags(record)
            local repText=H.repText(record,1)
            hp.sub:SetText(outcome.."  •  "..H.duration(record.seconds).." active  •  "..(record.allKills or record.kills).." kills  •  finish rule "..(record.rule or "All")
                ..(record.name and record.zone and ("  •  "..record.zone) or "")
                ..(repText and ("  •  rep "..repText) or "")
                ..(#extra>0 and ("  •  "..table.concat(extra,", ")) or "")..(record.partial and " (from 1.1.0)" or ""))
            hp.delete:SetText(hp.confirm==record and "Confirm delete" or "Delete")
        else
            local states={running="Hunting",paused="Paused",complete="Complete, still looting",timeout="Time is up"}
            hp.title:SetText("Current hunt   "..U.paint("dim",states[d.state] or ""))
            local repText=H.repText(s,1)
            hp.sub:SetText(H.clock(d.elapsed).." active  •  "..H.stats().total.." kills"..(s.zone and ("  •  "..s.zone) or "")
                ..(repText and ("  •  rep "..repText) or "")
                ..(s.edited and "  •  edited" or "")..(s.partial and "  •  Partial: rates count only time since 2.0.0" or ""))
        end
        local was=record and record.value
        if was then
            local delta=v.total-was.total
            card(1,"Value at finish",H.short(was.total),"Now "..H.short(v.total).."  "..U.paint(delta>=0 and "good" or "bad",signed(delta)),
                {"Value at finish","Coins plus items at the prices used when the hunt ended. Records use this value.",
                 "Now: the same items at today's prices: "..H.coins(v.total)})
        else
            card(1,"Estimated value",H.short(v.total),H.short(rate(v.total,t)).." / hour",
                {"Estimated value","Coins looted plus items at what they sell for (auction or vendor price).",H.coins(v.total)})
        end
        card(2,"Coins looted",H.short(s.coins),H.short(rate(s.coins,t)).." / hour",{"Coins looted","Your own coins and party share.",H.coins(s.coins)})
        card(3,"Vendor value",H.short(v.vendor),v.missing>0 and U.paint("bad",v.missing.." unpriced") or v.junk>0 and ("junk "..H.short(v.junk)) or "no AH quote",
            {"Vendor value","Items counted at the vendor price: no auction quote in the last 7 days, or the vendor pays more.",H.coins(v.vendor)
                ..(v.junk>0 and ("  •  gray items (junk) "..H.coins(v.junk)) or "")})
        local cached,old=0,0
        for _,q in pairs(v.lines) do
            if q.old then old=old+1 elseif q.cached then cached=cached+1 end
        end
        card(4,"Auction value",H.short(v.auction),old>0 and U.paint("bad",old.." older") or cached>0 and U.paint("warn",cached.." cached") or "fresh quotes",
            {"Auction value","Items counted at an auction quote from the last 7 days, after the 5% cut. Quotes 1 to 24 hours old are marked cached, older ones older.",H.coins(v.auction)})
        card(5,"Experience",H.group(s.xp),H.group(math.floor(rate(s.xp,t))).." / hour",{"Experience","XP gained while hunting, level-ups included."})
        if six then
            local net=H.net(s,was or v)
            local parts={}
            for _,k in ipairs(H.SPENT) do
                local n=s.spent and s.spent[k[1]] or 0
                if n>0 then parts[#parts+1]=k[2]..": "..H.coins(n) end
            end
            if quest>0 then parts[#parts+1]="Quest gold: "..H.coins(quest) end
            card(6,"Spent",H.short(spent),"net "..(net<0 and "-" or "")..H.short(math.abs(rate(net,t))).." / hour",
                {"Spent and net","Repairs, vendor purchases and flights paid during the hunt. Net is the estimate plus quest gold, minus spending: "
                    ..(net<0 and "-" or "")..H.coins(math.abs(net)),table.concat(parts,"  •  ")})
        end
        header(was and {"Item","Qty","At finish","Now","Price source"} or {"Item","Qty","Each","Total","Price source"})
        local keys={}
        for k in pairs(s.loot) do keys[#keys+1]=k end
        table.sort(keys,function(a,b)
            local x,y=s.loot[a].n*v.lines[a].price,s.loot[b].n*v.lines[b].price
            if x~=y then return x>y end
            return a<b
        end)
        hp.list:set(keys,function(r,k)
            local item,q=s.loot[k],v.lines[k]
            local then_=was and was.lines[k]
            r.icon:SetTexture(U.itemIcon(item.id))
            r.name:SetText(U.itemName(item.link))
            r.qty:SetText(H.group(item.n))
            if then_ then
                r.each:SetText(H.short((then_.net or then_.price)*item.n))
            else r.each:SetText(q.net>0 and H.short(q.net) or U.paint("dim","-")) end
            r.total:SetText(q.net>0 and H.short(q.net*item.n) or U.paint("dim","-"))
            r.source:SetText(sourceText(q))
            r.enter=function(self) U.tooltip(self,priceTip(item,q,then_)) end
        end,"Nothing looted yet.")
        drawMobs(s,v)
        drawNodes(s,v)
        if hasRuns then drawRuns(s) end
        if timeline then drawTimeline(s,v) hp.metric:refresh() end
        local scanning=H.scanInfo()
        hp.scan:SetText(scanning and "Cancel refresh" or "Refresh prices")
        U.enable(hp.scan,scanning or H.house)
        hp.scan.tip={"Refresh prices","At the Auction House, searches missing or outdated items one at a time. Earlier prices are kept if it stops."}
        if scanning then hp.status:SetText(U.paint("accent","Refreshing prices: "..scanning.." left."))
        elseif H.house then hp.status:SetText("Searches items with no quote or one over an hour old.")
        else hp.status:SetText("Open the Auction House to refresh prices.") end
        if runs and not scanning then hp.status:SetText(runsStatus(s) or "") end
        hp.status:SetShown(not timeline)
    end

    ------------------------------------------------------------ Plan (Plan.lua)
    drawPlan,layoutPlan=H.buildPlan(pages.Plan,open)
    ------------------------------------------------------------ Goals: savings and chases (Goals.lua)
    drawGoals,layoutGoals=H.buildGoals(pages.Chases,open)

    ------------------------------------------------------------ History
    hi=pages.History
    -- {x, width, justify, heading, fromRight}; the hunt name or zone column stretches.
    local HCOLS={{6,36,"LEFT","Hunt"},{46,82,"LEFT","Finished"},{130,0,"LEFT","Name / zone"},
        {318,52,"RIGHT","Active",true},{272,42,"RIGHT","Kills",true},{214,54,"RIGHT","XP/h",true},
        {122,88,"LEFT","Result",true},{64,54,"RIGHT","At finish",true},{6,54,"RIGHT","Now",true}}
    hi.list=U.at(U.list(hi,14,22,W0-20,function(r)
        r.cells={}
        for i,c in ipairs(HCOLS) do
            local color=i>=8 and "gold" or i==3 and "dim" or "text"
            if c[5] then r.cells[i]=U.rcell(r,c[1],c[2],c[3],"small",color)
            elseif c[2]==0 then r.cells[i]=U.flex(r,c[1],376,"small",color)
            else r.cells[i]=U.cell(r,c[1],c[2],c[3],"small",color) end
        end
    end),hi,10,86)
    hi.head=U.columns(hi.list,HCOLS)
    hi.note=U.text(hi,"small","dim")
    hi.note:SetPoint("BOTTOMLEFT",hi,"BOTTOMLEFT",10,14)
    hi.note:SetText("Click a hunt for its items. \"At finish\" never changes; \"Now\" uses today's prices.")
    local function goalsTip(x)
        return function(tip)
            tip:SetText(title(x))
            tip:AddLine("Hunt #"..x.id.."  "..when(x.finish),.56,.6,.66)
            if x.name and x.zone then tip:AddLine(x.zone,.56,.6,.66) end
            for _,m in ipairs(x.mobs or {}) do
                tip:AddDoubleLine(m.name,m.n..(m.goal and (" / "..m.goal) or ""),.8,.8,.8,1,1,1)
            end
            for _,g in ipairs(x.items or {}) do
                tip:AddDoubleLine(U.itemName(g.link,g.name)..(g.bags and " (bags)" or ""),g.n.." / "..g.goal,.8,.8,.8,1,1,1)
            end
            tip:AddLine(" ")
            local t=(x.seconds or 0)-(x.offset or 0)
            tip:AddDoubleLine("Coins",H.coins(x.coins),.8,.8,.8,1,1,1)
            tip:AddDoubleLine("XP",H.group(x.xp).."  ("..H.group(math.floor(rate(x.xp,t))).."/h)",.8,.8,.8,1,1,1)
            local level=H.levelText(x)
            if level then tip:AddDoubleLine("Level",(level:gsub("^level ","")),.8,.8,.8,1,1,1) end
            if x.allKills and x.allKills~=x.kills then tip:AddDoubleLine("All kills",H.group(x.allKills),.8,.8,.8,1,1,1) end
            for _,r in ipairs(H.repList(x)) do
                tip:AddDoubleLine(r.name,(r.n>0 and "+" or "-")..H.group(math.abs(r.n)).." rep"..(r.perHour and ("  ("..H.group(math.floor(math.abs(r.perHour)+.5)).."/h)") or ""),.8,.8,.8,1,1,1)
            end
            local spent=H.spentTotal(x)
            if (x.quest or 0)>0 then tip:AddDoubleLine("Quest gold",H.coins(x.quest),.8,.8,.8,1,1,1) end
            if spent>0 then tip:AddDoubleLine("Spent",H.coins(spent),.8,.8,.8,.95,.4,.35) end
            if spent>0 or (x.quest or 0)>0 then
                local net=H.net(x,x.value)
                tip:AddDoubleLine("Net at finish",(net<0 and "-" or "")..H.coins(math.abs(net)),.8,.8,.8,1,.84,.3)
            end
            for _,b in ipairs(x.big or {}) do
                tip:AddDoubleLine(STAR.." "..U.itemName(b.link)..(b.n>1 and (" x"..b.n) or ""),H.short(b.each*b.n),.8,.8,.8,1,.84,.3)
            end
            for _,c in ipairs(x.chased or {}) do
                tip:AddDoubleLine(STAR.." Chase: "..U.itemName(c.link),"try "..H.group(math.max(1,c.try or 0)),.4,.85,.45,1,1,1)
            end
            local extra=tags(x)
            if #extra>0 then tip:AddLine(table.concat(extra,", "),.56,.6,.66) end
            tip:AddLine("Click to view items and prices.",.56,.6,.66)
        end
    end
    local function drawHistory()
        hi.list:set(d.history,function(r,x)
            local result=x.outcome or "Stopped"
            local color=result=="Complete" and "good" or result=="Incomplete" and "warn" or "dim"
            if x.left and x.left>0 then result=result.." ("..x.left..")" end
            if x.continued or x.edited or x.partial then result=result.."*" end
            local t=(x.seconds or 0)-(x.offset or 0)
            local c=r.cells
            c[1]:SetText(U.paint("dim","#")..x.id)
            c[2]:SetText(day(x.finish))
            c[3]:SetText((((x.big and #x.big>0) or x.chased) and (STAR.." ") or "")..(x.name and U.paint("text",x.name) or H.runsLabel(x) or x.zone or ""))
            c[4]:SetText(H.duration(x.seconds))
            c[5]:SetText(H.group(x.allKills or x.kills))
            c[6]:SetText(x.xp>0 and H.group(math.floor(rate(x.xp,t))) or U.paint("dim","-"))
            c[7]:SetText(U.paint(color,result))
            c[8]:SetText(H.short(x.value.total))
            c[9]:SetText(H.short(H.value(x).total))
            r.enter=function(self) U.tooltip(self,goalsTip(x)) end
            r.click=function() open("Current",x) end
        end,"No saved hunts yet. Finish a hunt and it appears here.")
    end

    ------------------------------------------------------------ Records
    re=pages.Records
    re.cards={}
    for i=1,#RECORDS do
        local c=CreateFrame("Button",nil,re,"BackdropTemplate")
        c:SetHeight(70)
        U.skin(c,"raised","line")
        c.label=U.at(U.text(c,"small","dim"),c,10,9)
        c.value=U.at(U.text(c,"big","gold"),c,10,26)
        c.sub=U.at(U.text(c,"small","dim"),c,10,50)
        c:SetScript("OnEnter",function(self) U.skin(self,"hover","accent") U.tooltip(self,self.tip) end)
        c:SetScript("OnLeave",function(self) U.skin(self,"raised","line") U.leave() end)
        c:SetScript("OnClick",function(self) if self.hunt then open("Current",self.hunt) end end)
        re.cards[i]=c
    end
    re.view="Records"
    re.tabs=U.at(U.segment(re,70,20,{"Records","Levels"},function() return re.view end,function(v) re.view=v draw() end,
        {Records={"Records","Your best hunts."},Levels={"Levels","Every level you reached while HuntMaster was counting."}}),re,10,68)
    re.list=U.at(U.list(re,12,22,W0-20,function(r)
        r.level=U.cell(r,6,60,"LEFT","small","text")
        r.date=U.cell(r,76,110)
        r.time=U.cell(r,196,80,"RIGHT")
        r.kills=U.cell(r,286,60,"RIGHT")
        r.rate=U.cell(r,356,80,"RIGHT","small","xp")
        r.part=U.flex(r,456,6,"small","dim")
    end),re,10,114)
    re.head=U.columns(re.list,{{6,60,"LEFT","Level"},{76,110,"LEFT","Reached"},{196,80,"RIGHT","Hunting"},{286,60,"RIGHT","Kills"},{356,80,"RIGHT","XP/h"}})
    re.note=U.text(re,"small","dim")
    re.note:SetPoint("BOTTOMLEFT",re,"BOTTOMLEFT",10,14)
    local function drawRecords()
        local levels=re.view=="Levels"
        re.tabs:refresh()
        re.list:SetShown(levels)
        for _,c in ipairs(re.cards) do c:SetShown(not levels) end
        re.note:SetText(levels and "Hunting: active time in saved hunts. Discarded hunts do not count."
            or "Records use each hunt's value at finish. Per-hour records need 5 active minutes. Partial hunts never count.")
        if levels then
            re.list:set(d.levels,function(r,e)
                r.level:SetText((e.lv-1).." → "..e.lv)
                r.date:SetText(day(e.at))
                r.time:SetText(H.duration(e.secs))
                r.kills:SetText(H.group(e.kills))
                r.rate:SetText(H.group(math.floor(rate(e.xp,e.secs))))
                r.part:SetText(H.levelPartly(e) and (e.share and "partly hunted: "..math.floor(100*e.share).."% of the XP" or "partly hunted") or "")
            end,"No level yet. The next one you reach with hunts running appears here.")
            return
        end
        for i,def in ipairs(RECORDS) do
            local c,best=re.cards[i],d.records[def[1]]
            c.label:SetText(def[2])
            c.hunt=best and H.hunt(best.id)
            if best then
                local v=best.value
                c.value:SetText(def[3]=="money" and H.short(v) or def[3]=="time" and H.duration(v) or H.group(math.floor(v+.5)))
                c.sub:SetText(c.hunt and (title(c.hunt).."  •  "..day(c.hunt.finish)) or ("Hunt #"..best.id.."  •  removed"))
                c.tip=def[3]=="money" and {def[2],H.coins(v),c.hunt and "Click to open this hunt." or nil} or {def[2],c.hunt and "Click to open this hunt." or nil}
            else
                c.value:SetText(U.paint("dim","-"))
                c.sub:SetText("Finish a hunt to set it")
                c.tip=nil
            end
        end
    end

    ------------------------------------------------------------ Presets
    pr=pages.Presets
    local function valid(n,except)
        if n=="" or #n>40 or n:find("|",1,true) then H.say("Use a name of 1 to 40 characters.") return end
        if d.presets[n] and n~=except then H.say("A preset with that name exists.") return end
        return true
    end
    pr.save=U.at(U.button(pr,170,22,"Save current setup",function()
        ask("Name this preset:","",function(n)
            if valid(n) then d.presets[n]=H.config() draw() end
        end)
    end,{"Save current setup","Stores targets, item goals and modes, finish rule and timer."},"primary"),pr,10,66)
    pr.help=U.at(U.text(pr,"small","dim"),pr,190,72)
    pr.list=U.at(U.list(pr,12,26,W0-20,function(r)
        r.name=U.cell(r,6,170,"LEFT","small","text")
        r.info=U.flex(r,180,244,"small","dim")
        local function act(x,w,text,fn,tip,kind)
            local b=U.button(r,w,20,text,function() fn(r.value) end,tip,kind)
            b:SetPoint("RIGHT",r,"RIGHT",-x,0)
            return b
        end
        r.load=act(178,54,"Load",function(n)
            H.loadPreset(d.presets[n])
            open("Goals")
        end,{"Load","Replaces the New Hunt setup with this preset."},"primary")
        r.rename=act(118,58,"Rename",function(n)
            ask("Rename \""..n.."\" to:",n,function(new)
                if valid(new,n) and new~=n then
                    local v=d.presets[n]
                    d.presets[n]=nil
                    d.presets[new]=v
                    draw()
                end
            end)
        end)
        r.copy=act(66,50,"Copy",function(n)
            ask("Name for the copy:",n.." copy",function(new)
                if valid(new) then d.presets[new]=H.copy(d.presets[n]) draw() end
            end)
        end)
        r.del=act(4,60,"Delete",function(n)
            if pr.confirm==n then d.presets[n]=nil pr.confirm=nil else pr.confirm=n end
            draw()
        end,nil,"danger")
    end),pr,10,124)
    pr.head=U.columns(pr.list,{{6,170,"LEFT","Name"},{180,220,"LEFT","Contents"}})
    local function drawPresets()
        local setup=d.state=="setup"
        pr.help:SetText(setup and "Load replaces your New Hunt setup. Each start uses fresh counts."
            or "Finish the current hunt to load a preset. You can still save this setup.")
        pr.list:set(sorted(d.presets),function(r,n)
            local v=d.presets[n]
            r.name:SetText(n)
            r.info:SetText(("%d mob%s  •  %d item%s  •  %s  •  %s"):format(#v.mobs,#v.mobs==1 and "" or "s",#v.items,
                #v.items==1 and "" or "s",v.rule or "All",(v.minutes or 0)>0 and (v.minutes.." min") or "no timer"))
            U.enable(r.load,setup)
            r.load.tip=setup and {"Load","Replaces the New Hunt setup with this preset."} or {"Load","Finish the current hunt first."}
            r.del:SetText(pr.confirm==n and "Confirm" or "Delete")
            r.enter=function(self)
                U.tooltip(self,function(tip)
                    tip:SetText(n)
                    for _,m in ipairs(v.mobs) do tip:AddDoubleLine(m.name,v.mode=="Individual" and m.goal or v.mode,.8,.8,.8,1,1,1) end
                    for _,g in ipairs(v.items) do tip:AddDoubleLine(U.itemName(g.link,g.name),g.goal..(g.bags and " in bags" or " looted"),.8,.8,.8,1,1,1) end
                end)
            end
        end,"No presets yet. Set up a hunt, then click Save current setup.")
    end

    ------------------------------------------------------------ Settings
    -- Categories on the left, one page each on the right. Every page has a Defaults
    -- button that restores only its own settings.
    st=pages.Settings
    local CATS={"General","Tracker","Hunting","Gathering","Planner","Alerts","Tooltips","Prices","Data"}
    local CAT_TIP={General="Look, scale, minimap button and windows.",Tracker="Lines and rows in the compact tracker.",
        Hunting="Auto-pause, auto-start, critters, ignored mobs and spending.",Gathering="Herbs, ore, skinning and fishing.",
        Planner="The drop and spawn database, and world map pins.",
        Alerts="Messages, sounds, bags, durability and big drops.",
        Tooltips="What mob tooltips show.",Prices="How items are valued and which prices count.",
        Data="Mob database, history size and resetting settings."}
    st.cat="General"
    st.catButtons,st.sections,st.checks,st.refreshers={},{},{},{}
    local cur
    local function refreshable(w) st.refreshers[#st.refreshers+1]=w return w end
    local function apply(key) cur.keys[key]=true return function(v) S[key]=v H.applySettings() end end
    local function getter(key) return function() return S[key] end end
    local function add(col,w,h,kind) table.insert(cur.cols[col],{w=w,h=h,kind=kind}) return w end
    local function heading(col,text)
        local t=U.text(cur.frame,"small","accent")
        t:SetText(text:upper())
        return add(col,t,20)
    end
    local function label(col,text)
        local t=U.text(cur.frame,"small","text")
        t:SetText(text)
        return add(col,t,16)
    end
    local function note(col,text,h)
        local t=U.text(cur.frame,"small","dim")
        t:SetWordWrap(true)
        t:SetText(text)
        return add(col,t,h or 30,"note")
    end
    local function slider(col,text,key,lo,hi,step,fmt)
        return refreshable(add(col,U.slider(cur.frame,200,text,lo,hi,step,getter(key),apply(key),fmt),42,"slider"))
    end
    local function check(col,key,text,tip)
        local c=U.check(cur.frame,text,getter(key),apply(key),{text,tip})
        c.key=key
        st.checks[#st.checks+1]=c
        return add(col,c,22,"check")
    end
    local function segment(col,key,options,tips,w,map)
        local get,set=getter(key),apply(key)
        if map then
            local back={}
            for label,v in pairs(map) do back[v]=label end
            local raw,rawSet=get,set
            get=function() return back[raw()] end
            set=function(v) rawSet(map[v]) end
        end
        return refreshable(add(col,U.segment(cur.frame,w or 66,20,options,get,set,tips),30))
    end
    local function button(col,text,click,tip)
        return add(col,U.button(cur.frame,190,22,text,click,tip),28,"button")
    end
    -- Two clicks for anything that deletes data.
    local function confirmButton(col,key,text,action,tip)
        local b
        b=button(col,text,function()
            if st.confirm==key then
                st.confirm=nil
                action()
            else st.confirm=key end
            draw()
        end,tip)
        b.base,b.key=text,key
        st.confirms=st.confirms or {}
        st.confirms[#st.confirms+1]=b
        return b
    end
    local function page(name)
        local p={frame=CreateFrame("Frame",nil,st),cols={{},{}},keys={},name=name}
        p.frame:SetPoint("TOPLEFT",st,"TOPLEFT",0,0)
        p.frame:SetPoint("BOTTOMRIGHT",st,"BOTTOMRIGHT",0,0)
        p.defaults=U.button(p.frame,90,22,"Defaults",function()
            for k in pairs(p.keys) do S[k]=H.DEFAULTS[k] end
            H.applySettings()
            draw()
        end,{"Defaults","Restores the settings on this page. Other pages are not changed."})
        st.sections[name]=p
        cur=p
        return p
    end
    for i,name in ipairs(CATS) do
        st.catButtons[name]=U.at(U.button(st,120,22,name,function() st.cat=name st.confirm=nil draw() end,{name,CAT_TIP[name]}),st,10,68+(i-1)*26)
    end
    local pct=function(v) return v.."%" end

    page("General")
    heading(1,"Tracker look")
    st.opacity=slider(1,"Background opacity","opacity",30,100,5,pct)
    st.scale=slider(1,"Scale","scale",50,200,5,pct)
    st.densityLabel=label(1,"Row spacing")
    st.density=segment(1,"density",{"Compact","Comfortable","Roomy"},
        {Compact={"Compact","18 px rows."},Comfortable={"Comfortable","26 px rows with room for the bar."},Roomy={"Roomy","32 px rows."}})
    heading(2,"Buttons and windows")
    check(2,"minimap","Minimap button","Left-click: tracker. Right-click: journal. HuntMaster is also in the addon menu.")
    check(2,"lock","Lock tracker","Stops moving and resizing the tracker.")
    st.reset=button(2,"Reset window sizes",function() H.resetLayout() end,
        {"Reset window sizes","Restores the default size of the tracker, journal and New Hunt windows."})
    st.note=note(2,"Key bindings: Options, Keybindings, AddOns, HuntMaster. Drag a window's corner to resize it.",44)

    page("Tracker")
    heading(1,"Compact tracker lines")
    check(1,"showRate","Kill rate and ETA line","Kills per hour with the hunt's ETA, the time left or the total. Hover it for more.")
    check(1,"showXP","XP per hour line","XP per hour with the time to the next level. Hidden at the level cap. Hover it for the level, your speed and where the XP came from.")
    check(1,"xpPercent","Level % on the XP line","How full your level is. On a narrow tracker it hides when there is no room.")
    check(1,"xpBar","XP bar under the XP line","A thin bar of your level, with rested XP ahead in a lighter shade.")
    check(1,"showGold","Earnings line","Estimated value (coins plus items) and value per hour. Hover it for coins and items separately.")
    heading(1,"Rows")
    check(1,"showItems","Item goals in the tracker","Hide item rows to keep the tracker short. They are still counted.")
    check(1,"itemEta","Time left on item goals","Item goal rows show the time left from the drop rate. Hover a row for kills left and where the item drops.")
    check(1,"flash","Flash rows on progress","A row glows briefly when its count rises, green when the goal is reached.")
    heading(1,"Minute chart")
    check(1,"chart","Chart under the earnings line","One bar for each active minute, with your average as a dashed line. Hover a bar for that minute, click the chart for value, XP or kills. Also /hm chart.")
    st.chartMeasure=segment(1,"chartMeasure",{"Value","XP","Kills"},
        {Value={"Value","Coins plus items at what they sell for, before spending."},XP={"XP","All XP. At the level cap the chart shows value."},
         Kills={"Kills","In dungeons the game hides some kills, so the bars can show too few."}})
    st.chartRange=segment(1,"chartRange",{"15 min","30 min","60 min"},{["15 min"]={"The last 15 active minutes"},["30 min"]={"The last 30 active minutes"},["60 min"]={"The last 60 active minutes"}},
        66,{["15 min"]=15,["30 min"]=30,["60 min"]=60})
    heading(2,"Top lists")
    st.topMobs=slider(2,"Top mobs in a Free hunt","topMobs",0,10,1)
    st.topLoot=slider(2,"Most valuable loot","topLoot",0,10,1,function(v) return v==0 and "off" or tostring(v) end)
    check(2,"lootJunk","Gray items in top loot","Off: vendor trash stays out of the most valuable loot. Details → Items still lists it.")
    label(2,"Run line")
    st.runLine=segment(2,"runLine",{"Auto","Off"},
        {Auto={"Auto","Inside a dungeon or raid during a hunt: the run, its bosses and its time. Hover it for the run's value."},
         Off={"Off","Never shown. Runs are still counted."}})
    label(2,"Chase line")
    st.chaseLine=segment(2,"chaseLine",{"Auto","Off"},
        {Auto={"Auto","During a hunt, for 10 minutes after a try at a chased item: its tries and your chance by now. Hover it for the rest."},
         Off={"Off","Never shown. Tries are still counted."}})
    label(2,"Better spot line")
    st.moveLine=segment(2,"moveLine",{"Auto","Off"},
        {Auto={"Auto","The last line of the tracker, only while another spot of yours pays at least 25% more than here, the trip included. Click it for a waypoint."},
         Off={"Off","Never shown."}})

    page("Hunting")
    heading(1,"Auto-pause")
    check(1,"autoRest","In town or an inn","Pauses while you are in a rested area and resumes when you leave.")
    check(1,"autoTaxi","On a flight path","Pauses during taxi flights.")
    check(1,"autoDead","While dead","Pauses while you are dead or a ghost.")
    st.idle=slider(1,"When idle","idleMinutes",0,30,1,function(v) return v==0 and "off" or (v.." min") end)
    st.autoFinish=slider(1,"Save a hunt paused for","autoFinish",0,60,5,function(v) return v==0 and "off" or (v.." min") end)
    check(1,"autoResume","Resume after a reload","After /reload or logging in, a running hunt waits paused and resumes with your first fight or loot. Off: it waits for Resume.")
    heading(1,"Auto-start")
    st.autoStart=segment(1,"autoStart",{"Off","Kill","Gather","Both"},
        {Off={"Off","Hunts start only when you click Start or Free Hunt."},
         Kill={"On your first kill","Your first kill outside town starts a hunt and counts. Not on a flight, while dead, or for 2 minutes after you click Stop."},
         Gather={"On your first gather","Your first herb, vein, skinned corpse or catch outside town starts a hunt and counts."},
         Both={"Kill or gather","Whichever comes first."}},56)
    st.autoStartAs=segment(1,"autoStartAs",{"Free hunt","My setup"},
        {["Free hunt"]={"Free hunt","Count every kill, no goals. Your New Hunt setup is kept."},
         ["My setup"]={"My setup","Start the hunt set up in New Hunt. A Free hunt when the setup is not ready."}},
        80,{["Free hunt"]="Free",["My setup"]="Setup"})
    check(1,"autoDungeons","Also in dungeons","Auto-start inside dungeons and raids too.")
    heading(1,"Dungeons")
    check(1,"runs","Track dungeon runs","During a hunt, each visit to a copy of a dungeon or raid is a run: time inside, bosses, your group's kills and your loot. Journal → Runs, and Plan lists your dungeons.")
    heading(2,"Kills")
    check(2,"ignoreCritters","Ignore critters","Critters killed by area damage are not counted.")
    st.ignoredLabel=label(2,"Ignored mobs")
    st.ignored=add(2,U.list(cur.frame,5,20,200,function(r)
        r.name=U.flex(r,6,66)
        r.del=U.button(r,58,16,"Remove",function()
            if r.value then H.db.ignore[r.value.id]=nil draw() end
        end,{"Stop ignoring","Counts this mob again in Free hunts."})
        r.del:SetPoint("RIGHT",r,"RIGHT",-4,0)
    end),104,"list")
    check(2,"recap","Recap after a hunt","When a hunt is saved: what it made, how that compares with your usual there, and the best drop. Opens instead of New Hunt, never in a fight.")
    heading(2,"Profit")
    check(2,"trackSpending","Count spending","Repairs, vendor purchases and flights paid during a hunt, also while it is paused in town. Shown as spent and net.")
    check(2,"questGold","Count quest gold","Gold from quest rewards during a hunt, as its own line. It is part of net, not of the estimate.")
    check(2,"netValue","Show net value","The value line, its per-hour rate and the value goal count net: the estimate plus quest gold, minus spending.")
    heading(2,"Chases")
    check(2,"chase","Count chase tries","Every corpse you loot of a mob that drops a chased item, and every node or catch that yields it, with or without a hunt, on every character. Journal → Goals.")

    page("Gathering")
    heading(1,"Gathering")
    check(1,"gather","Count gathering","Herbs, veins, skinned corpses and fishing count as nodes, with what each yields. Off: their items count as plain loot.")
    label(1,"Tracker line")
    st.gatherLine=segment(1,"gatherLine",{"Auto","Always","Off"},
        {Auto={"Auto","Nodes per hour and kinds, shown after your first gather in a hunt."},
         Always={"Always","Shown in every hunt, also at 0."},Off={"Off","Never shown. Gathering is still counted."}})
    check(1,"gatherSkin","Count skinning","Skinning a corpse counts as a node. Off: leather counts as that mob's loot.")
    check(1,"gatherFish","Count fishing","Each catch counts as a node.")
    heading(2,"Tooltips")
    check(2,"nodeTips","Node tooltips","Hover an herb, vein or pool for how often you gathered it, what it yields and its value per node.")
    note(2,"Gathering is told apart by what you loot: herbs and ore from an object, leather from a corpse you already looted. Chests count as plain loot.",76)

    page("Planner")
    heading(1,"Database")
    check(1,"useDatabase","Use LibForeverData","Drop chances, levels and spawn points for mobs you have not killed, from LibForeverData (installed with Polestar). Your own kills always count first.")
    st.dbNote=note(1,"",90)
    heading(1,"Coach")
    check(1,"coachLine","Coach in New Hunt","The best hunt for your time above the goals, with the next two behind the arrows. Journal → Plan → Coach sets your time and what you want.")
    heading(2,"World map")
    check(2,"mapSpots","Your spots","A coin at each of your farming spots, bigger for more value per hour. Click it to load its best hunt, right-click for a waypoint.")
    check(2,"mapTargets","Target spawns while hunting","Green dots where the running hunt's targets spawn, and the best mob for each item goal.")
    check(2,"mapPreview","Planner preview","Map in the Plan tab marks the picked mob's spawns in amber.")
    heading(2,"Farm loops")
    check(2,"loopMap","Loop on the world map","The stops and the way of the loop you walk, the next stop in amber. Click a stop to go there next, right-click to drop it.")
    check(2,"loopMini","Loop on the minimap","Your next three stops as dots, at the edge while they are out of view.")
    check(2,"loopTune","Suggest a better loop","After a lap the loop is planned again with your own times. A plan at least 10% better is offered in the tracker; nothing changes by itself.")
    note(2,"Pins show on zone maps. Spots come from your saved hunts outside dungeons.",44)

    page("Alerts")
    heading(1,"Goals")
    check(1,"announce","Goal reached message","Prints a chat line when a mob, item, value or XP goal is reached.")
    check(1,"alertLevel","Level-up message","When you reach a level: how long you hunted for it, your kills and XP per hour. Never in combat. Journal → Records → Levels keeps them all.")
    check(1,"sound","Sound when a hunt ends","Plays the ready-check sound on Complete or Time is up.")
    heading(1,"Bags")
    check(1,"alertBags","Bag space alert","Once when free slots fall to the level below, and once when the bags are full. Normal bags only.")
    st.bagWarn=slider(1,"Warn at free slots","bagWarn",1,20,1)
    heading(1,"Durability")
    check(1,"alertDurability","Durability alert","Once at the level below and once at 10%, for the most worn equipped item.")
    st.durWarn=slider(1,"Warn at","durWarn",15,60,5,pct)
    heading(1,"Chases and savings")
    check(1,"alertChase","Chase drop","When a chased item drops: a sound, a message on screen and the try it took. The hunt is starred in History.")
    check(1,"alertSavings","Savings goal reached","Once when your gold reaches the savings goal, and again only after it falls below 95% of it.")
    heading(2,"How alerts show")
    st.alertStyle=segment(2,"alertStyle",{"Chat","Sound","Screen"},
        {Chat={"Chat only","A HuntMaster line in chat."},Sound={"Chat and sound","A chat line and the raid warning sound."},
         Screen={"Screen","A chat line, the sound and a message in the middle of the screen."}})
    check(2,"alertsHunting","Only during hunts","Bag and durability alerts only while a hunt is running or paused.")
    check(2,"supplyMarker","Warning in the tracker","A small Bags or durability marker beside the clock, only while bags are low, filling within 30 minutes, or gear needs repair. Hover it for details.")
    note(2,"Each alert shows once when its level is crossed and again only after you free space or repair. In combat it waits until the fight ends.",60)
    heading(2,"Big drops")
    check(2,"alertDrop","Big drop alert","Once for each looted item worth at least the amount below each. The hunt is starred in History.")
    st.dropWarn=slider(2,"Item worth at least","dropWarn",1,250,1,function(v) return v.."g" end)
    heading(2,"Spots")
    check(2,"alertMove","Better spot message","After 20 minutes, once when another spot of yours on this continent beats your last 15 minutes by 25% or more, the trip included. Never in combat.")
    check(2,"alertTrial","Trial result message","The result of a 15-minute spot trial as a chat line. Never in combat.")

    page("Tooltips")
    heading(1,"Mob tooltips")
    st.mobTips=segment(1,"mobTips",{"Off","Compact","Full"},
        {Off={"Off","Mob tooltips stay as the game shows them."},
         Compact={"Compact","Kills, loot value and XP per kill, and the top drops on one line."},
         Full={"Full","Every known drop on its own line, with coins and how many corpses were looted. Hold Shift for this in Compact."}})
    check(1,"tipsHunting","Only while hunting","Adds the lines only while a hunt is running.")
    st.tipDrops=slider(1,"Drops in Compact","tipDrops",0,5,1,function(v) return v==0 and "none" or tostring(v) end)
    check(1,"chaseTips","Chases in tooltips","Item tooltips show a chased item's tries and your chance by now; mob tooltips name the chases the mob drops.")
    check(1,"deaths","Where you died fighting","Remembers the mobs you were fighting when you died, on every character. Their tooltip and the Coach warn you.")
    check(1,"tipDatabase","Mobs you have not killed","Their drops from LibForeverData, marked db, with the loot value per kill at your prices.")
    note(2,"Hover a mob to see what your saved hunts on every character know about it: kills, loot value and XP per kill, and its top drops with their drop chance.\n\nItem goals are listed first, in green.",120)

    page("Prices")
    heading(1,"Item value")
    st.valuation=segment(1,"valuation",{"Best","Auction","Vendor"},
        {Best={"Best","The higher of the vendor price and the auction price after the 5% Auction House cut."},
         Auction={"Auction","The auction price after the 5% cut when there is a recent quote, else the vendor price."},
         Vendor={"Vendor","Vendor prices only: what you get by selling everything to a merchant."}})
    heading(1,"Oldest auction quote")
    st.quoteDays=segment(1,"quoteDays",{"1 day","3 days","7 days"},
        {["1 day"]={"1 day","Only quotes from the last day count. Older items fall back to the vendor price."},
         ["3 days"]={"3 days","Quotes up to 3 days old count."},
         ["7 days"]={"7 days","Quotes up to a week old count, marked older after a day."}},66,{["1 day"]=1,["3 days"]=3,["7 days"]=7})
    heading(2,"Price sources")
    check(2,"priceScans","HuntMaster scans","Prices from Refresh prices at the Auction House.")
    check(2,"priceNaowh","NaowhForever","Prices from NaowhForever, when it is installed.")
    check(2,"priceAuctionator","Auctionator","Prices from Auctionator, when it is installed.")
    note(2,"The newest quote from the sources on is used. With none, items count at the vendor price.",44)

    page("Data")
    heading(1,"Mob database")
    st.mobCount=note(1,"",44)
    st.rebuild=confirmButton(1,"rebuild","Rebuild from history",function()
        H.rebuildShared() H.dropReset()
        H.say("Mob database rebuilt from this character's history.")
    end,{"Rebuild from history","Starts over from this character's saved hunts. Other characters add theirs at their next login."})
    st.clear=confirmButton(1,"clear","Clear mob database",function()
        H.clearShared() H.dropReset()
        H.say("Mob database cleared.")
    end,{"Clear mob database","Forgets every mob and node on all characters. Saved hunts are kept."})
    heading(2,"History")
    st.history=slider(2,"Saved hunts kept","historySize",50,500,50)
    note(2,"The oldest hunts are removed when the next hunt is saved.",30)
    check(2,"skipShort","Skip short empty hunts","A hunt under 2 minutes with no kills, loot or coins is not saved to History. Stop also offers Discard for any hunt.")
    heading(2,"Settings")
    st.resetAll=confirmButton(2,"settings","Reset all settings",function()
        for k,v in pairs(H.DEFAULTS) do S[k]=v end
        H.applySettings()
        H.say("All settings restored.")
    end,{"Reset all settings","Restores every setting on every page. Hunts, presets and the mob database are kept."})

    local function drawSettings()
        for _,name in ipairs(CATS) do
            st.sections[name].frame:SetShown(name==st.cat)
            U.select(st.catButtons[name],name==st.cat)
        end
        for _,w in ipairs(st.refreshers) do w:refresh() end
        for _,c in ipairs(st.checks) do c:refresh() end
        for _,b in ipairs(st.confirms) do b:SetText(st.confirm==b.key and "Click again to confirm" or b.base) end
        local list={}
        for id,n in pairs(H.db.ignore) do list[#list+1]={id=id,name=type(n)=="string" and n or ("NPC #"..id)} end
        table.sort(list,function(a,b) return a.name<b.name end)
        st.ignored:set(list,function(r,x) r.name:SetText(x.name..U.paint("dim","  #"..x.id)) end,
            "None. Choose Always ignore when you remove a mob from a Free hunt.")
        local n,nodes=H.sharedCount()
        local L=LibForeverData
        st.dbNote:SetText(type(L)~="table" and "LibForeverData is not installed. It comes with Polestar. Without it, the Planner uses your own hunts only."
            or not S.useDatabase and "LibForeverData is installed but not used."
            or ("LibForeverData "..tostring(L.version or "").." is in use. Its data is read in memory and never saved."))
        st.mobCount:SetText(H.group(n).." mob"..(n==1 and "" or "s").." and "..H.group(nodes).." node type"..(nodes==1 and "" or "s")
            .." known from saved hunts on all your characters. Used for drop rates and tooltips.")
    end

    -- Positions for a given size.
    local function layout(w,h)
        w,h=math.floor(w),math.floor(h)
        local iw=w-20
        hp.title:SetWidth(iw-270)
        hp.sub:SetWidth(iw)
        hp.empty:SetWidth(iw)
        hp.width=iw
        hp.placeCards()
        hp.list:resize(iw,math.floor((h-182-44)/20))
        hp.mobs:resize(iw,math.floor((h-182-44)/20))
        hp.nodes:resize(iw,math.floor((h-182-44)/20))
        hp.runs:resize(iw,math.floor((h-182-44)/20))
        hp.timeline:resize(iw,math.floor((h-182-44)/20))
        hp.status:SetWidth(iw-433)
        hp.status:SetWordWrap(false)
        hi.list:resize(iw,math.floor((h-86-36)/22))
        hi.note:SetWidth(iw)
        local per=w>=820 and 4 or 3
        local rw=math.floor((iw-(per-1)*8)/per)
        for i,c in ipairs(re.cards) do
            c:SetWidth(rw)
            U.at(c,re,10+((i-1)%per)*(rw+8),98+math.floor((i-1)/per)*78)
            for _,t in ipairs({c.label,c.value,c.sub}) do t:SetWidth(rw-16) end
        end
        re.note:SetWidth(iw)
        re.list:resize(iw,math.floor((h-114-36)/22))
        pr.help:SetWidth(iw-190)
        pr.list:resize(iw,math.floor((h-124-20)/26))
        layoutPlan(w,h)
        layoutGoals(w,h)
        -- Settings: two columns to the right of the category list.
        local px=146
        local cw=math.floor((iw-px-10)/2)
        for _,p in pairs(st.sections) do
            for i,col in ipairs(p.cols) do
                local x,y=px+(i-1)*(cw+10),68
                for _,e in ipairs(col) do
                    U.at(e.w,p.frame,x,y)
                    if e.kind=="slider" then
                        e.w:SetWidth(cw-10)
                        e.w.slider:SetWidth(cw-10)
                    elseif e.kind=="check" or e.kind=="note" then e.w:SetWidth(cw-10)
                    elseif e.kind=="button" then e.w:SetWidth(math.min(220,cw-10))
                    elseif e.kind=="list" then e.w:resize(cw-10,5) end
                    y=y+e.h
                end
            end
            p.defaults:ClearAllPoints()
            p.defaults:SetPoint("BOTTOMRIGHT",p.frame,"BOTTOMRIGHT",-12,12)
        end
    end
    local w,h=U.size("journal",W0,H0,MINW,MINH,MAXW,MAXH)
    f:SetSize(w,h)
    U.resizable(f,"journal",MINW,MINH,MAXW,MAXH,function(nw,nh) layout(nw,nh) draw() end)
    H.layoutBook=function()
        f:SetSize(W0,H0)
        layout(W0,H0)
        draw()
    end
    layout(w,h)

    draw=function()
        if not f:IsShown() then return end
        for _,t in ipairs(TABS) do
            pages[t]:SetShown(t==tab)
            U.select(tabs[t],t==(record and "History" or tab))
        end
        f.count:SetText(#d.history.." saved hunt"..(#d.history==1 and "" or "s"))
        if tab=="Current" then drawHunt()
        elseif tab=="Plan" then drawPlan()
        elseif tab=="Chases" then drawGoals()
        elseif tab=="History" then drawHistory()
        elseif tab=="Records" then drawRecords()
        elseif tab=="Settings" then drawSettings()
        else drawPresets() end
    end
    H.redraw=draw
    H.updateBook=draw
    H.buildOptions()
end
-- Esc → Options → AddOns → HuntMaster: the basics and a way into the full settings.
function H.buildOptions()
    if H.options or not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local S=H.db.settings
    local p=CreateFrame("Frame")
    p.name="HuntMaster"
    local t=U.at(U.text(p,"title","accent"),p,16,16)
    t:SetText("HuntMaster")
    local sub=U.at(U.text(p,"small","dim"),p,16,40)
    sub:SetWidth(560)
    sub:SetWordWrap(true)
    sub:SetText("Mob and item goals, kill, XP and value rates, drop-rate ETAs and mob tooltips. Every setting is in the HuntMaster journal.")
    p.open=U.at(U.button(p,220,24,"Open HuntMaster settings",function()
        if SettingsPanel and SettingsPanel.IsShown and SettingsPanel:IsShown() and HideUIPanel then pcall(HideUIPanel,SettingsPanel) end
        H.book("Settings")
    end,nil,"primary"),p,16,72)
    p.checks={}
    local function check(key,text,y)
        local c=U.at(U.check(p,text,function() return S[key] end,function(v) S[key]=v H.applySettings() end),p,16,y)
        p.checks[#p.checks+1]=c
        return c
    end
    check("minimap","Minimap button",112)
    check("lock","Lock tracker",136)
    p:SetScript("OnShow",function() for _,c in ipairs(p.checks) do c:refresh() end end)
    local ok,cat=pcall(Settings.RegisterCanvasLayoutCategory,p,"HuntMaster")
    if ok and cat then
        pcall(Settings.RegisterAddOnCategory,cat)
        H.optionsCategory=cat
    end
    H.options=p
end
