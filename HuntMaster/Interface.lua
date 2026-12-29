local _,H=...
local U=H.U
local d,S,track,icon,refresh,last
local BOOK="Interface\\Icons\\INV_Misc_Book_09"
-- Row geometry per density: height, text offset, bar offset, bar height.
local DENSITY={
    Compact={mini={18,1,13,3},full={30,2,26,3},plain=16},
    Comfortable={mini={26,3,18,4},full={36,3,28,4},plain=20},
    Roomy={mini={32,5,23,5},full={42,5,33,5},plain=24},
}
local VIEWS={compact={w=260,rows=6,minW=200},details={w=320,rows=5,minW=280}}
local MAX_W=480
local TOP=48 -- compact rows start below the two header lines and the bar
local offset=0
local XP_RIGHT=100 -- the level time on the compact XP line
local PCT_W=46     -- the level % on the XP line of Details

local function clock(t)
    if not t then return "--:--" end
    t=math.max(0,t)
    return ("%02d:%02d:%02d"):format(math.floor(t/3600),math.floor(t/60)%60,math.floor(t)%60)
end
H.clock=clock
local function say(msg) print("|cffffcc66HuntMaster|r  "..msg) end
H.say=say
local function run(cmd)
    local before=d.history[1]
    local err=H.action(cmd)
    if err then say(err) return end
    if cmd=="start" or cmd=="reset" or cmd=="free" then H.closeBook() end
    if cmd=="discard" and H.redraw then H.redraw() end
    H.setup:Hide()
    d.hidden=nil
    offset=0
    refresh()
    if d.state~="setup" then H.recapHide() return end
    -- A hunt was saved: its recap opens in New Hunt's place.
    if cmd=="stop" and d.history[1]~=before then
        local shown,later=H.recap(d.history[1])
        if later then say("Hunt saved. The recap opens after the fight.") end
        if shown then return end
    end
    H.setup:Show()
end
H.run=run
local function confirm(cmd)
    if d.state=="setup" then return end
    if cmd=="stop" then StaticPopup_Show("HUNTMASTER_STOP",nil,nil,cmd) return end
    StaticPopup_Show("HUNTMASTER_CONFIRM","Save this hunt to history and restart at zero?",nil,cmd)
end
H.confirm=confirm
function H.try()
    local err=H.trialStart()
    if err then say(err) end
end
StaticPopupDialogs.HUNTMASTER_CONFIRM={
    text="%s",button1=YES,button2=NO,timeout=0,whileDead=true,hideOnEscape=true,
    OnAccept=function(_,cmd) run(cmd) end
}
-- Stop: save it, discard it (no history entry), or keep hunting.
StaticPopupDialogs.HUNTMASTER_STOP={
    text="Save this hunt to history and stop?\n\nDiscard ends it without saving.",
    button1=SAVE or "Save",button2=CANCEL or "Cancel",button3="Discard",timeout=0,whileDead=true,hideOnEscape=true,
    OnAccept=function() run("stop") end,
    OnAlt=function() run("discard") say("Hunt discarded. Nothing was saved.") end,
}
function H.addTarget(goal)
    local id=H.id(UnitGUID("target"))
    local name=UnitName("target")
    local attack=UnitCanAttack("player","target")
    if not id or (issecretvalue and (issecretvalue(name) or issecretvalue(attack))) or not attack then
        say("Select an attackable creature first.") return
    end
    local err=H.add(id,name,goal or 10)
    if err then say(err) return end
    H.setup:Show()
    refresh()
end
local function toggle()
    if d.state=="setup" then H.setup:SetShown(not H.setup:IsShown())
    else d.hidden=not d.hidden end
    refresh()
end
H.toggle=toggle
local function switchView()
    d.expanded=not d.expanded
    offset=0
    refresh()
end
local function pause() if d.state=="running" or d.state=="paused" then run(d.state=="running" and "pause" or "resume") end end
local function journal() H.book(d.state=="setup" and "History" or "Current") end
local function edit()
    if d.state=="setup" then H.setup:Show() H.drawSetup() else H.editHunt() end
end

local function counted(m) return m.item or H.mode()=="Individual" end
local function free() return H.mode()=="Free" end
local function byKills(list)
    table.sort(list,function(a,b)
        if a.n~=b.n then return a.n>b.n end
        return tostring(a.name)<tostring(b.name)
    end)
    return list
end
-- Most valuable session items that are not item goals.
local function topLoot(limit,all)
    local s=d.session
    local out={}
    if not s or limit<=0 then return out end
    local v=H.value(s)
    local goal={}
    for _,g in ipairs(d.items) do goal[g.id]=true end
    for key,item in pairs(s.loot) do
        local q=v.lines[key]
        if not goal[item.id] and (all or S.lootJunk or not (q and q.junk)) then
            out[#out+1]={loot=true,key=key,item=item,value=(q and q.net or 0)*item.n,junk=q and q.junk}
        end
    end
    table.sort(out,function(a,b)
        if a.value~=b.value then return a.value>b.value end
        return a.key<b.key
    end)
    for i=#out,limit+1,-1 do out[i]=nil end
    return out
end
-- Compact: fixed top mobs of a Free hunt, then goals (the tracker height sets how many show,
-- the rest scroll), then the most valuable loot. The top lists are sized in Settings.
local function compactList()
    local head,goals,more={},{},0
    if free() then
        local mobs={}
        for _,m in ipairs(d.mobs) do mobs[#mobs+1]=m end
        byKills(mobs)
        for i,m in ipairs(mobs) do if i<=S.topMobs then head[#head+1]=m end end
        more=math.max(0,#mobs-S.topMobs)
    else for _,m in ipairs(d.mobs) do goals[#goals+1]=m end end
    if S.showItems then for _,g in ipairs(d.items) do goals[#goals+1]=g end end
    for _,t in ipairs(H.extraGoals()) do goals[#goals+1]=t end
    return {head=head,goals=goals,tail=topLoot(S.topLoot),more=more}
end
-- Details has two tabs. Mobs: every mob, then kills of mobs that are not goals.
-- Items: item goals, then all other loot by value.
local function mobList()
    local list={}
    for _,m in ipairs(d.mobs) do list[#list+1]=m end
    if free() then byKills(list) end
    if d.session then
        for _,k in ipairs(H.kills(d.session)) do
            if not H.find(k.id) and k.n>0 then list[#list+1]={other=true,k=k} end
        end
    end
    return list
end
local function itemList()
    local list={}
    for _,t in ipairs(H.extraGoals()) do list[#list+1]=t end
    if S.showItems then for _,g in ipairs(d.items) do list[#list+1]=g end end
    for _,x in ipairs(topLoot(math.huge,true)) do list[#list+1]=x end
    return list
end
-- The tab picked for this hunt; until then Mobs, or Items for a hunt with item goals and no mobs.
function H.detailTab()
    local id=d.session and d.session.id
    if d.tab and d.tab.hunt==id then return d.tab.name end
    return (#d.mobs==0 and (#d.items>0 or (d.valueGoal or 0)>0 or d.xpGoal.n>0)) and "Items" or "Mobs"
end
local function setTab(name)
    d.tab={name=name,hunt=d.session and d.session.id}
    offset=0
    refresh()
end
local function fullList()
    return H.detailTab()=="Items" and itemList() or mobList()
end
local function summary(s)
    if s.goal>0 then
        return ("%d left  •  %d%%"):format(s.goal-s.progress,math.floor(100*s.progress/s.goal))
    end
    local got,want=0,0
    for _,g in ipairs(d.items) do got,want=got+math.min(g.n,g.goal),want+g.goal end
    local items=want>0 and ("%d items left  •  %d%%"):format(want-got,math.floor(100*got/want))
    if free() then
        local kills=d.session and H.allKills(d.session) or s.total
        local text=("%s kill%s  •  %d mob%s"):format(H.group(kills),kills==1 and "" or "s",#d.mobs,#d.mobs==1 and "" or "s")
        return items and (text.."  •  "..items) or text
    end
    if #d.mobs>0 then return s.total.." kills" end
    if items then return items end
    local t=H.valueTarget()
    if t then return ("%dg of %dg  •  %d%%"):format(math.min(t.n,t.goal),t.goal,math.floor(100*math.min(t.n,t.goal)/t.goal)) end
    t=H.xpTarget()
    if t then
        local have,goal=H.xpGoalText(t)
        return (t.kind=="XP" and "%s of %s XP" or "Level %s  •  goal %s"):format(have,goal)
    end
    return d.deadline and "Timed hunt" or "HuntMaster"
end
local function overall(s)
    if s.goal>0 then return s.progress/s.goal end
    local got,want=0,0
    for _,g in ipairs(d.items) do got,want=got+math.min(g.n,g.goal),want+g.goal end
    if want>0 then return got/want end
end
local function short(t)
    if not t then return "--" end
    if t>=3600 then return ("%dh %02dm"):format(math.floor(t/3600),math.floor(t/60)%60) end
    return math.max(1,math.floor(t/60)).."m"
end
H.shortTime=short
-- Big counts in little space: 950, 9,500, 12.4k, 125k.
local function num(n)
    n=math.floor((n or 0)+.5)
    if n>=100000 then return math.floor(n/1000).."k" end
    if n>=10000 then return (("%.1f"):format(n/1000):gsub("%.0$","")).."k" end
    return H.group(n)
end
H.num=num
local function perHour(x,secs) return secs>0 and x*3600/secs or 0 end
local function valueTip(t)
    return function(tip)
        local s=d.session
        local net=S.netValue
        tip:SetText("Value goal",1,.84,.3)
        tip:AddDoubleLine(net and "Net value" or "Estimated value",H.coins(H.shownValue(s)).."  /  "..H.group(t.goal).."g",.8,.8,.8,1,.84,.3)
        local eta=t.n<t.goal and H.valueEta(t)
        if eta then tip:AddDoubleLine("Reached in",short(eta),.8,.8,.8,1,1,1) end
        tip:AddLine(net and "Counts the estimate plus quest gold, minus spending (Settings → Hunting)."
            or "Counts coins plus items at what they sell for, the same as \"est.\" below.",.56,.6,.66,true)
    end
end
local function xpGoalTip(t)
    return function(tip)
        tip:SetText(t.label,U.C.xp[1],U.C.xp[2],U.C.xp[3])
        local have,goal=H.xpGoalText(t)
        tip:AddDoubleLine(t.kind=="XP" and "XP this hunt" or "Level",have.."  /  "..goal,.8,.8,.8,1,1,1)
        local eta=t.n<t.goal and H.xpEta(t)
        if eta then tip:AddDoubleLine("Reached in",short(eta),.8,.8,.8,1,1,1)
        elseif t.kind=="Level" and t.want>(H.xpLevel() or 0)+1 then
            tip:AddLine("No time yet: the game only tells how much XP the level you are in needs.",.56,.6,.66,true)
        end
    end
end
local function goalTip(m)
    if m.xp and m.item then return xpGoalTip(m) end
    if m.worth then return valueTip(m) end
    return function(tip)
        tip:SetText(m.item and U.itemName(m.link,m.name) or m.name)
        local secs=H.activeSecs()
        if m.item then
            tip:AddDoubleLine(m.nodes and "Gathered this hunt" or m.bags and "In bags" or "Looted this hunt",H.group(m.n).." / "..H.group(m.goal),.8,.8,.8,1,1,1)
            H.dropTip(tip,m,true)
            tip:AddLine(" ")
        else
            tip:AddDoubleLine("Kills",H.group(m.n)..(counted(m) and (" / "..H.group(m.goal)) or ""),.8,.8,.8,1,1,1)
            if H.last[m.id] then tip:AddDoubleLine("Last kill",H.ago(GetTime()-H.last[m.id]),.8,.8,.8,1,1,1) end
            local k=d.session and d.session.ledger and d.session.ledger[m.id]
            if k then
                if k.xp>0 then tip:AddDoubleLine("XP from kills",H.group(k.xp),.8,.8,.8,1,1,1) end
                H.xpMobTip(tip,m.id,k)
                if k.looted>0 then
                    local value=H.mobValue(k,H.value(d.session))
                    tip:AddDoubleLine("Loot value",H.short(value)..(k.n>0 and ("  ("..H.short(value/k.n).." each)") or ""),.8,.8,.8,1,.84,.3)
                end
            end
            tip:AddDoubleLine("NPC ID",m.id,.56,.6,.66,.56,.6,.66)
        end
        if secs>0 then
            tip:AddDoubleLine("Per hour",("%.0f"):format(perHour(m.n,secs)),.8,.8,.8,1,1,1)
            if counted(m) and not m.item and m.n<m.goal and m.n>0 then
                tip:AddDoubleLine("Goal in",short((m.goal-m.n)*secs/m.n),.8,.8,.8,1,1,1)
            end
        end
        if d.state~="setup" and not (m.item and m.bags) then tip:AddLine("Right-click to type a count.",.56,.6,.66) end
    end
end
-- Stat tile hovers: the totals and parts behind each per-hour number.
local function line(tip,label,value,c)
    c=U.C[c or "text"]
    tip:AddDoubleLine(label,value,.8,.8,.8,c[1],c[2],c[3])
end
local function killsTip()
    local s=d.session
    if not s then return end
    local st=H.stats()
    return function(tip)
        local all=H.allKills(s)
        tip:SetText("Kills",1,1,1)
        line(tip,"This hunt",H.group(all))
        if d.elapsed>=60 then line(tip,"Per active hour",num(perHour(all,H.activeSecs()))) end
        if H.paceReady() then line(tip,"Last 15 minutes",num(H.pace("kills") or 0).."/h") end
        if st.goal>0 then
            line(tip,"Goal",H.group(st.progress).." / "..H.group(st.goal))
            if st.eta then line(tip,"Goal in",short(st.eta)) end
        end
        local top=H.kills(s)[1]
        if top then line(tip,"Most killed",top.name.."  x"..H.group(top.n),"dim") end
        if (s.hidden or 0)>0 then line(tip,"Kills the game hid",H.group(s.hidden).."  (in dungeons, counted per run)","dim") end
        line(tip,"Active time",clock(d.elapsed),"dim")
    end
end
local function earnTip()
    local s=d.session
    if not s then return end
    return function(tip)
        local v=H.value(s)
        local secs=H.activeSecs(s)
        tip:SetText("Estimated value",1,.84,.3)
        line(tip,"This hunt",H.coins(v.total),"gold")
        if secs>=60 then line(tip,"Per active hour",H.coins(perHour(v.total,secs)),"gold") end
        local move=H.moveHint()
        if move then line(tip,"Better spot",move.name.."  "..select(2,H.moveText()),"gold") end
        if S.netValue then tip:AddLine("The line shows net: this estimate plus quest gold, minus spending.",.56,.6,.66,true) end
        if H.paceReady() then line(tip,"Last 15 minutes",H.short(H.valuePace() or 0).."/h","gold") end
        tip:AddLine(" ")
        line(tip,"Coins looted",H.coins(s.coins))
        line(tip,"Items",H.coins(v.total-s.coins))
        if v.auction>0 then line(tip,"   at auction price",H.coins(v.auction),"dim") end
        if v.vendor>0 then line(tip,"   at vendor price",H.coins(v.vendor),"dim") end
        if v.junk>0 then line(tip,"   gray items (junk)",H.coins(v.junk),"dim") end
        -- Where it came from: mobs (coins and drops), gathering, and the rest.
        local mobs=0
        for _,k in pairs(s.ledger or {}) do mobs=mobs+H.mobValue(k,v) end
        local gathering=H.gatherStats(s,v).value
        tip:AddLine(" ")
        line(tip,"From mobs",H.coins(mobs))
        if gathering>0 then line(tip,"From gathering",H.coins(gathering)) end
        line(tip,"Other (chests, quests)",H.coins(math.max(0,v.total-mobs-gathering)),"dim")
        -- Spending and quest gold: what the hunt cost and what it really made.
        local spent,quest=H.spentTotal(s),s.quest or 0
        if spent>0 or quest>0 then
            tip:AddLine(" ")
            if quest>0 then line(tip,"Quest gold",H.coins(quest)) end
            if spent>0 then
                line(tip,"Spent",H.coins(spent),"bad")
                for _,k in ipairs(H.SPENT) do
                    local n=s.spent[k[1]] or 0
                    if n>0 then line(tip,"   "..k[2]:lower(),H.coins(n),"dim") end
                end
            end
            local net=H.net(s,v)
            line(tip,"Net",(net<0 and "-" or "")..H.coins(math.abs(net)),net<0 and "bad" or "gold")
            if secs>=60 then line(tip,"Net per active hour",(net<0 and "-" or "")..H.coins(math.abs(perHour(net,secs))),"gold") end
        end
        if v.loading>0 then tip:AddLine("Some item prices are still loading.",1,.62,.26,true) end
        if s.partial then tip:AddLine("Partial: carried over from an older version.",1,.62,.26,true) end
        local sv=H.savings()
        if sv then
            tip:AddLine(" ")
            line(tip,sv.name,H.short(sv.have).." / "..H.short(sv.goal)
                ..(sv.left<=0 and "  •  reached" or sv.hours and ("  •  ~"..H.shortTime(sv.hours*3600).." of hunting") or ""),"gold")
        end
        tip:AddLine("Items count at what they sell for. Journal → Current hunt lists every item.",.56,.6,.66,true)
    end
end
-- Details: spending and quest gold, only once there is some.
local function spentLine()
    local s=d.session
    if not s then return end
    local spent,quest=H.spentTotal(s),s.quest or 0
    if spent<=0 and quest<=0 then return end
    local v=H.value(s)
    local parts={}
    if spent>0 then parts[#parts+1]="spent "..H.short(spent) end
    if quest>0 then parts[#parts+1]="quest "..H.short(quest) end
    if S.netValue then parts[#parts+1]="est. "..H.short(v.total)
    else
        local net=H.net(s,v)
        local secs=H.activeSecs(s)
        parts[#parts+1]="net "..(net<0 and "-" or "")..H.short(math.abs(net))
        if d.elapsed>=60 then parts[#parts+1]=(net<0 and "-" or "")..H.short(math.abs(perHour(net,secs))).."/h" end
    end
    return table.concat(parts,"  •  ")
end
local function gatherTip() if d.session then return H.gatherTip end end
local function runTip() if H.currentRun(d.session) then return H.runTip end end
local function chaseTip() if H.lastTry then return H.chaseTip end end
local TILES={"kills","gather","run","chase","xp","earned"}
local TIPS={kills=killsTip,gather=gatherTip,run=runTip,chase=chaseTip,earned=earnTip}
local function lootTip(x)
    return function(tip)
        if x.item.link then tip:SetHyperlink(x.item.link) tip:AddLine(" ") else tip:SetText(tostring(x.item.id)) end
        tip:AddDoubleLine("Looted this hunt",H.group(x.item.n),.8,.8,.8,1,1,1)
        tip:AddDoubleLine("Value",H.coins(x.value),.8,.8,.8,1,1,1)
        if d.elapsed>0 then tip:AddDoubleLine("Per hour",H.short(perHour(x.value,H.activeSecs())),.8,.8,.8,1,1,1) end
    end
end
local function otherTip(k)
    return function(tip)
        tip:SetText(k.name)
        tip:AddDoubleLine("Kills",H.group(k.n),.8,.8,.8,1,1,1)
        if k.xp>0 then tip:AddDoubleLine("XP from kills",H.group(k.xp),.8,.8,.8,1,1,1) end
        H.xpMobTip(tip,k.id,k)
        tip:AddDoubleLine("Loot value",H.short(H.mobValue(k,H.value(d.session))),.8,.8,.8,1,.84,.3)
        tip:AddLine("Not a goal of this hunt. Counted in the kill ledger.",.56,.6,.66,true)
        tip:AddDoubleLine("NPC ID",k.id,.56,.6,.66,.56,.6,.66)
    end
end
-- Prompt for an exact count (corrections without many +/- clicks).
StaticPopupDialogs.HUNTMASTER_COUNT={
    text="%s",button1=ACCEPT or "Accept",button2=CANCEL or "Cancel",hasEditBox=1,maxLetters=6,
    timeout=0,whileDead=true,hideOnEscape=true,
    OnShow=function(self,x)
        local e=self.editBox or self.EditBox or (self.GetEditBox and self:GetEditBox())
        if e and x then e:SetText(tostring(x.n)) e:HighlightText() end
    end,
    OnAccept=function(self,x)
        local e=self.editBox or self.EditBox or (self.GetEditBox and self:GetEditBox())
        if e and x then H.setCount(x,tonumber(e:GetText())) refresh() end
    end,
    EditBoxOnEnterPressed=function(self)
        local p=self:GetParent()
        local b=p.button1 or (p.GetButton1 and p:GetButton1()) or (p.ButtonContainer and p.ButtonContainer.Button1)
        if b then b:Click() end
    end,
    EditBoxOnEscapePressed=function(self) self:GetParent():Hide() end,
}
local function askCount(m)
    if d.state=="setup" or (m.item and m.bags) or m.worth or m.xp then return end
    StaticPopup_Show("HUNTMASTER_COUNT","Set the count for "..(m.name or "this goal")..":",nil,m)
end

local function view() return (d.state=="complete" or d.state=="timeout" or d.expanded) and "details" or "compact" end
local function size(v)
    local def,saved=VIEWS[v],d.layout[v] or {}
    return math.max(def.minW,math.min(MAX_W,saved.w or def.w)),math.max(1,math.min(30,saved.rows or def.rows))
end
local function startDrag()
    if not S.lock then track:StartMoving() end
end
local function stopDrag()
    track:StopMovingOrSizing()
    d.x,d.y=track:GetLeft(),track:GetTop()-UIParent:GetHeight()
    track:ClearAllPoints()
    track:SetPoint("TOPLEFT",UIParent,"TOPLEFT",d.x,d.y)
end
local function wheel(_,delta) offset=offset-delta refresh() end
-- Rows forward drags and the mouse wheel to the tracker.
local function rowFrame(parent)
    local r=CreateFrame("Button",nil,parent)
    r:RegisterForDrag("LeftButton")
    r:RegisterForClicks("RightButtonUp")
    r:SetScript("OnDragStart",startDrag)
    r:SetScript("OnDragStop",stopDrag)
    r:EnableMouseWheel(true)
    r:SetScript("OnMouseWheel",wheel)
    r:SetScript("OnEnter",function(self)
        if self.mob then U.tooltip(self,goalTip(self.mob))
        elseif self.loot then U.tooltip(self,lootTip(self.loot))
        elseif self.other then U.tooltip(self,otherTip(self.other))
        elseif self.xpPanel then H.xpPanelShow(self)
        elseif self.tip then U.tooltip(self,self.tip()) end
    end)
    r:SetScript("OnLeave",function(self) if self.xpPanel then H.xpPanelHide() else U.leave() end end)
    r:SetScript("OnClick",function(self,button) if button=="RightButton" and self.mob then askCount(self.mob) end end)
    r.flash=r:CreateTexture(nil,"BACKGROUND")
    r.flash:SetAllPoints()
    r.flash:SetColorTexture(1,1,1,1)
    r.flash:SetAlpha(0)
    r.sep=r:CreateTexture(nil,"BORDER")
    r.sep:SetColorTexture(1,1,1,.06)
    r.sep:SetHeight(1)
    r.sep:SetPoint("BOTTOMLEFT",r,"BOTTOMLEFT",0,0)
    r.sep:SetPoint("BOTTOMRIGHT",r,"BOTTOMRIGHT",0,0)
    r.icon=r:CreateTexture(nil,"ARTWORK")
    r.icon:SetSize(14,14)
    r.icon:SetTexCoord(.08,.92,.08,.92)
    r.icon:Hide()
    return r
end
local function miniRow(i)
    local mini=track.mini
    if mini.rows[i] then return mini.rows[i] end
    local r=rowFrame(mini)
    r.name=U.text(r,"small","text")
    r.count=U.text(r,"small","text","RIGHT",110)
    r.bar=U.bar(r,100,4)
    mini.rows[i]=r
    return r
end
local function fullRow(i)
    if track.rows[i] then return track.rows[i] end
    local r=rowFrame(track.full)
    r.name=U.text(r,"small","text")
    r.info=U.text(r,"small","dim")
    r.bar=U.bar(r,100,3)
    r.minus=U.button(r,20,18,"-",function() H.adjust(r.mob,-1) refresh() end,"Correction: one less")
    r.plus=U.button(r,20,18,"+",function() H.adjust(r.mob,1) refresh() end,"Correction: one more")
    r.minus:SetPoint("RIGHT",r,"RIGHT",-24,0)
    r.plus:SetPoint("RIGHT",r,"RIGHT",0,0)
    track.rows[i]=r
    return r
end

-- Stat lines, as in 2.2: kills/h with the ETA, XP/h with the level time, the estimate with
-- its value per hour. Hover a line for the totals and parts behind it.
local function makeLines(parent,width)
    local t={}
    for _,k in ipairs(TILES) do
        local gold=k=="earned"
        local x={left=U.text(parent,"small",gold and "gold" or "dim"),right=U.text(parent,"small",gold and "gold" or "text","RIGHT",width)}
        x.hit=rowFrame(parent)
        x.hit.sep:Hide()
        x.hit.tip=TIPS[k]
        x.hit.xpPanel=k=="xp"
        t[k]=x
    end
    t.xp.bar=H.makeXPBar(parent,3)
    -- The line can go while its panel is open: the hunt ends, or the view changes.
    t.xp.hit:SetScript("OnHide",function(self) H.xpPanelHide(self) end)
    return t
end
local function placeLine(x,parent,y,W,rightW)
    U.at(x.left,parent,8,y)
    x.left:SetWidth(W-16-rightW)
    U.right(x.right,parent,8,y)
    x.hit:ClearAllPoints()
    x.hit:SetPoint("TOPLEFT",parent,"TOPLEFT",4,-y+2)
    x.hit:SetSize(W-8,15)
end
-- The last line of the tracker, on its own strip, because it is the one line to act on: a
-- better spot of yours (click: waypoint, right-click: hide it for this hunt) or a spot trial.
local MOVE_H=19
local function makeMove(parent)
    -- The text belongs to the strip, so the tint stays behind it.
    local x={hit=rowFrame(parent)}
    x.left=U.at(U.text(x.hit,"small","accent"),x.hit,7,3)
    x.right=U.right(U.text(x.hit,"small","gold","RIGHT",116),x.hit,6,3)
    x.hit.sep:Hide()
    x.hit:RegisterForClicks("LeftButtonUp","RightButtonUp")
    x.hit.tip=function() return H.stripTip() end
    x.hit:SetScript("OnClick",function(_,button) U.leave() H.stripClick(button,x.hit) end)
    -- A spot trial that says stay: a check mark in front.
    x.check=x.hit:CreateTexture(nil,"ARTWORK")
    x.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    x.check:SetSize(12,12)
    x.check:SetPoint("LEFT",x.hit,"LEFT",6,0)
    x.check:Hide()
    local strip=x.hit:CreateTexture(nil,"BACKGROUND")
    strip:SetAllPoints()
    local edge=x.hit:CreateTexture(nil,"BORDER")
    edge:SetPoint("TOPLEFT",x.hit,"TOPLEFT",0,0)
    edge:SetPoint("BOTTOMLEFT",x.hit,"BOTTOMLEFT",0,0)
    edge:SetWidth(2)
    -- Amber for a better spot, green for stay, gray while a trial runs.
    local c
    local function tint(a) strip:SetColorTexture(c[1],c[2],c[3],a) end
    function x.paint(name,check)
        if x.color==name and x.checked==check then return end
        x.color,x.checked,c=name,check,U.C[name]
        tint(.08)
        edge:SetColorTexture(c[1],c[2],c[3],.9)
        U.color(x.left,name=="dim" and "text" or name)
        x.check:SetShown(check and true or false)
        U.at(x.left,x.hit,check and 21 or 7,3)
    end
    x.paint("accent")
    x.hit:HookScript("OnEnter",function() tint(.18) end)
    x.hit:HookScript("OnLeave",function() tint(.08) end)
    return x
end
local function placeMove(x,parent,y,W)
    x.left:SetWidth(W-8-13-120-(x.checked and 14 or 0))
    U.at(x.hit,parent,4,y)
    x.hit:SetSize(W-8,MOVE_H-2)
end
local function showLine(x,on)
    x.left:SetShown(on) x.right:SetShown(on) x.hit:SetShown(on)
    if x.bar then x.bar:SetShown(on and S.xpBar) end
end
-- The thin bar under the XP line takes 6 pixels; returns them.
local function placeBar(x,parent,left,y,w)
    if not S.xpBar then return 0 end
    U.at(x.bar,parent,left,y)
    x.barW=w
    return 6
end
local function buildTracker()
    track=CreateFrame("Frame","HuntMasterTracker",UIParent,"BackdropTemplate")
    track:SetClampedToScreen(true)
    track:SetPoint("TOPLEFT",UIParent,"TOPLEFT",d.x or 18,d.y or -105)
    track:SetMovable(true)
    track:EnableMouse(true)
    track:RegisterForDrag("LeftButton")
    track:SetScript("OnDragStart",startDrag)
    track:SetScript("OnDragStop",stopDrag)
    track:EnableMouseWheel(true)
    track:SetScript("OnMouseWheel",wheel)
    track:Hide()
    local tint=track:CreateTexture(nil,"BACKGROUND")
    tint:SetPoint("TOPLEFT",track,"TOPLEFT",1,-1)
    tint:SetPoint("TOPRIGHT",track,"TOPRIGHT",-1,-1)
    tint:SetHeight(22)
    tint:SetColorTexture(1,.76,.3,.06)

    -- Compact view: state and time, then progress, rows and up to three lines.
    local mini=CreateFrame("Frame",nil,track)
    mini:SetAllPoints()
    track.mini=mini
    mini.rows={}
    mini.head=U.at(U.text(mini,"title","accent"),mini,8,6)
    mini.journal=U.right(U.icon(mini,16,BOOK,journal,{"Journal","Items, mobs, prices, history, records and settings."}),mini,5,4)
    mini.detail=U.right(U.button(mini,18,16,"+",switchView,{"Details","Every mob, corrections, statistics and session controls."}),mini,24,4)
    mini.edit=U.right(U.button(mini,30,16,"Edit",edit,{"Edit hunt","Add or remove mobs and items, change goals, counts, mode, rule and timer."}),mini,45,4)
    mini.pause=U.right(U.button(mini,48,16,"Pause",pause,{"Pause or resume","Paused time and gains are not counted."}),mini,78,4)
    mini.sub=U.at(U.text(mini,"small","text"),mini,8,24)
    mini.clock=U.right(U.text(mini,"small","dim","RIGHT",90),mini,8,24)
    -- Bags or durability that need attention: a small marker left of the clock.
    mini.supply=U.right(U.text(mini,"small","warn","RIGHT",80),mini,62,24)
    mini.supplyHit=rowFrame(mini)
    mini.supplyHit.sep:Hide()
    mini.supplyHit.tip=function() return H.supplyTip end
    mini.supplyHit:SetSize(80,14)
    mini.supplyHit:SetPoint("TOPRIGHT",mini,"TOPRIGHT",-62,-23)
    mini.fill=U.at(U.bar(mini,100,4),mini,8,40)
    mini.overflow=U.text(mini,"small","dim","RIGHT")
    mini.stats=makeLines(mini,130)
    mini.lines={mini.stats.kills,mini.stats.xp,mini.stats.earned}
    mini.chart=H.makeChart(rowFrame(mini))
    mini.chart.hit.sep:Hide()
    mini.move=makeMove(mini)
    mini.footer,mini.timer=mini.stats.kills.left,mini.stats.kills.right
    mini.gold,mini.rate=mini.stats.earned.left,mini.stats.earned.right

    -- Details view
    local full=CreateFrame("Frame",nil,track)
    full:SetAllPoints()
    track.full=full
    track.rows={}
    track.title=U.at(U.text(full,"title","accent"),full,10,7)
    track.journal=U.right(U.icon(full,16,BOOK,journal,{"Journal","Items, mobs, prices, history, records and settings."}),full,6,5)
    track.fold=U.right(U.button(full,18,16,"-",switchView,"Compact view"),full,25,5)
    track.edit=U.right(U.button(full,34,16,"Edit",edit,{"Edit hunt","Add or remove mobs and items, change goals, counts, mode, rule and timer."}),full,46,5)
    track.pause=U.right(U.button(full,50,16,"Pause",pause,{"Pause or resume","Paused time and gains are not counted."}),full,84,5)
    track.note=U.at(U.text(full,"small","dim"),full,10,26)
    track.progress=U.at(U.text(full,"small","text"),full,10,43)
    track.bar=U.at(U.bar(full,100,4),full,10,59)
    track.tabs=U.segment(full,70,18,{"Mobs","Items"},H.detailTab,setTab,
        {Mobs={"Mobs","Goal mobs and every other mob you killed."},Items={"Items","Item goals and everything you looted, most valuable first."}})
    track.empty=U.text(full,"small","dim")
    track.overflow=U.text(full,"small","dim","RIGHT")
    track.time=U.text(full,"small","text")
    track.supply=U.text(full,"small","warn")
    track.supplyHit=rowFrame(full)
    track.supplyHit.sep:Hide()
    track.supplyHit.tip=function() return H.supplyTip end
    track.eta=U.text(full,"small","text","RIGHT",150)
    track.spent=U.text(full,"small","dim")
    track.spentHit=rowFrame(full)
    track.spentHit.sep:Hide()
    track.spentHit.tip=earnTip
    track.stats=makeLines(full,150)
    track.rate,track.xp=track.stats.kills.left,track.stats.xp.left
    track.earn,track.coins=track.stats.earned.left,track.stats.earned.right
    U.color(track.coins,"dim")
    U.color(track.stats.xp.right,"xp")
    U.color(track.stats.gather.right,"dim")
    track.chart=H.makeChart(rowFrame(full))
    track.chart.hit.sep:Hide()
    track.move=makeMove(full)
    track.reset=U.button(full,90,22,"Reset",function() confirm("reset") end,{"Reset","Save this hunt and restart the same goals at zero."})
    track.try=U.button(full,60,22,"Try",function() if H.trialOn() then H.trialStop() else H.try() end end)
    track.stop=U.button(full,90,22,"Stop",function() confirm("stop") end,{"Stop","Save this hunt to history and end it."},"danger")
    track.finish=U.button(full,70,22,"Finish",function() run("stop") end,{"Finish","Save this hunt to history once."},"primary")
    track.more=U.button(full,116,22,"Continue Farming",function() run("continue") end)
    track.again=U.button(full,86,22,"Hunt Again",function() run(d.state=="timeout" and "extend" or "reset") end)

    -- Width and visible rows are saved separately for each view.
    U.resizable(track,"tracker",200,60,MAX_W,900,function(w,h)
        local rows=math.max(1,math.min(30,math.floor((h-(track.chrome or 80)-(track.ov or 0))/(track.rowH or 26)+.5)))
        d.layout[view()]={w=math.floor(w),rows=rows}
        d.layout.tracker=nil
        refresh()
    end)
    track.grip:SetSize(10,10)
end

-- Item goals: the drop-rate ETA beside the count (compact) or kills and time left (Details).
local function itemCount(r,x)
    if x.xp then
        local have,goal=H.xpGoalText(x)
        local eta=x.n<x.goal and H.xpEta(x)
        r.count:SetText((eta and U.paint("dim",short(eta).."   ") or "")..(x.n>=x.goal and U.paint("good",have) or have)..U.paint("dim"," / "..goal))
        return
    end
    if x.worth then
        local eta=x.n<x.goal and H.valueEta(x)
        r.count:SetText((eta and U.paint("dim",short(eta).."   ") or "")..(x.n>=x.goal and U.paint("good",H.group(x.n).."g") or (H.group(x.n).."g"))
            ..U.paint("dim"," / "..H.group(x.goal).."g"))
        return
    end
    local eta=S.itemEta and H.dropEta(x)
    local done=x.n>=x.goal
    r.count:SetText((eta and U.paint("dim",eta.."   ") or "")..(done and U.paint("good",H.group(x.n)) or H.group(x.n))..U.paint("dim"," / "..H.group(x.goal)))
end
local function goalInfo(x)
    local n=math.min(x.goal,x.n)
    if x.xp then
        local have,goal=H.xpGoalText(x)
        local eta=n<x.goal and H.xpEta(x)
        return ("%s / %s  •  %d%%%s"):format(have,goal,math.floor(100*n/x.goal),
            n>=x.goal and "  •  reached" or eta and ("  •  in "..short(eta)) or "")
    end
    if x.worth then
        local eta=n<x.goal and H.valueEta(x)
        return ("%sg / %sg  •  %d%%  •  %s"):format(H.group(n),H.group(x.goal),math.floor(100*n/x.goal),
            n>=x.goal and "reached" or eta and ("in "..short(eta)) or ((x.goal-n).."g left"))
    end
    local tail=x.n>n and ("+"..(x.n-n).." extra") or (x.item and S.itemEta and H.dropLeft(x)) or ((x.goal-n).." left")
    return ("%s / %s  •  %d%%  •  %s"):format(H.group(n),H.group(x.goal),math.floor(100*n/x.goal),tail)
end
-- A mob without its own goal: kills, rate and share of all kills; updated every second.
local function countInfo(x)
    local all=d.session and H.allKills(d.session) or 0
    local share=all>0 and x.n<all and ("  •  %d%%"):format(math.floor(100*x.n/all+.5)) or ""
    local per=d.elapsed>=60 and ("  •  %.0f/h"):format(perHour(x.n,H.activeSecs())) or ""
    return H.group(x.n).." kills"..per..share
end
-- A mob's line, with its XP per kill when there is room.
local function mobInfo(r,text,id,tail)
    local each=H.xpEach(d.session and d.session.ledger and d.session.ledger[id])
    text=text..(tail or "")
    if not each then r.info:SetText(text) return end
    H.fitText(r.info,(track.fullW or 320)-64,text.."  •  "..H.group(math.floor(each+.5)).." XP",text)
end
-- Live numbers, updated every second, also while paused.
local STATES={running="Hunting",complete="Complete",timeout="Time is up"}
local function stateText()
    if d.state=="paused" then return "Paused"..(d.auto and (": "..d.auto) or "") end
    return STATES[d.state] or "HuntMaster"
end
function H.timer()
    if not d or not d.session or d.state=="setup" then return end
    local s=H.stats()
    local session=d.session
    local value=H.value(session)
    local secs=H.activeSecs(session)
    -- Rates need a minute of active time; before that one kill or coin reads as a huge rate.
    local early=d.elapsed<60
    local xpRate,levelIn=H.xpInfo()
    -- "Now" covers the last 15 active minutes; until then it would repeat the average.
    local killsNow,xpNow,valueNow
    if H.paceReady() then killsNow,xpNow,valueNow=H.pace("kills"),H.pace("xp"),H.valuePace() end
    local kills=free() and H.allKills(session) or s.total
    local left=d.deadline and ("Left "..clock(d.deadline-d.elapsed))
    local hunt=d.state=="running" and H.huntEta()
    local eta=left or (hunt and ("ETA "..clock(hunt))) or nil
    local whole=function(n) return H.group(math.floor(n+.5)) end
    local killRate=early and "-" or whole(perHour(kills,secs))
    local xpPer=early and "-" or H.group(math.floor(xpRate))
    local shown=H.shownValue(session,value)
    local hourly=(early and "-" or ((shown<0 and "-" or "")..H.short(math.abs(perHour(shown,secs))))).."/h"
    local est=(value.loading>0 and "pricing…  " or "")..(session.partial and "Partial  " or "")
        ..(shown<0 and "-" or "")..H.short(math.abs(shown))..(S.netValue and " net" or " est.")
    local mini=track.mini
    mini.head:SetText(stateText())
    mini.clock:SetText(clock(d.elapsed))
    mini.sub:SetText(summary(s))
    local supply=H.supply()
    local marker=H.supplyMarker(supply)
    mini.supply:SetText(marker or "")
    mini.supply:SetShown(marker~=nil)
    mini.supplyHit:SetShown(marker~=nil and mini:IsShown())
    mini.sub:SetWidth((track.miniW or 260)-(marker and 150 or 90))
    local supplyLine=H.supplyLine(supply)
    track.supply:SetText(supplyLine or "")
    if (supplyLine~=nil)~=(track.supplyOn or false) and track.full:IsShown() then H.dirty=H.dirty or GetTime() end
    -- Compact: rates on the left; the ETA or time left and the level time on the right.
    mini.footer:SetText(killRate.." kills/h")
    mini.timer:SetText(eta or "")
    U.color(mini.timer,left and "warn" or "text")
    local level=H.xpState()
    local pct=level and S.xpPercent and H.xpPct(level.pct)
    local perHourText=xpPer.." XP/h"
    if pct then H.fitText(mini.stats.xp.left,(track.miniW or 260)-16-XP_RIGHT,perHourText..U.paint("dim","  •  ")..U.paint("xp",pct),perHourText)
    else mini.stats.xp.left:SetText(perHourText) end
    mini.lines[2].right:SetText(levelIn and ("Level in "..short(levelIn)) or "")
    mini.gold:SetText(est)
    mini.rate:SetText(hourly)
    -- Details: one line each with totals, rates and the last 15 minutes.
    track.time:SetText("Active  "..clock(d.elapsed))
    track.eta:SetText(eta or "")
    U.color(track.eta,left and "warn" or "text")
    if s.goal>0 then
        track.progress:SetText(("%d / %d kills  •  %d%%  •  %d left"):format(s.progress,s.goal,math.floor(100*s.progress/s.goal),s.goal-s.progress))
    else track.progress:SetText(summary(s)) end
    track.rate:SetText(("%s kills  •  %s/h%s%s"):format(H.group(kills),killRate,
        killsNow and ("  •  now %.0f/h"):format(killsNow) or "",
        s.goal>0 and s.total>s.progress and ("  •  "..(s.total-s.progress).." extra") or ""))
    local gained,ends=H.group(session.xp).." XP  •  ",levelIn and ("  •  level in "..short(levelIn)) or ""
    H.fitText(track.xp,(track.fullW or 320)-20-(pct and PCT_W or 0),
        gained..xpPer.." XP/h"..(xpNow and ("  •  now "..H.group(math.floor(xpNow)).."/h") or "")..ends,
        gained..xpPer.." XP/h"..ends,gained..xpPer.."/h"..ends)
    track.stats.xp.right:SetText(pct or "")
    for _,x in ipairs({mini.stats.xp,track.stats.xp}) do if S.xpBar and x.barW then H.drawXPBar(x.bar,level,x.barW) end end
    H.xpPanelUpdate()
    track.earn:SetText(est.."  •  "..hourly..(valueNow and ("  •  now "..H.short(valueNow).."/h") or ""))
    track.coins:SetText(session.coins>0 and ("incl. coins "..H.short(session.coins)) or "")
    local spent=spentLine()
    track.spent:SetText(spent or "")
    if (spent~=nil)~=(track.spentOn or false) and track.full:IsShown() then H.dirty=H.dirty or GetTime() end
    -- Prices and spending move the value: a value goal can complete without new loot.
    if d.state=="running" and ((d.valueGoal or 0)>0 or d.xpGoal.n>0) then
        H.evaluate()
        if d.state~="running" then H.dirty=H.dirty or GetTime() end
    end
    -- Gathering: nodes per hour and what kinds, once the first node is gathered.
    local gst=H.gatherStats(session,value)
    local nodeRate=early and "-" or num(perHour(gst.nodes,secs))
    mini.stats.gather.left:SetText(nodeRate.." nodes/h")
    mini.stats.gather.right:SetText(H.kindsText(gst," • "))
    track.stats.gather.left:SetText(H.group(gst.nodes).." node"..(gst.nodes==1 and "" or "s").."  •  "..nodeRate.."/h"
        ..(gst.value>0 and ("  •  "..H.short(gst.value)) or ""))
    track.stats.gather.right:SetText(H.kindsText(gst," • "))
    if H.gatherShown(session)~=(track.gatherOn or false) then H.dirty=H.dirty or GetTime() end
    -- Dungeon run: shown only inside, during a hunt.
    local runLeft,runRight=H.runText()
    mini.stats.run.left:SetText(runLeft)
    mini.stats.run.right:SetText(runRight)
    track.stats.run.left:SetText(runLeft)
    track.stats.run.right:SetText(runRight)
    if H.runShown(session)~=(track.runOn or false) then H.dirty=H.dirty or GetTime() end
    -- Chase: shown for 10 minutes after a try at a chased item's source.
    local chaseLeft,chaseRight=H.chaseText()
    mini.stats.chase.left:SetText(chaseLeft)
    mini.stats.chase.right:SetText(chaseRight)
    track.stats.chase.left:SetText(chaseLeft)
    track.stats.chase.right:SetText(chaseRight)
    if H.chaseShown(session)~=(track.chaseOn or false) then H.dirty=H.dirty or GetTime() end
    -- A spot trial, or a better spot: shown only while there is one.
    local moveLeft,moveRight,moveColor,moveCheck=H.stripText()
    for _,x in ipairs({mini.move,track.move}) do
        x.paint(moveColor,moveCheck)
        -- A loop's stop can have a long name, and its right side is short.
        x.left:SetWidth(H.loopShown() and math.max(60,x.hit:GetWidth()-92) or 0)
        x.left:SetText(moveLeft)
        x.right:SetText(moveRight)
    end
    if H.stripShown()~=(track.moveOn or false) then H.dirty=H.dirty or GetTime() end
    for _,r in ipairs(mini.rows) do
        if r:IsShown() and r.mob and r.mob.item then itemCount(r,r.mob) end
    end
    if track.full:IsShown() then
        for _,r in ipairs(track.rows) do
            if r:IsShown() and r.mob and r.mob.item then r.info:SetText(goalInfo(r.mob))
            elseif r:IsShown() and r.mob and not counted(r.mob) then mobInfo(r,countInfo(r.mob),r.mob.id)
            elseif r:IsShown() and r.other then mobInfo(r,countInfo(r.other),r.other.id,"  •  not a goal") end
        end
    end
    if S.chart and track:IsShown() then H.drawChart(mini:IsShown() and mini.chart or track.chart) end
    -- Reaching the level cap removes the XP line.
    if track.xpOn~=(not H.maxLevel()) then H.dirty=H.dirty or GetTime() end
end

-- Row flashes fade over 0.6 seconds: amber for progress, green for a goal reached.
local FLASH=.6
local function flashAlpha(r)
    local t=r.mob and H.flashes[r.mob]
    if not t or not S.flash then r.flash:SetAlpha(0) return false end
    local age=GetTime()-math.abs(t)
    if age>=FLASH then r.flash:SetAlpha(0) return false end
    local c=t<0 and U.C.good or U.C.accent
    r.flash:SetColorTexture(c[1],c[2],c[3],1)
    r.flash:SetAlpha(.28*(1-age/FLASH))
    return true
end
local function animate()
    local any=false
    for _,list in ipairs({track.mini.rows,track.rows}) do
        for _,r in ipairs(list) do if r:IsShown() and flashAlpha(r) then any=true end end
    end
    track:SetScript("OnUpdate",any and animate or nil)
end

local NOTES={
    complete="Looting still counts. Time and kills are frozen.",
    paused="Paused. Time and gains are not counted.",
}
local RULES={All="Finish: every goal",Any="Finish: first goal reached",Kills="Finish: all kill goals",
    Loot="Finish: all item goals",Time="Finish: when the timer ends"}
-- One row: a goal (mob or item), a top-loot item or another kill.
local function setRow(r,x)
    r.mob=(not x.loot and not x.other) and x or nil
    r.loot=x.loot and x or nil
    r.other=x.other and x.k or nil
end
local function drawMini(c,s,W,maxRows)
    local mini=track.mini
    local g=DENSITY[S.density] or DENSITY.Comfortable
    local rh,ty,by,bh=g.mini[1],g.mini[2],g.mini[3],g.mini[4]
    local ph=g.plain
    mini.head:SetWidth(W-138)
    mini.sub:SetWidth(W-90)
    track.miniW=W
    mini.sub:SetText(summary(s))
    mini.pause:SetText(d.state=="paused" and "Resume" or "Pause")
    local p=overall(s)
    mini.fill:SetWidth(W-16)
    mini.fill:SetShown(p~=nil)
    if p then U.fill(mini.fill,p) end
    -- Rows to draw: the fixed top mobs, the visible window of goals, then top loot.
    local rows,isGoal={},{}
    for _,x in ipairs(c.head) do rows[#rows+1]=x end
    local goalShown=0
    for i=1,maxRows do
        local x=c.goals[offset+i]
        if x then rows[#rows+1]=x isGoal[#rows]=true goalShown=i end
    end
    for _,x in ipairs(c.tail) do rows[#rows+1]=x end
    local y=p and TOP or TOP-8
    for i=1,math.max(#rows,#mini.rows) do
        local x=rows[i]
        local r=x and miniRow(i) or mini.rows[i]
        if r then
            r:SetShown(x~=nil)
            if x then
                setRow(r,x)
                -- Goal rows keep room for their bar (and set the resize step); other rows are one line.
                local goal=isGoal[i] and counted(x)
                local h,t=isGoal[i] and rh or ph,isGoal[i] and ty or math.floor((ph-12)/2)
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT",mini,"TOPLEFT",4,-y)
                r:SetSize(W-8,h)
                local indent=x.loot and 22 or 4
                r.icon:SetShown(x.loot and true or false)
                U.at(r.icon,r,4,t-1)
                U.at(r.name,r,indent,t)
                local wide=x.item and goal and S.itemEta
                r.name:SetWidth(W-(wide and 166 or 126)-indent)
                r.count:SetWidth(wide and 150 or 110)
                U.right(r.count,r,4,t)
                U.at(r.bar,r,4,by)
                r.bar:SetSize(W-16,bh)
                r.bar:SetShown(goal)
                r.sep:SetShown(h>=24 and rows[i+1]~=nil)
                if x.loot then
                    r.icon:SetTexture(U.itemIcon(x.item.id))
                    r.name:SetText(U.itemName(x.item.link))
                    r.count:SetText(U.paint("dim","x"..H.group(x.item.n).."  ")..U.paint("gold",H.short(x.value)))
                else
                    r.name:SetText(x.label or x.item and U.itemName(x.link,x.name) or x.name)
                    if goal and x.item then
                        itemCount(r,x)
                        U.fill(r.bar,x.n/x.goal)
                    elseif goal then
                        local done=x.n>=x.goal
                        r.count:SetText((done and U.paint("good",H.group(x.n)) or H.group(x.n))..U.paint("dim"," / "..H.group(x.goal)))
                        U.fill(r.bar,x.n/x.goal)
                    else r.count:SetText(H.group(x.n)) end
                end
                y=y+h
            end
        end
    end
    track.rowH=rh
    y=y+2
    local ov=0
    local note=#c.goals>maxRows and ("%d-%d of %d  •  scroll"):format(offset+1,offset+goalShown,#c.goals)
    if c.more>0 then note=(note and (note.."  •  ") or "").."+"..c.more.." more mob"..(c.more==1 and "" or "s").."  •  + for all" end
    mini.overflow:SetShown(note and true or false)
    if note then
        U.at(mini.overflow,mini,8,y)
        mini.overflow:SetWidth(W-16)
        mini.overflow:SetText(note)
        y,ov=y+14,14
    end
    track.xpOn=not H.maxLevel()
    track.gatherOn=H.gatherShown(d.session)
    track.runOn=H.runShown(d.session)
    track.chaseOn=H.chaseShown(d.session)
    local st=mini.stats
    local order={{st.kills,S.showRate},{st.gather,track.gatherOn},{st.run,track.runOn},{st.chase,track.chaseOn},
        {st.xp,S.showXP and track.xpOn},{st.earned,S.showGold}}
    for _,e in ipairs(order) do
        local x,on=e[1],e[2] and true or false
        showLine(x,on)
        if on then
            placeLine(x,mini,y,W,x==st.xp and XP_RIGHT or 130)
            y=y+15
            if x==st.xp then y=y+placeBar(x,mini,8,y-1,W-16) end
        end
    end
    track.moveOn=H.stripShown()
    mini.chart.hit:SetShown(S.chart)
    if S.chart then
        H.placeChart(mini.chart,mini,8,y+2,W-16)
        y=y+2+H.CHART_H
    end
    showLine(mini.move,track.moveOn)
    if track.moveOn then
        y=y+3
        placeMove(mini.move,mini,y,W)
        y=y+MOVE_H
    end
    return y+11,goalShown,ov
end
local function drawFull(list,s,done,W,maxRows)
    local full=track.full
    local g=DENSITY[S.density] or DENSITY.Comfortable
    local rh,ty,by,bh=g.full[1],g.full[2],g.full[3],g.full[4]
    local states={running=free() and "Free hunt" or "Hunting",paused="Paused",complete="Hunt complete!",timeout="Time is up!"}
    track.fullW=W
    track.title:SetWidth(W-150)
    track.title:SetText(states[d.state] or "HuntMaster")
    U.color(track.title,d.state=="complete" and "good" or d.state=="timeout" and "warn" or d.state=="paused" and "dim" or "accent")
    local note=NOTES[d.state]
    if d.state=="paused" and d.auto then note=H.AUTO[d.auto] or note end
    if d.state=="timeout" then
        local left=H.remaining()
        note=("Tracking stopped. %d goal%s left."):format(left,left==1 and "" or "s")
    elseif d.state=="running" then
        note=(d.continued and "Continue Farming: every kill counts, no goals." or
            free() and "Every mob you kill is counted." or RULES[d.rule] or "")
            ..(d.deadline and ("  •  timer "..math.floor(d.deadline/60).." min") or "")
            ..(d.session and d.session.zone and ("  •  "..d.session.zone) or "")
    end
    track.note:SetWidth(W-20)
    track.note:SetText(note)
    local p=overall(s)
    track.progress:SetWidth(W-20)
    track.bar:SetWidth(W-20)
    track.bar:SetShown(p~=nil)
    if p then U.fill(track.bar,p) end
    local all=d.session and H.allKills(d.session) or 0
    local y,shown=p and 68 or 60,0
    -- Tabs: Mobs | Items, with how many rows each has.
    local tab=H.detailTab()
    U.at(track.tabs,full,10,y)
    track.tabs:refresh()
    local counts={Mobs=tab=="Mobs" and #list or #mobList(),Items=tab=="Items" and #list or #itemList()}
    for i,name in ipairs({"Mobs","Items"}) do
        track.tabs.buttons[i]:SetText(name..(counts[name]>0 and ("  "..counts[name]) or ""))
    end
    y=y+24
    track.empty:SetShown(#list==0)
    if #list==0 then
        U.at(track.empty,full,10,y+2)
        track.empty:SetWidth(W-20)
        track.empty:SetText(tab=="Items" and "Nothing looted yet." or "No kills yet.")
        y=y+20
    end
    for i=1,math.max(maxRows,#track.rows) do
        local x=i<=maxRows and list[offset+i] or nil
        local r=x and fullRow(i) or track.rows[i]
        if r then
            r:SetShown(x~=nil)
            if x then
                setRow(r,x)
                shown=i
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT",full,"TOPLEFT",6,-y)
                r:SetSize(W-16,rh)
                local indent=x.loot and 22 or 4
                r.icon:SetShown(x.loot and true or false)
                U.at(r.icon,r,4,ty+1)
                U.at(r.name,r,indent,ty)
                U.at(r.info,r,indent,ty+14)
                U.at(r.bar,r,4,by)
                r.name:SetWidth(W-60-indent)
                r.info:SetWidth(W-60-indent)
                r.bar:SetSize(W-66,bh)
                r.sep:SetShown(i<maxRows and list[offset+i+1]~=nil)
                local mob=r.mob and not r.mob.item
                r.minus:SetShown(mob and true or false)
                r.plus:SetShown(mob and true or false)
                if mob then U.enable(r.minus,r.mob.n>0) end
                -- Mobs without a goal get a bar for their share of all kills.
                local function share(n)
                    r.bar:Show()
                    U.fill(r.bar,all>0 and n/all or 0)
                    local c=U.C.dim
                    r.bar:SetStatusBarColor(c[1],c[2],c[3],.7)
                end
                if x.loot then
                    r.bar:Hide()
                    r.icon:SetTexture(U.itemIcon(x.item.id))
                    r.name:SetText(U.itemName(x.item.link))
                    r.info:SetText("x"..H.group(x.item.n).."  •  "..U.paint("gold",H.short(x.value))
                        ..(x.item.n>1 and ("  •  "..H.short(x.value/x.item.n).." each") or ""))
                elseif x.other then
                    share(x.k.n)
                    r.name:SetText(U.paint("dim",x.k.name))
                    mobInfo(r,countInfo(x.k),x.k.id,"  •  not a goal")
                else
                    if x.xp then r.name:SetText(x.label)
                    elseif x.worth then
                        r.name:SetText("Value goal"..U.paint("dim",S.netValue and "  net" or "  est."))
                    elseif x.item then
                        r.name:SetText(U.itemName(x.link,x.name)..U.paint("dim",x.nodes and "  gathered" or x.bags and "  in bags" or "  looted"))
                    else r.name:SetText(x.name) end
                    if counted(x) then
                        r.bar:Show()
                        U.fill(r.bar,math.min(x.goal,x.n)/x.goal)
                        if x.item then r.info:SetText(goalInfo(x)) else mobInfo(r,goalInfo(x),x.id) end
                    else
                        share(x.n)
                        mobInfo(r,countInfo(x),x.id)
                    end
                end
                y=y+rh
            end
        end
    end
    track.rowH=rh
    local ov=0
    track.overflow:SetShown(#list>maxRows)
    if #list>maxRows then
        U.at(track.overflow,full,10,y)
        track.overflow:SetWidth(W-20)
        track.overflow:SetText(("%d-%d of %d  •  scroll"):format(offset+1,offset+shown,#list))
        y,ov=y+14,14
    end
    track.xpOn=not H.maxLevel()
    track.gatherOn=H.gatherShown(d.session)
    track.runOn=H.runShown(d.session)
    track.chaseOn=H.chaseShown(d.session)
    y=y+4
    U.at(track.time,full,10,y)
    track.time:SetWidth(W-170)
    U.right(track.eta,full,10,y)
    for _,k in ipairs(TILES) do
        local x=track.stats[k]
        local on=(k~="xp" or track.xpOn) and (k~="gather" or track.gatherOn) and (k~="run" or track.runOn) and (k~="chase" or track.chaseOn)
        showLine(x,on)
        if on then
            y=y+15
            placeLine(x,full,y,W,k=="earned" and 110 or k=="gather" and 130 or k=="run" and 70 or k=="chase" and 110 or k=="xp" and S.xpPercent and PCT_W or 0)
            x.left:ClearAllPoints() x.left:SetPoint("TOPLEFT",full,"TOPLEFT",10,-y)
            x.right:ClearAllPoints() x.right:SetPoint("TOPRIGHT",full,"TOPRIGHT",-10,-y)
            if k=="xp" then y=y+placeBar(x,full,10,y+14,W-20) end
        end
    end
    local sp=spentLine()
    track.spentOn=sp~=nil
    track.spent:SetShown(track.spentOn)
    track.spentHit:SetShown(track.spentOn)
    if sp then
        y=y+15
        track.spent:SetText(sp)
        U.at(track.spent,full,10,y)
        track.spent:SetWidth(W-20)
        track.spentHit:ClearAllPoints()
        track.spentHit:SetPoint("TOPLEFT",full,"TOPLEFT",6,-y+2)
        track.spentHit:SetSize(W-12,15)
    end
    track.chart.hit:SetShown(S.chart)
    if S.chart then
        H.placeChart(track.chart,full,10,y+17,W-20)
        y=y+2+H.CHART_H
    end
    local line=H.supplyLine()
    track.supplyOn=line~=nil
    track.supply:SetShown(track.supplyOn)
    track.supplyHit:SetShown(track.supplyOn)
    if line then
        y=y+15
        track.supply:SetText(line)
        U.at(track.supply,full,10,y)
        track.supply:SetWidth(W-20)
        track.supplyHit:ClearAllPoints()
        track.supplyHit:SetPoint("TOPLEFT",full,"TOPLEFT",6,-y+2)
        track.supplyHit:SetSize(W-12,15)
    end
    track.moveOn=H.stripShown()
    showLine(track.move,track.moveOn)
    if track.moveOn then
        y=y+18
        placeMove(track.move,full,y,W)
    end
    y=y+20
    local row=done and {track.finish,track.more,track.again} or {track.reset,track.try,track.stop}
    local weights=done and {.26,.42,.32} or {.33,.34,.33}
    local trying=H.trialOn()
    track.try:SetText(trying and "End try" or "Try")
    track.try.tip=trying and {"End the trial","Stops measuring this place. The hunt goes on."}
        or {"Try this spot","Measures this place for 15 active minutes, then says whether it beats your best other spot here, the trip included. The hunt goes on. Also /hm try."}
    local x,avail=10,W-20-8
    for i,w in ipairs(row) do
        local bw=math.floor(avail*weights[i])
        w:SetWidth(bw)
        U.at(w,full,x,y)
        x=x+bw+4
    end
    track.pause:SetText(d.state=="paused" and "Resume" or "Pause")
    track.more:SetText(d.state=="timeout" and "No Timer" or "Continue Farming")
    track.more.tip=d.state=="timeout" and {"No Timer","Remove the deadline and keep your goals and progress."}
        or {"Continue Farming","Keep this hunt going as a Free hunt: every kill counts, no goals. One history entry is saved when it ends."}
    track.again:SetText(d.state=="timeout" and "Extend +15m" or "Hunt Again")
    track.again.tip=d.state=="timeout" and {"Extend +15m","Add 15 active minutes and resume."}
        or {"Hunt Again","Save this hunt and start fresh with the same goals."}
    return y+36,shown,ov
end

refresh=function()
    if H.redraw then H.redraw() end
    if H.drawSetup then H.drawSetup() end
    local active,done=d.state~="setup",d.state=="complete" or d.state=="timeout"
    track:SetShown(active and not d.hidden)
    if done and last~="complete" and last~="timeout" then
        say(d.state=="timeout" and "Time is up!" or "Hunt complete!")
        if S.sound and SOUNDKIT then PlaySound(SOUNDKIT.READY_CHECK or 8960) end
    end
    last=d.state
    if not active then return end
    local v=view()
    local compact=v=="compact"
    local list=compact and compactList() or fullList()
    local W,maxRows=size(v)
    offset=math.max(0,math.min(offset,#(compact and list.goals or list)-maxRows))
    if not track.sizing then track:SetWidth(W) end
    track.mini:SetShown(compact)
    track.full:SetShown(not compact)
    for _,w in ipairs({track.title,track.progress,track.time,track.note}) do w:SetShown(not compact) end
    track.fold:SetShown(not compact and not done)
    track.edit:SetShown(not compact)
    for _,w in ipairs({track.pause,track.reset,track.try,track.stop}) do w:SetShown(not compact and not done) end
    for _,w in ipairs({track.finish,track.more,track.again}) do w:SetShown(done) end
    local s=H.stats()
    local h,shown,ov
    if compact then h,shown,ov=drawMini(list,s,W,maxRows) else h,shown,ov=drawFull(list,s,done,W,maxRows) end
    -- Height without goal rows or the overflow line, for resizing.
    track.ov=ov
    track.chrome=h-shown*(track.rowH or 26)-ov
    if not track.sizing then track:SetHeight(h) end
    H.timer()
    animate()
end
H.refresh=refresh

-- Apply display settings to every frame.
function H.applySettings()
    U.skin(track,"bg","line")
    local bg=U.C.bg
    track:SetBackdropColor(bg[1],bg[2],bg[3],(S.opacity or 94)/100)
    track:SetScale((S.scale or 100)/100)
    if track.grip then
        track.grip.locked=S.lock
        track.grip:SetShown(not S.lock)
    end
    if icon then icon:SetShown(S.minimap and true or false) end
    H.valueReset()
    if H.worthReset then H.worthReset() H.dropReset() end
    if H.farmsReset then H.farmsReset() H.mapRefresh() end
    refresh()
end
function H.resetLayout()
    d.layout={}
    if H.layoutSetup then H.layoutSetup() end
    if H.layoutBook then H.layoutBook() end
    offset=0
    refresh()
end
function H.target()
    local n=UnitName("target")
    if issecretvalue and issecretvalue(n) then n=nil end
    H.setup.target:SetText(n and ("Target: "..U.paint("text",n)) or "No target selected")
end

-- Hover summary shared by the minimap button and the addon compartment.
local function summaryTip(tip)
    tip:SetText("HuntMaster")
    if d.state~="setup" and d.session then
        local s=H.stats()
        local v=H.value(d.session)
        local secs=H.activeSecs()
        local xpRate,levelIn=H.xpInfo()
        local kills=free() and H.allKills(d.session) or s.total
        tip:AddDoubleLine("Hunt",stateText(),.8,.8,.8,1,1,1)
        tip:AddDoubleLine("Progress",summary(s),.8,.8,.8,1,1,1)
        tip:AddDoubleLine("Active",clock(d.elapsed),.8,.8,.8,1,1,1)
        if #d.mobs>0 or free() then tip:AddDoubleLine("Kills",kills..("  (%.0f/h)"):format(perHour(kills,secs)),.8,.8,.8,1,1,1) end
        tip:AddDoubleLine("XP",H.group(d.session.xp).."  ("..H.group(math.floor(xpRate)).."/h)",.8,.8,.8,1,1,1)
        local level=H.xpState()
        if level then tip:AddDoubleLine("Level",(level.lv and level.lv.."  •  " or "")..H.xpPct(level.pct),.8,.8,.8,1,1,1) end
        if levelIn then tip:AddDoubleLine("Next level",short(levelIn),.8,.8,.8,1,1,1) end
        tip:AddDoubleLine("Estimated",H.short(v.total).."  ("..H.short(perHour(v.total,secs)).."/h)",.8,.8,.8,1,.84,.3)
        tip:AddDoubleLine("Coins",H.short(d.session.coins).."  ("..H.short(perHour(d.session.coins,secs)).."/h)",.8,.8,.8,1,.84,.3)
        if H.spentTotal(d.session)>0 then
            local net=H.net(d.session,v)
            tip:AddDoubleLine("Net",(net<0 and "-" or "")..H.short(math.abs(net)).."  (spent "..H.short(H.spentTotal(d.session))..")",.8,.8,.8,1,.84,.3)
        end
        local rep=H.repText(d.session,2,true)
        if rep then tip:AddDoubleLine("Reputation",rep,.8,.8,.8,1,1,1) end
    else tip:AddLine("No hunt running.",.8,.8,.8) end
    tip:AddLine(" ")
    tip:AddLine("Left-click: tracker or setup.  Right-click: journal.",.56,.6,.66)
end
-- /hm report: one plain line for chat (channels refuse colors and textures). The running
-- hunt, or the last saved one.
local CHANNELS={party="PARTY",raid="RAID",guild="GUILD",instance="INSTANCE_CHAT",say="SAY",whisper="WHISPER"}
function H.reportText()
    local live=d.state~="setup" and d.session~=nil
    local s=live and d.session or d.history[1]
    if not s then return end
    local secs=H.activeSecs(s)
    local v=live and H.value(s) or s.value or {total=0}
    local function money(x) return (x<0 and "-" or "")..H.short(math.abs(x)) end
    local function per(x,fmt) return secs>=60 and ("  ("..fmt(x*3600/secs).."/h)") or "" end
    local function count(x) return H.group(math.floor(x+.5)) end
    local kills=live and H.allKills(s) or (s.allKills or s.kills or 0)
    local parts={(live and "" or "last hunt ")..H.duration(secs)}
    parts[#parts+1]=H.group(kills).." kills"..per(kills,count)
    if (s.xp or 0)>0 then parts[#parts+1]=H.group(s.xp).." XP"..per(s.xp,count) end
    local level=H.levelText(s)
    if level then parts[#parts+1]=level end
    local shown=S.netValue and H.net(s,v) or v.total
    parts[#parts+1]=money(shown)..(S.netValue and " net" or " est.")..per(shown,money)
    if not S.netValue and H.spentTotal(s)>0 then parts[#parts+1]="net "..money(H.net(s,v)) end
    local rep=H.repText(s,2)
    if rep then parts[#parts+1]="rep "..rep end
    local where=(H.runsLabel and H.runsLabel(s)) or s.zone
    if where then parts[#parts+1]=where end
    return "HuntMaster: "..table.concat(parts,", ")
end
function H.report(channel,target)
    local text=H.reportText()
    if not text then say("No hunt to report yet.") return end
    channel=channel and channel:match("^(%S*)") or ""
    local chan=CHANNELS[channel]
    if channel~="" and not chan then say("Use /hm report, or add party, raid, guild, instance, say or whisper <name>.") return end
    if not chan then say((text:gsub("^HuntMaster: ",""))) return end
    if chan=="WHISPER" and not target then say("Whisper to whom? /hm report whisper <name>") return end
    local send=(C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if type(send)~="function" or not pcall(send,text,chan,nil,target) then say("Could not send the report to "..channel..".") end
end
-- /hm diag: what this client offers and sends, to paste into a bug report.
function H.diag()
    local out={}
    local function add(k,v) out[#out+1]=k..": "..tostring(v) end
    local function has(x) return type(x)=="string" and "yes" or "no" end
    local version,build,_,interface=GetBuildInfo and GetBuildInfo()
    local meta=C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    add("HuntMaster",meta and meta("HuntMaster","Version") or "?")
    add("client",tostring(version).." "..tostring(build).." "..tostring(interface))
    add("creature types",C_CreatureInfo and C_CreatureInfo.GetCreatureTypeInfo and "C_CreatureInfo" or "English names only")
    local T=Enum and Enum.TooltipDataType
    add("object tooltips",(T and T.Object) and ("type "..T.Object..", seen "..H.objectTips) or "no type")
    local o=H.lastObjectTip()
    add("last object",o and (o.name.."  guid "..(o.guid and "yes" or "no").."  type "..tostring(o.type)) or "none")
    local names=0
    for _ in pairs(H.shared and H.shared.nodeNames or {}) do names=names+1 end
    add("node names",names)
    add("strings","xp "..has(COMBATLOG_XPGAIN_FIRSTPERSON).."  rested "..has(COMBATLOG_XPGAIN_EXHAUSTION1)
        .."  rep "..has(FACTION_STANDING_INCREASED).."  reset "..has(INSTANCE_RESET_SUCCESS))
    local secret={}
    for e,n in pairs(H.secretLines) do secret[#secret+1]=e:gsub("^CHAT_MSG_",""):lower().." "..n end
    table.sort(secret)
    add("secret lines",#secret>0 and table.concat(secret,", ") or "none")
    add("hunt",d.state..(d.auto and (" ("..d.auto..")") or "")..(d.session and ("  hidden kills "..(d.session.hidden or 0)) or ""))
    add("saved hunts",#d.history.."  db version "..tostring(d.version))
    say("diagnostics (copy this):")
    for _,l in ipairs(out) do print("  "..l) end
end
local function buildMinimap()
    icon=CreateFrame("Button","HuntMasterMinimap",Minimap)
    icon:SetSize(31,31)
    icon:SetFrameLevel(Minimap:GetFrameLevel()+10)
    icon:SetNormalTexture("Interface\\Icons\\Ability_Hunter_SniperShot")
    icon:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    icon:RegisterForClicks("LeftButtonUp","RightButtonUp")
    local function place()
        local a=d.angle or 2.5
        icon:ClearAllPoints()
        icon:SetPoint("CENTER",Minimap,"CENTER",math.cos(a)*Minimap:GetWidth()/2,math.sin(a)*Minimap:GetHeight()/2)
    end
    place()
    icon:RegisterForDrag("LeftButton")
    icon:SetScript("OnDragStart",function(self)
        self:SetScript("OnUpdate",function()
            local x,y=GetCursorPosition()
            local cx,cy=Minimap:GetCenter()
            local s=Minimap:GetEffectiveScale()
            d.angle=math.atan2(y/s-cy,x/s-cx)
            place()
        end)
    end)
    icon:SetScript("OnDragStop",function(self) self:SetScript("OnUpdate",nil) end)
    icon:SetScript("OnClick",function(_,button)
        if button=="RightButton" then journal() else toggle() end
    end)
    icon:SetScript("OnEnter",function(self) U.tooltip(self,summaryTip) end)
    icon:SetScript("OnLeave",U.leave)
end

-- Addon compartment (minimap addon menu) and key bindings.
function HuntMaster_OnCompartmentClick(_,button)
    if not d then return end
    if button=="RightButton" then journal() else toggle() end
end
function HuntMaster_OnCompartmentEnter(_,frame) if d and frame then U.tooltip(frame,summaryTip) end end
function HuntMaster_OnCompartmentLeave() U.leave() end
BINDING_HEADER_HUNTMASTER="HuntMaster"
BINDING_NAME_HUNTMASTER_TOGGLE="Show or hide the tracker"
BINDING_NAME_HUNTMASTER_PAUSE="Pause or resume the hunt"
BINDING_NAME_HUNTMASTER_JOURNAL="Open the journal"
BINDING_NAME_HUNTMASTER_EDIT="Edit the current hunt"
BINDING_NAME_HUNTMASTER_PLAN="Open the Planner"
function HuntMaster_Binding(action)
    if not d then return end
    if action=="toggle" then toggle()
    elseif action=="pause" then pause()
    elseif action=="journal" then journal()
    elseif action=="edit" then edit()
    elseif action=="plan" then H.book("Plan") end
end

function H.ui()
    d=H.db
    S=d.settings
    H.buildSetup()
    H.buildRecap()
    buildTracker()
    buildMinimap()
    H.buildBook()
    H.mapInit()
    H.target()
    H.applySettings()
    if d.state=="paused" then
        d.hidden=nil
        refresh()
        say(d.auto=="reload" and "Hunt paused after the reload. It resumes when you fight or loot." or "Saved hunt paused. Use /hm resume.")
    end
end
SLASH_HUNTMASTER1="/hm"
SLASH_HUNTMASTER2="/huntmaster"
SlashCmdList.HUNTMASTER=function(msg)
    local cmd,arg=msg:lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd=="" or cmd=="hide" then toggle()
    elseif cmd=="journal" then journal()
    elseif cmd=="history" or cmd=="records" or cmd=="presets" or cmd=="settings" then H.book((cmd:gsub("^%l",string.upper)))
    elseif cmd=="config" or cmd=="options" then H.book("Settings")
    elseif cmd=="plan" or cmd=="find" then
        -- An item link, an item ID or part of a name.
        local id=tonumber(arg:match("item:(%d+)") or arg:match("^(%d+)$"))
        H.book("Plan",id)
        if not id and arg~="" then H.planSearch(arg) end
    elseif cmd=="coach" then H.planView("Coach") H.book("Plan")
    elseif cmd=="spots" then H.planView("My spots") H.book("Plan")
    elseif cmd=="goals" or cmd=="chases" then H.book("Chases")
    elseif cmd=="chase" then
        if arg=="" then H.book("Chases") return end
        -- The link as written: the command line is lowercased.
        local c,err=H.chaseAdd(msg:match("|c%x+|Hitem:.-|h|r") or arg)
        if not c then say(err) return end
        say("Chasing "..(c.link or c.name).."."..(H.chaseLuck(c).best and "" or " No known source yet: tries count once you loot one."))
        H.book("Chases")
    elseif cmd=="try" then H.try()
    elseif cmd=="loop" then
        local err
        if arg=="skip" then err=H.loopSkip() elseif arg=="reverse" then err=H.loopReverse()
        elseif arg=="save" then err=H.loopSave() else H.loopHere() end
        if err then say(err) end
    elseif cmd=="loops" then H.planView("Loops") H.book("Plan")
    elseif cmd=="edit" then edit()
    elseif cmd=="go" or cmd=="free" then
        if d.state=="setup" then run("free") else say("A hunt is already running.") end
    elseif cmd=="gold" then S.showGold=not S.showGold refresh()
    elseif cmd=="xp" then S.showXP=not S.showXP refresh()
    elseif cmd=="chart" then
        S.chart=not S.chart
        refresh()
        say(S.chart and "Minute chart on. Click it for value, XP or kills." or "Minute chart off.")
    elseif cmd=="compact" then switchView()
    elseif cmd=="add" then H.addTarget(arg=="" and 10 or tonumber(arg))
    elseif cmd=="reset" and arg=="layout" then H.resetLayout() say("Window sizes restored.")
    elseif cmd=="stop" or cmd=="reset" then confirm(cmd)
    elseif cmd=="lock" then S.lock=not S.lock H.applySettings()
    elseif cmd=="scale" then
        local n=tonumber(arg)
        if not n or n<50 or n>200 then say("Use /hm scale 50-200 (now "..S.scale..").") return end
        S.scale=n
        H.applySettings()
    elseif cmd=="stats" then
        if d.state=="setup" then say("No hunt running. /hm report shows your last saved hunt.") return end
        H.timer()
        local level=H.xpState()
        say(track.time:GetText().."   "..track.rate:GetText().."   "..track.xp:GetText().."   "
            ..(level and "level "..(level.lv and level.lv..", " or "")..H.xpPct(level.pct).."   " or "")..track.earn:GetText())
    elseif cmd=="report" then H.report(arg,msg:match("^%s*%S+%s+%S+%s+(%S+)"))
    elseif cmd=="diag" then H.diag()
    elseif cmd=="discard" then if d.state~="setup" then confirm("stop") end
    elseif cmd=="start" or cmd=="pause" or cmd=="resume" then run(cmd)
    elseif cmd=="debug" then H.debug=not H.debug say(H.debug and "Kill diagnostics on" or "Kill diagnostics off")
    else say("/hm  go (free hunt), try (15-minute spot trial), loop [skip|reverse|save] (best loop of this zone, or ends yours), loops, coach, plan [item], spots, chase [item], goals, edit, journal, history, records, presets, settings (or config), compact, gold, xp, chart, scale [50-200], reset layout, add [goal], start, pause, resume, stop, reset, lock, hide, stats, report [party|raid|guild|instance|say|whisper name], diag, debug") end
end
