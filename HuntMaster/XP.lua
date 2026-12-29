local _,H=...
local U=H.U
-- Experience: where the level stands, how long the rest takes, which mobs pay best, the level
-- goal, the log of levels, and the tracker's XP bar and hover panel.
-- Saved per character: d.xpGoal {kind "Level" or "XP", n}, d.levels (newest first: {lv, at,
-- secs, kills, xp, share}), d.levelRun (the level so far) and d.mobXP (XP per kill by level).
local KILLS=20       -- recent kills behind "kills to level"
local MINUTE=60      -- active seconds before a rate means something
local FEW=5          -- solo kills of a mob needed at each of two levels to compare them
local LESS=.8        -- outleveled: this share of the earlier XP, or less
local PARTLY=.9      -- a level hunted for less than this share was only partly hunted
local function readable(v) return v~=nil and (not issecretvalue or not issecretvalue(v)) end
local function yes(fn)
    local v=type(fn)=="function" and fn()
    return readable(v) and v and true or false
end

---------------------------------------------------------------- The level
-- PLAYER_LEVEL_UP names the new level; UnitLevel can still say the old one for a moment.
local reached
function H.xpLevel()
    local lv=H.level()
    if reached and (not lv or reached>lv) then return reached end
    return lv
end
-- {lv, cur, cap, pct, left, pool}, or nil at the level cap or while the game keeps it secret.
-- pool is the rested XP as the game counts it: the normal XP of rested kills and their bonus.
function H.xpState()
    if not UnitXP or not UnitXPMax or H.maxLevel() then return end
    local cur,cap=UnitXP("player"),UnitXPMax("player")
    if not readable(cur) or not readable(cap) or cap<=0 then return end
    local pool=GetXPExhaustion and GetXPExhaustion()
    if not readable(pool) then pool=0 end
    return {lv=H.xpLevel(),cur=cur,cap=cap,pct=100*cur/cap,left=cap-cur,pool=pool}
end
-- Rounded down: a level never reads as full before it is.
function H.xpPct(x) return ("%.1f%%"):format(math.floor(x*10+1e-6)/10) end

---------------------------------------------------------------- Rates
-- XP from hunting an hour, and the rested bonus and the kills' own XP in it: the last 15
-- active minutes once there are that many, else the whole hunt. Quests are left out: one
-- hand-in says nothing about the next hour.
local function pace(s,secs)
    if H.paceReady() then
        local rested=H.pace("rested")
        return math.max(0,H.pace("xp")-H.pace("quest")),rested,H.pace("killxp")-rested
    end
    local h=secs/3600
    local rested=s.rested or 0
    return math.max(0,s.xp-(s.questXP or 0))/h,rested/h,math.max(0,(s.killXP or 0)-rested)/h
end
-- XP per active hour (all of it), time to the next level and when rested XP runs out.
function H.xpInfo()
    local s=H.db.session
    if not s then return 0 end
    local secs=H.activeSecs(s)
    local rate=secs>0 and s.xp*3600/secs or 0
    if rate<=0 or secs<MINUTE then return rate end
    local st=H.xpState()
    if not st then return rate end
    local hunt,bonus,kills=pace(s,secs)
    local base=hunt-bonus
    -- While rested every kill gives its XP twice, and both halves come out of the pool.
    if st.pool>0 and (s.rested or 0)>0 and kills>0 then
        local fast=base+kills
        local lasts=st.pool*3600/(2*kills)
        local gained=fast*lasts/3600
        if gained>=st.left then return rate,st.left*3600/fast,lasts end
        return rate,base>0 and lasts+(st.left-gained)*3600/base or nil,lasts
    end
    return rate,base>0 and st.left*3600/base or nil
end

local recent={}      -- own XP, without the bonus, of the last kills
function H.xpReset() recent={} end
function H.killsToLevel()
    local s,st=H.db.session,H.xpState()
    if not s or not st then return end
    local sum,n=0,#recent
    for _,x in ipairs(recent) do sum=sum+x end
    -- After a reload: the hunt's average.
    if n==0 then sum,n=(s.killXP or 0)-(s.rested or 0),H.allKills(s) end
    if n==0 or sum<=0 then return end
    local each=sum/n
    local pool=(s.rested or 0)>0 and math.min(st.pool,st.left) or 0
    return math.max(1,math.ceil(pool/(2*each)+(st.left-pool)/each-1e-9))
end

---------------------------------------------------------------- Mobs
-- One kill's XP line, booked by Ledger.lua. Groups split XP, so only solo kills are compared.
function H.xpKill(id,amount,rested)
    local own=amount-rested
    recent[#recent+1]=own
    if #recent>KILLS then table.remove(recent,1) end
    H.note("killxp",amount)
    if rested>0 then H.note("rested",rested) end
    local lv=H.xpLevel()
    if not id or not lv or yes(IsInGroup) then return end
    local all=H.db.mobXP
    local list=all[id] or {}
    all[id]=list
    local e=list[#list]
    if not e or e.lv~=lv then
        e={lv=lv,n=0,x=0}
        list[#list+1]=e
        if #list>2 then table.remove(list,1) end
    end
    e.n,e.x=e.n+1,e.x+own
end
-- XP a kill gave at an earlier level and gives now, and since which level, when that is clearly less.
function H.outleveled(id)
    local list=H.db.mobXP[id]
    local a,b=list and list[1],list and list[2]
    if not b or b.lv~=H.xpLevel() or a.n<FEW or b.n<FEW then return end
    local was,is=a.x/a.n,b.x/b.n
    if was>0 and is<=was*LESS then return math.floor(was+.5),math.floor(is+.5),b.lv end
end
-- A mob's own XP per kill in this hunt (without the rested bonus), or nil.
function H.xpEach(k)
    if k and (k.xp or 0)>0 and (k.n or 0)>0 and not H.maxLevel() then return (k.xp-(k.rested or 0))/k.n end
end
-- The hunt's mobs by XP per hour at your pace for each.
function H.xpMobs(s,limit)
    local out={}
    for id,k in pairs(s.ledger or {}) do
        local each=H.xpEach(k)
        if each then out[#out+1]={id=id,name=k.name,each=each,hour=each*H.mobPace(id)} end
    end
    table.sort(out,function(a,b) if a.hour~=b.hour then return a.hour>b.hour end return a.id<b.id end)
    for i=#out,limit+1,-1 do out[i]=nil end
    return out
end
-- Lines for a tracker row's hover.
function H.xpMobTip(tip,id,k)
    local each=H.xpEach(k)
    if not each then return end
    tip:AddDoubleLine("XP per kill",H.group(math.floor(each+.5))..((k.rested or 0)>0 and "  (without rested)" or ""),.8,.8,.8,1,1,1)
    tip:AddDoubleLine("XP per hour, killing only these","~"..H.num(each*H.mobPace(id)),.8,.8,.8,1,1,1)
    local was,is,lv=H.outleveled(id)
    if was then tip:AddLine(("Outleveled: %s → %s XP since level %d."):format(H.group(was),H.group(is),lv),1,.62,.26,true) end
end

---------------------------------------------------------------- Quests
-- XP of a finished quest. While paused it is no hunting XP, but it is not lost from view.
function H.questTurnedIn(xp)
    local d=H.db
    local s=d.session
    if not s or not readable(xp) or type(xp)~="number" or xp<=0 or H.maxLevel() then return end
    if d.state=="running" then
        s.questXP=(s.questXP or 0)+xp
        H.note("quest",xp)
    elseif d.state=="paused" then s.questPaused=(s.questPaused or 0)+xp
    else return end
    H.soon()
end

---------------------------------------------------------------- Level goal
-- A goal row like the value goal's. A level goal counts in percent of a level from where the
-- hunt began, so its bar moves; n and goal of an XP goal are XP.
local target={item=true,xp=true}
function H.xpTarget()
    local d=H.db
    local s,g=d.session,d.xpGoal
    if not g or (g.n or 0)<=0 or not s or d.state=="setup" then return end
    local same=target.hunt==s.id and target.kind==g.kind and target.want==g.n
    local old=same and target.n or nil
    target.hunt,target.kind,target.want=s.id,g.kind,g.n
    if g.kind=="XP" then
        target.n,target.goal=s.xp,g.n
        target.name=H.group(g.n).." XP"
        target.label="Gain "..target.name
    else
        target.name="Level "..g.n
        target.label="Reach level "..g.n
        local lv,st=H.xpLevel(),H.xpState()
        if not lv then return end
        if not s.lv0 then s.lv0={lv=lv,pct=st and st.pct or 0} end
        target.goal=math.max(1,(g.n-(s.lv0.lv or lv))*100-s.lv0.pct)
        if lv>=g.n then target.n=target.goal
        elseif st then target.n=math.max(0,math.min(target.goal-.01,(lv-(s.lv0.lv or lv))*100+st.pct-s.lv0.pct))
        else target.n=old or 0 end
    end
    if old and not d.continued then H.bumped(target,old) end
    return target
end
-- Seconds left. The game only tells the XP of the level you are in, so a level goal further
-- away than the next level has no time.
function H.xpEta(t)
    if t.n>=t.goal then return 0 end
    local s=H.db.session
    if t.kind=="XP" then
        local secs=H.activeSecs(s)
        if secs<MINUTE or s.xp<=0 then return end
        local rate=pace(s,secs)
        return rate>0 and (t.goal-t.n)*3600/rate or nil
    end
    if t.want==(H.xpLevel() or 0)+1 then return (select(2,H.xpInfo())) end
end
-- Where a goal stands: "23, 43%" and "25", or "5,230" and "50,000".
function H.xpGoalText(t)
    if t.kind=="XP" then return H.group(math.min(t.n,t.goal)),H.group(t.goal) end
    local st=H.xpState()
    local lv=H.xpLevel() or 0
    return (lv<t.want and st) and (lv..", "..math.floor(st.pct).."%") or tostring(lv),tostring(t.want)
end
-- The goals that are no mob and no item: value and XP.
function H.extraGoals()
    local out={}
    local v,x=H.valueTarget(),H.xpTarget()
    if v then out[1]=v end
    if x then out[#out+1]=x end
    return out
end
-- Why the level goal cannot start, or nil.
function H.xpGoalError()
    local g=H.db.xpGoal
    if not g or (g.n or 0)<=0 then return end
    if H.maxLevel() then return "There is no XP to gain at the level cap. Set the XP goal to 0." end
    if g.kind=="XP" then return end
    local lv,cap=H.xpLevel(),H.levelCap()
    if lv and g.n<=lv then return "You are level "..lv.." already. Set a higher level goal, or 0." end
    if cap and g.n>cap then return "The highest level is "..cap.."." end
end
-- Hunting again after reaching a level: the goal becomes the next one.
function H.nextLevelGoal()
    local g=H.db.xpGoal
    local lv,cap=H.xpLevel(),H.levelCap()
    if not g or g.kind~="Level" or g.n<=0 or not lv or g.n>lv then return end
    g.n=(cap and lv>=cap or H.maxLevel()) and 0 or lv+1
end

---------------------------------------------------------------- The log of levels
local function newRun()
    local st=H.xpState()
    return {lv=H.xpLevel(),cap=st and st.cap or nil,secs=0,kills=0,xp=0}
end
-- What this hunt added since it began, or since the last level, goes to the level's total.
local function carry(s)
    local d=H.db
    local base=s.lvBase or {e=s.offset or 0,k=0,x=0}
    local kills=H.allKills(s)
    local run=d.levelRun
    if run then
        run.secs=run.secs+math.max(0,d.elapsed-base.e)
        run.kills=run.kills+math.max(0,kills-base.k)
        run.xp=run.xp+math.max(0,s.xp-base.x)
    end
    s.lvBase={e=d.elapsed,k=kills,x=s.xp}
end
-- A hunt begins. A level reached without HuntMaster starts a new run.
function H.xpBegin(s)
    local d,lv,st=H.db,H.xpLevel(),H.xpState()
    if st then s.lv0={lv=lv,pct=st.pct} end
    if lv and (not d.levelRun or d.levelRun.lv~=lv) then d.levelRun=newRun() end
end
-- A hunt is saved: its share of the level, and where the level stands at its end.
function H.xpArchive(s,r)
    carry(s)
    local st=H.xpState()
    r.lvBase=nil
    if s.lv0 then r.lv1={lv=H.xpLevel(),pct=st and st.pct or 0,gain=st and 100*s.xp/st.cap or nil} end
end
function H.levelUp(level)
    if not readable(level) or type(level)~="number" then return end
    local d=H.db
    reached=level
    if d.session and d.state~="setup" then carry(d.session) end
    local run=d.levelRun
    d.levelRun={lv=level,secs=0,kills=0,xp=0}
    if run and run.lv==level-1 and run.secs>=MINUTE then
        local e={lv=level,at=H.now(),secs=math.floor(run.secs),kills=run.kills,xp=run.xp,
            share=run.cap and run.cap>0 and math.min(1,run.xp/run.cap) or nil}
        table.insert(d.levels,1,e)
        if d.settings.alertLevel then
            H.queueAlert("level",("Level %d! %s hunting, %s kill%s, %s XP/h."):format(level,H.shortTime(e.secs),
                H.group(e.kills),e.kills==1 and "" or "s",H.group(math.floor(e.xp*3600/e.secs))))
        end
    end
    if d.state=="running" then H.evaluate() end
    H.soon()
end
function H.levelPartly(e) return not e.share or e.share<PARTLY end
-- Once a second: the XP the level needs, for its share when it is done.
function H.levelTick()
    local d=H.db
    -- A hunt that was running when 5.4.0 came.
    if not d.levelRun and d.session and H.xpLevel() then d.levelRun=newRun() end
    local run=d.levelRun
    if not run or run.cap then return end
    local st=H.xpState()
    if st and st.lv==run.lv then run.cap=st.cap end
end
-- What a hunt did for the level: "+38.0% of level 23" or "level 23 → 24"; nil when unknown.
function H.levelText(r)
    local a,b=r.lv0,r.lv1
    if r==H.db.session then
        local st=H.xpState()
        b={lv=H.xpLevel(),pct=st and st.pct or 0,gain=st and 100*r.xp/st.cap or nil}
    end
    if not a or not b or not a.lv or not b.lv or (r.xp or 0)<=0 then return end
    if b.lv>a.lv then return "level "..a.lv.." → "..b.lv end
    if b.gain then return "+"..H.xpPct(b.gain).." of level "..b.lv end
end

---------------------------------------------------------------- The bar
-- Three shades: what you had, what this hunt added (panel only), and the rested XP ahead.
function H.makeXPBar(parent,h)
    local x=CreateFrame("Frame",nil,parent)
    x.barH=h
    local bg=x:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1,1,1,.08)
    local c=U.C.xp
    local function part(r,g,b,a)
        local t=x:CreateTexture(nil,"ARTWORK")
        t:SetColorTexture(r,g,b,a)
        t:Hide()
        return t
    end
    x.old,x.gain,x.rest=part(c[1],c[2],c[3],.9),part(.88,.8,1,1),part(c[1],c[2],c[3],.3)
    return x
end
function H.drawXPBar(x,st,w,gained)
    x:SetSize(w,x.barH)
    local at=0
    local function put(t,to)
        to=math.floor(math.max(at,math.min(w,to))+.5)
        t:SetShown(to>at)
        if to>at then
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT",x,"TOPLEFT",at,0)
            t:SetSize(to-at,x.barH)
            at=to
        end
    end
    if not st then for _,t in ipairs({x.old,x.gain,x.rest}) do t:Hide() end return end
    gained=math.min(st.cur,gained or 0)
    put(x.old,w*(st.cur-gained)/st.cap)
    put(x.gain,w*st.cur/st.cap)
    put(x.rest,st.pool>0 and w*(st.cur+st.pool)/st.cap or 0)
end
-- The first of these texts that fits into w, or the last one, set on t. Returns which.
function H.fitText(t,w,...)
    local n=select("#",...)
    for i=1,n do
        t:SetText((select(i,...)))
        local fn=t.GetUnboundedStringWidth or t.GetStringWidth
        local wide=fn and fn(t)
        if i==n or not wide or wide<=w then return i end
    end
end

---------------------------------------------------------------- The hover panel
-- Everything the panel shows: rows are {left, right, kind}, kind "head", "dim", "warn" or nil.
function H.xpPanelData()
    local d=H.db
    local s=d.session
    if not s then return end
    local st=H.xpState()
    local out={state=st,gained=s.lv0 and st and s.lv0.lv==st.lv and s.xp or st and math.min(s.xp,st.cur) or 0,rows={}}
    out.title=st and st.lv and ("Level "..st.lv) or "Experience"
    out.pct=st and H.xpPct(st.pct) or ""
    out.have=st and (H.group(st.cur).." / "..H.group(st.cap).." XP") or ""
    out.left=st and (H.group(st.left).." to go") or ""
    local function row(l,r,kind) out.rows[#out.rows+1]={l,r or "",kind} end
    local rate,levelIn,lasts=H.xpInfo()
    local kills=H.killsToLevel()
    if st and (levelIn or kills or st.pool>0) then
        row("This level",nil,"head")
        local count=kills and ("~"..H.group(kills).." kill"..(kills==1 and "" or "s"))
        if levelIn or count then
            row(st.lv and ("Level "..(st.lv+1).." in") or "Next level in",levelIn and (H.shortTime(levelIn)..(count and "  ("..count..")" or "")) or count)
        end
        if st.pool>0 then row("Rested",H.group(st.pool).." XP"..(lasts and ("  (~"..H.shortTime(lasts).." left)") or "")) end
    end
    if H.activeSecs(s)>=MINUTE then
        row("Speed",nil,"head")
        row("This hunt",H.group(math.floor(rate)).."/h")
        if H.paceReady() then row("Last 15 minutes",H.group(math.floor(H.pace("xp") or 0)).."/h") end
    end
    local text=H.levelText(s)
    row("This hunt","+"..H.group(s.xp).." XP","head")
    if text then row("Progress",text) end
    local quests=s.questXP or 0
    row("Kills",H.group(s.killXP or 0))
    if (s.rested or 0)>0 then row("   of it rested bonus",H.group(s.rested),"dim") end
    if quests>0 then row("Quests",H.group(quests)) end
    local other=s.xp-(s.killXP or 0)-quests
    if other>0 then row("Other",H.group(other)) end
    if (s.questPaused or 0)>0 then row("Handed in while paused",H.group(s.questPaused).."  (not in XP/h)","dim") end
    local mobs=H.xpMobs(s,3)
    if #mobs>0 then
        row("Best XP mobs","per kill, per hour","head")
        for _,m in ipairs(mobs) do row(m.name,H.group(math.floor(m.each+.5)).."   ~"..H.num(m.hour).."/h") end
        for _,m in ipairs(mobs) do
            local was,is,lv=H.outleveled(m.id)
            if was then row(m.name.." outleveled",("%s → %s since level %d"):format(H.group(was),H.group(is),lv),"warn") end
        end
    end
    local rep=H.repList(s)
    if #rep>0 then
        row("Reputation",nil,"head")
        for _,x in ipairs(rep) do
            row(x.name,(x.n>0 and "+" or "-")..H.group(math.abs(x.n))
                ..(x.perHour and ("  ("..(x.perHour>0 and "+" or "-")..H.group(math.floor(math.abs(x.perHour)+.5)).."/h)") or ""))
        end
    end
    return out
end
local W,PAD=300,12
local p
local function build()
    p=CreateFrame("Frame","HuntMasterXPPanel",UIParent,"BackdropTemplate")
    H.xpPanelFrame=p
    p:SetFrameStrata("TOOLTIP")
    p:SetClampedToScreen(true)
    p:EnableMouse(false)
    U.skin(p,"bg","line")
    p:SetBackdropColor(U.C.bg[1],U.C.bg[2],U.C.bg[3],.98)
    p.title=U.at(U.text(p,"normal","text"),p,PAD,11)
    p.pct=U.right(U.text(p,"big","xp","RIGHT"),p,PAD,9)
    p.bar=U.at(H.makeXPBar(p,12),p,PAD,31)
    p.have=U.at(U.text(p,"small","text"),p,PAD,48)
    p.left=U.right(U.text(p,"small","dim","RIGHT"),p,PAD,48)
    p.rows={}
    p:Hide()
end
local COLORS={head="accent",dim="dim",warn="warn"}
local function draw()
    local data=H.xpPanelData()
    if not data then p:Hide() return end
    p.data=data
    p.title:SetText(data.title)
    p.pct:SetText(data.pct)
    p.have:SetText(data.have)
    p.left:SetText(data.left)
    p.bar:SetShown(data.state~=nil)
    H.drawXPBar(p.bar,data.state,W-2*PAD,data.gained)
    local y=data.state and 64 or 30
    for i=1,math.max(#data.rows,#p.rows) do
        local e,r=data.rows[i],p.rows[i]
        if e and not r then
            r={l=U.text(p,"small","text"),r=U.text(p,"small","text","RIGHT")}
            p.rows[i]=r
        end
        r.l:SetShown(e~=nil)
        r.r:SetShown(e~=nil)
        if e then
            local head=e[3]=="head"
            if head then y=y+6 end
            r.l:SetText(head and e[1]:upper() or e[1])
            r.r:SetText(e[2])
            U.color(r.l,COLORS[e[3]] or "dim")
            U.color(r.r,head and "dim" or COLORS[e[3]] or "text")
            U.at(r.l,p,PAD+(head and 0 or 6),y)
            U.right(r.r,p,PAD,y)
            -- A long name gives way to the numbers.
            local wide=r.r.GetStringWidth and r.r:GetStringWidth() or 0
            r.l:SetWidth(W-2*PAD-12-wide)
            y=y+15
        end
    end
    p:SetSize(W,y+8)
end
function H.xpPanelShow(owner)
    if not H.db.session then return end
    if not p then build() end
    p.owner=owner
    p:ClearAllPoints()
    p:SetPoint("BOTTOMLEFT",owner,"TOPRIGHT",0,0)
    draw()
    p:Show()
end
-- With an owner, only when the panel is that line's.
function H.xpPanelHide(owner)
    if p and (not owner or p.owner==owner) then p:Hide() p.owner=nil end
end
-- Live while it is open; gone with the line it belongs to.
function H.xpPanelUpdate()
    if not p or not p.owner then return end
    if p.owner:IsVisible()==false or H.maxLevel() then H.xpPanelHide() return end
    draw()
end
