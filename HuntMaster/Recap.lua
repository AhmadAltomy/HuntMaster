local _,H=...
local U=H.U
-- The hunt recap: opens in New Hunt's place after a hunt is saved. What it made, how that
-- compares with your usual there, the best drop, and what to do next.
local W=440
local LONG=600     -- active seconds a hunt needs to be compared
local FEW=2        -- hunts needed to speak of a usual
local LAST=20      -- hunts looked back at, at most
local SAME=3       -- percent: no real difference
local NEAR=4       -- percent of the map: the same spot
local UP,DOWN="Interface\\Buttons\\Arrow-Up-Up","Interface\\Buttons\\Arrow-Down-Up"

---------------------------------------------------------------- Numbers
local function secsOf(r) return math.max(0,(r.seconds or 0)-(r.offset or 0)) end
local function killsOf(r) return r.allKills or r.kills or 0 end
local function worth(r,v)
    v=v or H.value(r)
    return H.db.settings.netValue and H.net(r,v) or v.total
end
local function median(list)
    table.sort(list)
    local n=#list
    if n==0 then return end
    return n%2==1 and list[(n+1)/2] or (list[n/2]+list[n/2+1])/2
end
-- Your usual for a hunt like r: {value, kills, xp (all per hour), n, where}. The same dungeon
-- or spot first, then the zone, then your last hunts; r itself is left out. Values are at
-- today's prices, as r's is.
function H.usual(r)
    local dungeon=H.runsMain(r)
    local p=r.spot
    local sets={}
    if dungeon then sets[1]={where="in "..dungeon,is=function(x) return H.runsMain(x)==dungeon end}
    else
        if p then sets[1]={where="here",is=function(x)
            local q=x.spot
            return q and q.map==p.map and (q.x-p.x)^2+(q.y-p.y)^2<=NEAR*NEAR
        end} end
        if r.zone then sets[#sets+1]={where="in "..r.zone,is=function(x) return x.zone==r.zone and not H.runsMain(x) end} end
    end
    sets[#sets+1]={where="hunt",is=function() return true end}
    for _,set in ipairs(sets) do
        local v,k,xp={},{},{}
        for _,x in ipairs(H.db.history) do
            if x~=r and not x.partial and secsOf(x)>=LONG and set.is(x) then
                local h=secsOf(x)/3600
                v[#v+1],k[#k+1]=worth(x)/h,killsOf(x)/h
                if (x.xp or 0)>0 then xp[#xp+1]=x.xp/h end
                if #v>=LAST then break end
            end
        end
        if #v>=FEW then return {value=median(v),kills=median(k),xp=#xp>=FEW and median(xp) or nil,n=#v,where=set.where} end
    end
end
-- Percent above (or below) the usual, or nil when there is nothing to compare with.
local function against(now,usual) return usual and usual>0 and (now/usual-1)*100 or nil end
local function mainMob(r)
    local top,most
    for id,k in pairs(r.ledger or {}) do
        if (k.n or 0)>(most or 0) or ((k.n or 0)==most and top and id<top) then top,most=id,k.n end
    end
    local k=top and r.ledger[top]
    return top and (k.name and not k.name:find("^NPC #") and k.name or H.nameOf(top))
end
-- Everything the window shows, for the window and the tests.
function H.recapData(r)
    local v=H.value(r)
    local secs=secsOf(r)
    local h=secs/3600
    local out={secs=secs,value=worth(r,v),kills=killsOf(r),xp=not H.maxLevel() and (r.xp or 0)>0 and r.xp or nil,lines={}}
    if secs>=60 then
        out.valueHour,out.killsHour,out.xpHour=out.value/h,out.kills/h,out.xp and out.xp/h
    end
    local usual=secs>=LONG and H.usual(r)
    if usual then
        out.usual=usual
        out.valueDiff,out.killsDiff=against(out.valueHour,usual.value),against(out.killsHour,usual.kills)
        out.xpDiff=out.xp and against(out.xpHour,usual.xp)
    end
    local function line(label,text,right) out.lines[#out.lines+1]={label=label,text=text,right=right} end
    local best,each
    for key,item in pairs(r.loot or {}) do
        local q=v.lines[key]
        local x=q and (q.net or q.price) or 0
        if x>(each or 0) or (x==each and best and key<best.key) then best,each={key=key,item=item},x end
    end
    if best then line("Best drop",U.itemName(best.item.link),H.short(each)) end
    local from={"items "..H.short(math.max(0,v.total-(r.coins or 0))),"coins "..H.short(r.coins or 0)}
    if (r.quest or 0)>0 then from[#from+1]="quests "..H.short(r.quest) end
    if H.spentTotal(r)>0 then from[#from+1]="spent "..H.short(H.spentTotal(r)) end
    line("From",table.concat(from,"  •  "))
    local goals,met=0,0
    local function goal(n,target) goals=goals+1 if n>=target then met=met+1 end end
    if r.mode=="Individual" then for _,m in ipairs(r.mobs or {}) do goal(m.n,m.goal) end
    elseif r.mode=="Combined" and #(r.mobs or {})>0 and r.config then goal(r.kills or 0,r.config.goal or 0) end
    for _,g in ipairs(r.items or {}) do goal(g.n,g.goal) end
    if goals>0 then line("Goals",met.." of "..goals..(met==goals and U.paint("good","  all reached") or "")) end
    local rep=H.repText(r,2)
    if rep then line("Reputation",rep) end
    local level=H.levelText(r)
    if level then line("Level",(level:gsub("^level ",""))) end
    if r.looped then line("Loop",H.loopSummary(r.looped)) end
    if r.trial and r.trial.verdict then line("Trial",H.trialText(r.trial,true)) end
    if usual then line("Usual","the middle of your "..(usual.where=="hunt" and "last " or "")..usual.n.." other hunts"..(usual.where=="hunt" and "" or " "..usual.where)) end
    return out
end

---------------------------------------------------------------- Window
local f,waiting
local function fighting() return InCombatLockdown and InCombatLockdown() and true or false end
function H.buildRecap()
    f=U.window("HuntMasterRecap",W,240,"Hunt recap")
    H.recapFrame=f
    f:SetPoint("CENTER")
    f.name=U.at(U.text(f,"normal","text",nil,W-120),f,14,36)
    f.name:SetWordWrap(false)
    f.time=U.right(U.text(f,"normal","dim","RIGHT",90),f,14,36)
    local function rule()
        local t=f:CreateTexture(nil,"ARTWORK")
        t:SetColorTexture(U.C.line[1],U.C.line[2],U.C.line[3],1)
        t:SetHeight(1)
        return t
    end
    local function place(t,y)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT",f,"TOPLEFT",14,-y)
        t:SetPoint("TOPRIGHT",f,"TOPRIGHT",-14,-y)
    end
    f.top,f.mid,f.low=rule(),rule(),rule()
    -- Three numbers: the total, per hour, and against your usual.
    f.stats={}
    for i,color in ipairs({"gold","text","xp"}) do
        local s={}
        s.total=U.text(f,i==1 and "number" or "normal",color,"LEFT",140)
        s.hour=U.text(f,"normal",color,"RIGHT",90)
        s.arrow=f:CreateTexture(nil,"ARTWORK")
        s.arrow:SetSize(14,14)
        s.diff=U.text(f,"small","dim","LEFT",156)
        s.diff:SetWordWrap(false)
        f.stats[i]=s
    end
    f.lines={}
    for i=1,8 do
        f.lines[i]={label=U.text(f,"small","dim","LEFT",70),text=U.text(f,"small","text","LEFT",W-110),right=U.text(f,"small","gold","RIGHT",80)}
        f.lines[i].text:SetWordWrap(false)
    end
    f.again=U.button(f,100,24,"Hunt again",function()
        local r=f.record
        if not r or H.db.state~="setup" then return end
        if r.quick or not r.config then H.run("free") return end
        H.loadPreset(r.config)
        H.nextLevelGoal()
        H.run("start")
    end,{"Hunt again","Starts a new hunt with the same targets, goals and timer."},"primary")
    f.details=U.button(f,84,24,"Details",function() if f.record then H.book("Current",f.record) end end,
        {"Details","Opens this hunt in the Journal: every item, mob, price and its timeline."})
    f.keep=U.button(f,90,24,"Save loop",function() H.loopSave() f.keep:Hide() end,
        {"Save loop","Keeps this hunt's loop in Journal → Plan → Loops, for all your characters."})
    f.new=U.button(f,100,24,"New Hunt",function() H.setup:Show() H.drawSetup() H.recapHide() end,
        {"New Hunt","Set up the next hunt."})
    f.again:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",14,12)
    f.details:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",120,12)
    f.keep:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",210,12)
    f.new:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-14,12)
    function f.draw(r)
        local x=H.recapData(r)
        f.record,f.data=r,x
        local mob=not H.runsMain(r) and mainMob(r)
        local title=r.name or H.runsLabel(r) or r.zone or mob or "Your hunt"
        f.name:SetText(title..(mob and mob~=title and U.paint("dim","  •  "..mob) or ""))
        f.time:SetText(H.duration(x.secs))
        place(f.top,58)
        local y=68
        local function stat(i,on,total,hour,diff,more)
            local s=f.stats[i]
            for _,w in ipairs({s.total,s.hour,s.diff}) do w:SetShown(on and true or false) end
            s.arrow:SetShown(on and diff~=nil and math.abs(diff)>=SAME)
            if not on then return end
            U.at(s.total,f,14,i==1 and y-1 or y)
            s.total:SetText(total)
            U.at(s.hour,f,150,y+1)
            s.hour:SetText(hour or "")
            local same=diff and math.abs(diff)<SAME
            if diff then
                local up=diff>0
                s.arrow:SetTexture(up and UP or DOWN)
                local c=up and U.C.good or U.C.bad
                s.arrow:SetVertexColor(c[1],c[2],c[3])
                U.at(s.arrow,f,254,y+1)
                s.diff:SetText((same and "about" or U.paint(up and "good" or "bad",math.floor(math.abs(diff)+.5).."%"))
                    ..(more and U.paint("dim",(same and " your usual " or up and " above your usual " or " below your usual ")..(x.usual.where=="here" and "here" or "")) or same and " your usual" or ""))
            else s.diff:SetText("") end
            U.at(s.diff,f,(diff and not same) and 270 or 256,y+3)
            y=y+(i==1 and 24 or 20)
        end
        stat(1,true,(x.value<0 and "-" or "")..H.short(math.abs(x.value)).." "..(H.db.settings.netValue and "net" or "est."),x.valueHour and H.short(x.valueHour).."/h",x.valueDiff,true)
        stat(2,x.kills>0,H.group(x.kills).." kill"..(x.kills==1 and "" or "s"),x.killsHour and H.num(x.killsHour).."/h",x.killsDiff)
        stat(3,x.xp~=nil,x.xp and H.group(x.xp).." XP",x.xpHour and H.num(x.xpHour).."/h",x.xpDiff)
        place(f.mid,y+4)
        y=y+13
        for i,l in ipairs(f.lines) do
            local e=x.lines[i]
            for _,w in ipairs({l.label,l.text,l.right}) do w:SetShown(e~=nil) end
            if e then
                U.at(l.label,f,14,y) l.label:SetText(e.label)
                U.at(l.text,f,88,y) l.text:SetText(e.text)
                l.text:SetWidth(W-88-14-(e.right and 84 or 0))
                U.right(l.right,f,14,y) l.right:SetText(e.right or "")
                y=y+17
            end
        end
        f.keep:SetShown(H.loopUnsaved(r))
        place(f.low,y+4)
        f:SetSize(W,y+4+48)
    end
end
function H.recapHide() waiting=nil if f then f:Hide() end end
-- Shows the recap of a saved hunt, after the fight when there is one. False when it is off.
function H.recap(r)
    if not f or not r or not H.db.settings.recap then return false end
    if fighting() then
        waiting=r
        return true,true
    end
    waiting=nil
    f.draw(r)
    -- Where New Hunt is, wherever you moved it.
    local x,y=H.setup:GetLeft(),H.setup:GetTop()
    if type(x)=="number" and type(y)=="number" then
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x,y)
    end
    H.setup:Hide()
    f:Show()
    f:Raise()
    return true
end
function H.recapAfterCombat()
    local r=waiting
    waiting=nil
    if r and H.db.state=="setup" and H.db.history[1]==r then H.recap(r) end
end
