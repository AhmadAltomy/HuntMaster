local _,H=...
local U=H.U
-- Default size and bounds; extra height is shared by the mob and item lists.
local W0,H0,MAXW,MAXH=440,566,680,840
local COACH=28 -- height of the Coach line, part of H0; hidden, the lists get it
local LIST=3 -- default rows in each list
local ROW=22
local MODES={"Individual","Combined","Free"}
local MODE_HELP={Individual="Each mob has its own kill goal.",Combined="Every listed mob counts toward one shared total.",
    Free="Every mob you kill is counted and added to the list. No kill goal."}
local RULES={"All","Any","Kills","Loot","Time"}
local RULE_HELP={All="Ends when every kill and item goal is reached.",Any="Ends as soon as any one goal is reached.",
    Kills="Ends when every kill goal is reached. Items are only tracked.",
    Loot="Ends when every item goal is reached. Kills are only tracked.",
    Time="Ends when the timer runs out. Set the minutes on the right."}
local function tips(help)
    local t={}
    for k,v in pairs(help) do t[k]={k,v} end
    return t
end
StaticPopupDialogs.HUNTMASTER_REMOVE={
    text="%s",button1="Remove",button2=CANCEL or "Cancel",button3="Always ignore",
    timeout=0,whileDead=true,hideOnEscape=true,
    OnAccept=function(_,x) H.removeGoal(x) H.refresh() end,
    OnAlt=function(_,x) H.removeGoal(x,true) H.refresh() end,
}

function H.buildSetup()
    local d=H.db
    local f=U.window("HuntMasterSetup",W0,H0,"New Hunt")
    f:SetPoint("CENTER")
    H.setup=f
    local draw
    -- Number boxes. In setup a value applies as it is typed. Mid-hunt it is held
    -- until the box loses focus, Enter or Done, so a half-typed number never
    -- completes or reopens the hunt.
    local fields={}
    local function flush(e)
        local v=e.pending
        e.pending=nil
        if v==nil or d.state=="setup" then return end
        if e.target~=nil and e.row and e.row.value~=e.target then return end
        e.apply(v)
        H.edited()
        H.refresh()
    end
    local function commit() for _,e in ipairs(fields) do flush(e) end end
    local function field(parent,w,h,apply,row)
        local e
        e=U.input(parent,w,h,true,function(v)
            if d.state=="setup" then apply(v) draw()
            else
                e.pending=v
                e.target=row and row.value or nil
            end
        end)
        e.apply,e.row=apply,row
        e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
        e:SetScript("OnEditFocusLost",function(self) U.skin(self,"bg","line") flush(self) end)
        fields[#fields+1]=e
        return e
    end
    f.presets=U.right(U.button(f.head,64,18,"Presets",function() H.book("Presets") end,{"Presets","Save this setup or load a saved one."}),f.head,96,4)
    U.right(U.button(f.head,64,18,"Journal",function() H.book("History") end,{"Journal","History, records, prices and settings."}),f.head,28,4)

    local sections={}
    local function section(text)
        local t=U.text(f,"small","accent")
        t:SetText(text:upper())
        local line=f:CreateTexture(nil,"ARTWORK")
        line:SetColorTexture(U.C.line[1],U.C.line[2],U.C.line[3],1)
        line:SetHeight(1)
        local s={text=t,line=line}
        sections[#sections+1]=s
        return s
    end
    local function place(s,y)
        U.at(s.text,f,10,y)
        s.line:ClearAllPoints()
        s.line:SetPoint("TOPLEFT",f,"TOPLEFT",10,-(y+13))
        s.line:SetPoint("TOPRIGHT",f,"TOPRIGHT",-10,-(y+13))
    end

    -- Coach: the best hunt for your time, above the goals, with the next two behind the arrows.
    local coach=CreateFrame("Button",nil,f,"BackdropTemplate")
    f.coach=coach
    coach:SetHeight(22)
    U.skin(coach,"raised","line")
    coach.text=U.text(coach,"small","text")
    coach.text:SetPoint("LEFT",coach,"LEFT",8,0)
    coach.text:SetPoint("RIGHT",coach,"RIGHT",-120,0)
    local function step(n)
        local rows=coach.rows or {}
        if #rows==0 then return end
        coach.at=(coach.at-1+n)%#rows+1
        draw()
    end
    coach.prev=U.right(U.button(coach,16,16,"<",function() step(-1) end,"The suggestion before"),coach,96,3)
    coach.count=U.right(U.text(coach,"small","dim","CENTER",28),coach,67,6)
    coach.next=U.right(U.button(coach,16,16,">",function() step(1) end,"The next suggestion"),coach,50,3)
    local useTip={"Use","Fills this window with the suggestion, and your time as the timer. Nothing starts until you click Start Hunt."}
    coach.use=U.right(U.button(coach,42,16,"Use",function()
        local err=coach.value and H.coachUse(coach.value)
        if err then H.say(err) return end
        H.refresh()
    end,useTip,"primary"),coach,4,3)
    coach:SetScript("OnClick",function() H.planView("Coach") H.book("Plan") end)
    coach:SetScript("OnEnter",function(self)
        U.skin(self,"hover","line")
        U.tooltip(self,function(tip)
            if self.value then H.coachTip(tip,self.value) tip:AddLine(" ") else tip:SetText("Coach") end
            tip:AddLine("Click to choose your time and what you want.",.56,.6,.66,true)
        end)
    end)
    coach:SetScript("OnLeave",function(self) U.skin(self,"raised","line") U.leave() end)
    coach.at=1
    function coach.draw()
        local rows=H.coach(H.coachAsk())
        coach.rows=rows
        if coach.at>#rows then coach.at=1 end
        local x=rows[coach.at]
        coach.value=x
        for _,w in ipairs({coach.prev,coach.count,coach.next}) do w:SetShown(#rows>1) end
        coach.use:SetShown(x~=nil)
        coach.use:SetText(x and x.loop and "Start" or "Use")
        coach.use.tip=x and x.loop and {"Start","Walks this loop in a new Free hunt."} or useTip
        coach.count:SetText(coach.at.."/"..#rows)
        if not x then
            coach.text:SetText(U.paint("accent","Coach").."  "..U.paint("dim",d.coach.want=="Item" and not d.coach.item and "Pick the item you want…" or "Suggests a hunt once you have saved a few…"))
            return
        end
        local total,per=H.coachTotal(x,d.coach.minutes)
        coach.text:SetText(U.paint("accent","Coach").."  "..x.name..(x.zone and x.zone~=x.name and U.paint("dim",", "..x.zone) or "")
            .."  "..U.paint("gold",total)..U.paint("dim"," "..per))
    end

    -- Targets
    local secTargets=section("Targets")
    f.addTarget=U.button(f,100,22,"Add Target",function() H.addTarget() end,
        {"Add Target","Target a hostile creature first. Each entry uses its NPC ID, so every mob of that kind counts."})
    f.target=U.text(f,"small","dim")
    f.modes=U.segment(f,96,20,MODES,function() return d.mode end,function(v)
        d.mode=v
        if d.state~="setup" then H.edited() H.refresh() else draw() end
    end,tips(MODE_HELP))
    f.totalLabel=U.text(f,"small","dim","RIGHT",40)
    f.totalLabel:SetText("Total")
    f.goal=field(f,74,20,function(v) if v>=1 then d.goal=v end end)
    f.modeHelp=U.text(f,"small","dim")
    f.mobs=U.list(f,4,ROW,W0-20,function(r)
        r.name=U.flex(r,6,100)
        r.count=field(r,64,18,function(v) if r.value then r.value.n=math.max(0,v) end end,r)
        r.count:SetPoint("RIGHT",r,"RIGHT",-100,0)
        r.goal=field(r,64,18,function(v) if r.value and v>=1 then r.value.goal=v end end,r)
        r.goal:SetPoint("RIGHT",r,"RIGHT",-30,0)
        r.del=U.button(r,20,18,"X",function()
            local m=r.value
            if not m then return end
            if d.state~="setup" and (m.n>0 or H.mode()=="Free") then
                StaticPopup_Show("HUNTMASTER_REMOVE",("Remove %s%s from this hunt?\n\nAlways ignore also stops counting it in every Free hunt.")
                    :format(m.name,m.n>0 and (" and its "..m.n.." kills") or ""),nil,m)
            else H.removeGoal(m) H.refresh() end
        end,"Remove","danger")
        r.del:SetPoint("RIGHT",r,"RIGHT",-4,0)
    end)
    f.mobHead=U.columns(f.mobs,{{30,64,"CENTER","Goal",true},{100,64,"CENTER","Count",true}})

    -- Item goals
    local secItems=section("Item goals")
    local input=U.input(f,W0-144,22,false)
    f.input=input
    local function addItem()
        local text=input:GetText() or ""
        local id=tonumber(text:match("item:(%d+)") or text)
        if not id or id<=0 or id%1~=0 then H.say("Drag an item, shift-click one, or enter an item ID.") return end
        local name,link=C_Item.GetItemInfo(id)
        if not name then
            if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
            H.say("Loading item details. Try again in a moment.") return
        end
        local err=H.addItem({id=id,item=true,name=name,link=link,goal=1,bags=false})
        if err then H.say(err) return end
        input:SetText("")
        input:ClearFocus()
        H.refresh()
        f.items:scroll(#d.items)
    end
    local function drop(self)
        local kind,id,link=GetCursorInfo()
        if kind=="item" then
            self:SetText(link or tostring(id))
            ClearCursor()
            addItem()
        end
    end
    input:SetScript("OnReceiveDrag",drop)
    input:SetScript("OnMouseUp",drop)
    input:SetScript("OnEnterPressed",addItem)
    local function paste(link)
        if f:IsShown() and input:HasFocus() and type(link)=="string" and link:find("|Hitem:",1,true) then
            input:SetText(link)
            addItem()
            return true
        end
    end
    if hooksecurefunc then
        if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink",paste) end
        if HandleModifiedItemClick then hooksecurefunc("HandleModifiedItemClick",function(link)
            if IsModifiedClick and IsModifiedClick("CHATLINK") then paste(link) end
        end) end
    end
    f.addItem=U.button(f,118,22,"Add item",addItem,{"Add item","Uses the item link or ID in the box."})
    -- Gathering goals: any herb, ore or leather, a number of nodes, or a gatherable item you know.
    local picker=CreateFrame("Frame",nil,f,"BackdropTemplate")
    f.picker=picker
    picker:SetSize(250,252)
    picker:SetPoint("TOPLEFT",f,"TOPRIGHT",4,0)
    U.skin(picker,"bg","line")
    picker:Hide()
    picker.title=U.at(U.text(picker,"small","accent"),picker,8,8)
    picker.title:SetText("ADD A GATHERING GOAL")
    picker.close=U.right(U.button(picker,18,16,"X",function() picker:Hide() end,"Close"),picker,6,5)
    picker.list=U.at(U.list(picker,11,20,236,function(r)
        r.icon=r:CreateTexture(nil,"ARTWORK")
        r.icon:SetSize(16,16)
        r.icon:SetPoint("LEFT",r,"LEFT",4,0)
        r.icon:SetTexCoord(.08,.92,.08,.92)
        r.name=U.flex(r,24,70)
        r.note=U.rcell(r,4,66,"RIGHT","small","dim")
    end),picker,6,26)
    local function pick(x)
        local g
        if x.type then g=H.typeGoal(x.type,20)
        else
            local name,link=C_Item.GetItemInfo(x.id)
            g={id=x.id,item=true,name=name or H.itemLabel(x.id),link=link,goal=20,bags=false}
        end
        local err=H.addItem(g)
        if err then H.say(err) return end
        picker:Hide()
        H.refresh()
        f.items:scroll(#d.items)
    end
    function picker.draw()
        local data={}
        for _,t in ipairs(H.TYPE_GOALS) do data[#data+1]={type=t} end
        for _,x in ipairs(H.gatherables()) do data[#data+1]=x end
        picker.list:set(data,function(r,x)
            if x.type then
                r.icon:SetTexture(x.type.icon)
                r.name:SetText(x.type.name)
                r.note:SetText(x.type.nodes and "nodes" or "any item")
            else
                r.icon:SetTexture(U.itemIcon(x.id))
                r.name:SetText(H.itemLabel(x.id))
                r.note:SetText(x.source)
            end
            r.click=function() pick(x) end
            r.enter=function(self)
                U.tooltip(self,x.type and {x.type.name,x.type.nodes and "Counts herbs, veins, pools or skinned corpses you gather this hunt."
                    or "Counts every item of this kind you loot this hunt."} or {H.itemLabel(x.id),"Add as an item goal of 20. Change the amount in the list."})
            end
        end,"")
    end
    f.gather=U.button(f,88,22,"Gathering…",function()
        if picker:IsShown() then picker:Hide() else picker.draw() picker:Show() end
    end,{"Gathering goals","Any herb, ore or leather, a number of nodes, or an herb, ore or leather you have gathered or carry."})
    f.itemHelp=U.text(f,"small","dim")
    f.itemHelp:SetText("Drag a bag item onto the box, or click the box and shift-click an item.")
    f.items=U.list(f,4,ROW,W0-20,function(r)
        r.icon=r:CreateTexture(nil,"ARTWORK")
        r.icon:SetSize(16,16)
        r.icon:SetPoint("LEFT",r,"LEFT",4,0)
        r.icon:SetTexCoord(.08,.92,.08,.92)
        r.name=U.flex(r,26,186)
        r.count=field(r,58,18,function(v) if r.value and not r.value.bags then r.value.n=math.max(0,v) end end,r)
        r.count:SetPoint("RIGHT",r,"RIGHT",-186,0)
        r.have=U.rcell(r,186,58,"CENTER","small","dim")
        r.goal=field(r,58,18,function(v) if r.value and v>=1 then r.value.goal=v end end,r)
        r.goal:SetPoint("RIGHT",r,"RIGHT",-122,0)
        r.mode=U.segment(r,44,18,{"Loot","Bags"},function() return r.value and r.value.bags and "Bags" or "Loot" end,
            function(v)
                if not r.value then return end
                r.value.bags=v=="Bags"
                if d.state~="setup" then
                    if not r.value.bags then
                        r.value.n=0
                        for _,item in pairs(d.session.loot) do if item.id==r.value.id then r.value.n=r.value.n+item.n end end
                    end
                    H.edited() H.refresh()
                else draw() end
            end,
            {Loot={"Newly collected","Counts what you loot during the hunt. Using or selling it later does not lower the count."},
             Bags={"Total in bags","Follows your bag count, starting items included. Using items mid-hunt lowers the count."}})
        r.mode:SetPoint("RIGHT",r,"RIGHT",-30,0)
        r.del=U.button(r,20,18,"X",function() if r.value then H.removeGoal(r.value) H.refresh() end end,"Remove","danger")
        r.del:SetPoint("RIGHT",r,"RIGHT",-4,0)
        -- Adds the mob that drops this item most, with enough kills for the goal.
        r.src=U.button(r,44,18,"+ mob",function()
            local b=r.value and H.bestSource(r.value)
            if not b then return end
            local err=H.add(b.id,b.name,b.kills)
            if err then H.say(err) return end
            H.refresh()
        end)
        r.src:SetPoint("RIGHT",r,"RIGHT",-186,0)
        r.enter=function(self)
            if self.value and GameTooltip then
                GameTooltip:SetOwner(self,"ANCHOR_LEFT")
                if self.value.link then GameTooltip:SetHyperlink(self.value.link) GameTooltip:AddLine(" ")
                else GameTooltip:SetText(self.value.name or "?") end
                H.dropTip(GameTooltip,self.value,true)
                GameTooltip:Show()
            end
        end
    end)
    f.itemHead=U.columns(f.items,{{122,58,"CENTER","Goal",true},{186,58,"CENTER","Count",true}})

    -- One suggestion under the item goals: the best mob for the last item goal that no
    -- target drops, with buttons to add it, go there or open the Planner.
    f.suggest=U.text(f,"small","dim")
    f.sugAdd=U.button(f,44,18,"+ mob",function()
        local x=f.sug
        if not x then return end
        local err=H.add(x.id,x.name,x.kills)
        if err then H.say(err) return end
        H.refresh()
    end)
    f.sugGo=U.button(f,30,18,"Go",function() if f.sug then H.goTo(f.sug.id,f.sug.name) end end,
        {"Go","Sets the waypoint arrow to where this mob lives."})
    f.sugPlan=U.button(f,46,18,"Plan…",function() H.book("Plan",f.sug and f.sug.item or nil) end,
        {"Plan","Every mob that drops this item, with drop rates and the time your goal takes."})

    -- Finish rule and timer
    local secFinish=section("Finish")
    f.rules=U.segment(f,62,20,RULES,function() return d.rule end,function(v)
        d.rule=v
        if d.state~="setup" then H.edited() H.refresh() else draw() end
    end,tips(RULE_HELP))
    f.timerLabel=U.text(f,"small","dim","RIGHT",40)
    f.timerLabel:SetText("Timer")
    f.minutes=field(f,46,20,function(v) if d.state=="setup" then d.minutes=v else H.setTimer(v) end end)
    f.minLabel=U.text(f,"small","dim")
    f.minLabel:SetText("min")
    -- Value goal: whole gold of value (est., or net when spending is subtracted).
    f.valueLabel=U.text(f,"small","dim")
    f.valueLabel:SetText("Value goal")
    f.value=field(f,56,20,function(v)
        d.valueGoal=math.max(0,math.floor(tonumber(v) or 0))
    end)
    f.valueHelp=U.text(f,"small","dim")
    -- Level goal: a level to reach, or XP to gain.
    f.xpLabel=U.text(f,"small","dim")
    f.xpLabel:SetText("XP goal")
    f.xpKind=U.segment(f,44,20,{"Level","XP"},function() return d.xpGoal.kind end,function(v)
        if v==d.xpGoal.kind then return end
        d.xpGoal={kind=v,n=0}
        if d.state~="setup" then H.edited() H.refresh() end
        draw()
    end,{Level={"Reach a level","The hunt's goal is this level, such as 25. 0 = none."},XP={"Gain XP","The hunt's goal is this much XP, such as 50000. 0 = none."}})
    f.xp=field(f,56,20,function(v)
        d.xpGoal={kind=d.xpGoal.kind,n=math.max(0,math.floor(tonumber(v) or 0))}
        if d.state~="setup" then H.edited() H.refresh() end
    end)
    f.ruleHelp=U.text(f,"small","dim")

    -- Footer
    f.sound=U.button(f,80,24,"",function() d.settings.sound=not d.settings.sound draw() end,"Play a sound when a hunt ends")
    f.ready=U.text(f,"small","dim")
    f.start=U.button(f,140,24,"Start Hunt",function()
        if f.editing then commit() f:Hide() else H.run("start") end
    end,nil,"primary")
    f.free=U.button(f,100,24,"Free Hunt",function() H.run("free") end,
        {"Free Hunt","Start now and count every mob you kill, with no goals. Your setup above is kept for next time. Also /hm go."})
    f.try=U.button(f,72,24,"Try 15m",function() H.try() end,
        {"Try a spot","Starts a Free hunt and measures this place for 15 active minutes, then says whether it beats your best other spot here, the trip included. Also /hm try."})
    f.sound:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",10,10)
    f.try:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-272,10)
    f.ready:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",10,42)
    f.start:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-22,10)
    f.free:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-168,10)

    -- Positions for a given size: lists take the extra height.
    local function layout(w,h)
        w,h=math.floor(w),math.floor(h)
        local shift=coach.on and COACH or 0
        local extra=math.max(0,math.floor((h-H0+COACH-shift)/ROW))
        local mobRows,itemRows=LIST+math.ceil(extra/2),LIST+math.floor(extra/2)
        U.at(coach,f,10,34)
        coach:SetWidth(w-20)
        place(secTargets,36+shift)
        U.at(f.addTarget,f,10,56+shift)
        U.at(f.target,f,118,62+shift)
        f.target:SetWidth(w-130)
        U.at(f.modes,f,10,84+shift)
        U.right(f.goal,f,10,84+shift)
        U.right(f.totalLabel,f,90,88+shift)
        U.at(f.modeHelp,f,10,109+shift)
        f.modeHelp:SetWidth(w-20)
        U.at(f.mobs,f,10,140+shift)
        f.mobs:resize(w-20,mobRows)
        local y=140+shift+mobRows*ROW+8
        place(secItems,y)
        U.at(input,f,10,y+20)
        input:SetWidth(w-236)
        U.right(f.addItem,f,10,y+20)
        U.right(f.gather,f,132,y+20)
        U.at(f.itemHelp,f,10,y+46)
        f.itemHelp:SetWidth(w-20)
        U.at(f.items,f,10,y+78)
        f.items:resize(w-20,itemRows)
        y=y+78+itemRows*ROW+4
        U.at(f.suggest,f,10,y+3)
        f.suggest:SetWidth(w-150)
        U.right(f.sugPlan,f,10,y)
        U.right(f.sugGo,f,58,y)
        U.right(f.sugAdd,f,90,y)
        y=y+28
        place(secFinish,y)
        U.at(f.rules,f,10,y+20)
        U.right(f.minLabel,f,10,y+24)
        U.right(f.minutes,f,36,y+20)
        U.right(f.timerLabel,f,86,y+24)
        U.at(f.valueLabel,f,10,y+48)
        U.at(f.value,f,76,y+44)
        U.at(f.valueHelp,f,138,y+48)
        f.valueHelp:SetWidth(w-148-212)
        U.right(f.xp,f,10,y+44)
        U.right(f.xpKind,f,70,y+44)
        U.right(f.xpLabel,f,166,y+48)
        U.at(f.ruleHelp,f,10,y+71)
        f.ruleHelp:SetWidth(w-20)
        f.ready:SetWidth(w-20)
    end
    local w,h=U.size("setup",W0,H0,W0,H0,MAXW,MAXH)
    f:SetSize(w,h)
    U.resizable(f,"setup",W0,H0,MAXW,MAXH,function(nw,nh) coach.size={nw,nh} layout(nw,nh) draw() end)
    H.layoutSetup=function()
        f:SetSize(W0,H0)
        coach.size={W0,H0}
        layout(W0,H0)
    end
    coach.size={w,h}
    layout(w,h)

    local function renderMob(r,m)
        r.name:SetText(m.name..U.paint("dim","  #"..m.id))
        r.goal:SetShown(d.mode=="Individual")
        r.count:SetShown(f.editing and true or false)
        r.name:SetPoint("RIGHT",r,"RIGHT",f.editing and -170 or -100,0)
        U.number(r.goal,m.goal)
        U.number(r.count,m.n)
    end
    local function renderItem(r,g)
        r.icon:SetTexture(H.goalIcon(g))
        r.name:SetText(U.itemName(g.link,g.name))
        r.mode:SetShown(not H.isTypeGoal(g))
        local b=H.bestSource(g)
        local right=f.editing and 250 or 186
        r.src:SetShown(b~=nil)
        r.src.tip=b and {"Add "..b.name,b.name.." drops it most: "..H.perKillText(b.per)
            ..". Adds it as a target with a goal of "..H.group(b.kills).." kills, enough for this goal at that rate."}
        r.src:ClearAllPoints()
        r.src:SetPoint("RIGHT",r,"RIGHT",-right,0)
        r.name:SetPoint("RIGHT",r,"RIGHT",-(right+(b and 48 or 0)),0)
        U.number(r.goal,g.goal)
        r.count:SetShown(f.editing and not g.bags or false)
        r.have:SetShown(f.editing and g.bags or false)
        r.have:SetText(H.group(g.n))
        U.number(r.count,g.n)
        r.mode:refresh()
    end
    local function ready()
        local err=H.validate()
        if err then return err end
        if #d.mobs>0 and d.mode=="Combined" and d.goal<1 then return "Enter a combined goal." end
        if d.mode=="Individual" then
            for _,m in ipairs(d.mobs) do if m.goal<1 then return "Enter a goal for each mob." end end
        end
    end
    draw=function()
        -- Hidden: nothing to draw. Showing the window draws it (OnShow).
        if not f:IsShown() then return end
        local editing=f.editing and d.state~="setup"
        if f.editing and not editing then f.editing=nil end
        f.title:SetText(editing and "Edit Hunt" or "New Hunt")
        f.start:SetText(editing and "Done" or "Start Hunt")
        f.sound:SetShown(not editing)
        f.free:SetShown(not editing)
        f.try:SetShown(not editing)
        f.presets:SetShown(not editing)
        -- The Coach suggests what to start: not while editing, and only when it is on.
        local on=d.settings.coachLine and d.state=="setup"
        if on~=coach.on then coach.on=on layout(coach.size[1],coach.size[2]) end
        coach:SetShown(on)
        if on then coach.draw() end
        f.modes:refresh()
        f.rules:refresh()
        f.goal:SetShown(d.mode=="Combined")
        f.totalLabel:SetShown(d.mode=="Combined")
        U.number(f.goal,d.goal)
        U.number(f.minutes,d.minutes)
        U.number(f.value,d.valueGoal or 0)
        f.valueHelp:SetText((d.valueGoal or 0)>0 and ("g "..(d.settings.netValue and "net" or "est.")) or "g  •  0 = none")
        f.xpKind:refresh()
        U.number(f.xp,d.xpGoal.n)
        f.modeHelp:SetText(MODE_HELP[d.mode] or "")
        f.ruleHelp:SetText((RULE_HELP[d.rule] or "")..U.paint("dim",d.minutes>0 and ("  Timer: "..d.minutes.." active min.") or "  0 min = no timer."))
        f.mobHead[1]:SetShown(d.mode=="Individual")
        f.mobHead[2]:SetShown(editing and true or false)
        f.itemHead[2]:SetShown(editing and true or false)
        f.mobs:set(d.mobs,renderMob,d.mode=="Free" and "Every mob you kill appears here. You can also add targets now."
            or "Target a hostile creature, then click Add Target.")
        f.items:set(d.items,renderItem,"Optional. Add items to collect, such as cloth, ore or herbs.")
        H.drawSuggestion()
        f.sound:SetText(d.settings.sound and "Sound: on" or "Sound: off")
        if editing then
            f.ready:SetText(d.continued and U.paint("warn","Continue Farming: every kill counts, goals are not checked.")
                or U.paint("dim","Changes apply on Enter, when you leave a box, or on Done."))
        else
            local err=ready()
            local unknown=0
            for _,g in ipairs(d.items) do
                local info=H.dropInfo(g)
                if not info.typed and #info.sources==0 and #info.nodes==0 then unknown=unknown+1 end
            end
            f.ready:SetText(err and U.paint("warn",err) or (U.paint("good",d.mode=="Free" and "Ready to start: every kill counts" or "Ready to start")
                ..(unknown>0 and U.paint("dim","  •  no drop data yet for "..unknown.." item"..(unknown==1 and "" or "s")) or "")))
        end
    end
    H.drawSetup=draw
    function H.drawSuggestion()
        local sug
        for i=#d.items,1,-1 do
            local g=d.items[i]
            if not H.isTypeGoal(g) and g.n<g.goal then
                local b=H.bestSource(g)
                if b then sug={id=b.id,name=b.name,per=b.per,kills=b.kills,item=g.id,itemName=g.name} break end
            end
        end
        f.sug=sug
        for _,b in ipairs({f.sugAdd,f.sugGo}) do b:SetShown(sug~=nil) end
        if not sug then
            f.suggest:SetText(#d.items>0 and "" or "Plan finds where any item drops: Journal → Plan, or /hm plan.")
            return
        end
        local a=H.mobAbout(sug.id)
        local pace=H.mobPace(sug.id)
        local where=a.zone and (" ("..a.zone..(a.level and (" "..a.level) or "")..")") or ""
        f.suggest:SetText(U.paint("text",(sug.itemName or "Item")..": ")..sug.name..where.."  "..H.perKillText(sug.per)
            .."  •  ~"..H.shortTime(sug.kills*3600/pace))
        f.sugAdd.tip={"Add "..sug.name,"Adds it as a target with a goal of "..H.group(sug.kills).." kills, enough for this goal at its drop rate."}
    end
    function H.editHunt()
        if d.state=="setup" then f:Show() draw() return end
        f.editing=true
        f:Show()
        draw()
    end
    f:SetScript("OnShow",function() H.recapHide() f:Raise() draw() end)
    f:SetScript("OnHide",function() commit() f.editing=nil picker:Hide() end)
    draw()
end
