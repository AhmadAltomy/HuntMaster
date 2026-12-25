local _,H=...
local U=H.U
-- The minute chart under the tracker's earnings line: one bar per active minute, for value,
-- XP or kills, with the hunt's average as a dashed line. Off unless the player turns it on.
local PLOT,HEIGHT=40,54   -- the bars, and the bars with their caption
local CUT=4               -- bars taller than this many averages are cut, so one drop never flattens the rest
local MEASURES={"Value","XP","Kills"}
local COLOR={Value="gold",XP="xp",Kills="text"}
H.CHART_H=HEIGHT

---------------------------------------------------------------- Numbers
-- A timeline block or a minute at today's prices: coins plus items.
function H.blockValue(b,v)
    local value=b.c or 0
    for key,n in pairs(b.loot or {}) do
        local q=v.lines[key]
        value=value+(q and (q.net or q.price) or 0)*n
    end
    return value
end
-- Its items, most valuable first: {key, q, worth}.
function H.blockItems(b,v)
    local out={}
    for key,n in pairs(b.loot or {}) do
        local q=v.lines[key]
        out[#out+1]={key=key,q=n,worth=(q and (q.net or q.price) or 0)*n}
    end
    table.sort(out,function(x,y) if x.worth~=y.worth then return x.worth>y.worth end return x.key<y.key end)
    return out
end
-- The measure picked; at the level cap there is no XP to show.
function H.chartMeasure()
    local m=H.db.settings.chartMeasure
    return (not COLOR[m] or (m=="XP" and H.maxLevel())) and "Value" or m
end
function H.chartNext()
    local now=H.chartMeasure()
    for i,m in ipairs(MEASURES) do
        if m==now then
            local to=MEASURES[i%#MEASURES+1]
            if to=="XP" and H.maxLevel() then to="Kills" end
            H.db.settings.chartMeasure=to
            return to
        end
    end
end
-- bars[i], oldest first: {v, now, ago, block}, or false before the hunt began. avg is per
-- minute over the whole hunt (nil in its first minute); top is what the full height stands for.
function H.chartData()
    local s=H.db.session
    if not s then return end
    local measure,n=H.chartMeasure(),H.db.settings.chartRange
    local secs=H.activeSecs(s)
    local v=H.value(s)
    local cur=math.floor(secs/60)+1
    local bars,max={},0
    for i=1,n do
        local m=cur-n+i
        local b=s.minutes and s.minutes[m]
        local x=0
        if b then x=measure=="Value" and H.blockValue(b,v) or measure=="XP" and b.xp or measure=="Kills" and b.k or 0 end
        bars[i]=m>=1 and {v=x,now=m==cur,ago=cur-m,block=b}
        max=math.max(max,x)
    end
    local all=measure=="Value" and v.total or measure=="XP" and s.xp or H.allKills(s)
    local avg=secs>=60 and all*60/secs or nil
    local top=max
    if avg and avg>0 then top=math.max(avg,math.min(max,avg*CUT)) end
    return {measure=measure,n=n,bars=bars,avg=avg,top=top,value=v}
end

---------------------------------------------------------------- Widget
local function amount(measure,x)
    if measure=="Value" then return H.short(math.floor(x+.5)) end
    if measure=="XP" then return H.group(math.floor(x+.5)).." XP" end
    return ("%.1f"):format(x).." kills"
end
local function texture(x,list,i,layer)
    local t=list[i]
    if not t then
        t=x.hit:CreateTexture(nil,layer)
        list[i]=t
    end
    return t
end
local function put(x,t,left,bottom,w,h)
    t:ClearAllPoints()
    t:SetPoint("BOTTOMLEFT",x.hit,"BOTTOMLEFT",left,HEIGHT-PLOT+bottom)
    t:SetSize(w,h)
    t:Show()
end
local function hideFrom(list,i) for k=i,#list do list[k]:Hide() end end
-- The bar under the mouse, in the frame's own scale.
local function under(x)
    local left,scale=x.hit:GetLeft(),x.hit:GetEffectiveScale()
    if not left or not scale or scale<=0 or not x.data then return end
    local at=(GetCursorPosition())/scale-left
    return math.max(1,math.min(x.data.n,math.floor(at/x.w*x.data.n)+1))
end
local function tip(x,i)
    local data=x.data
    local bar=data.bars[i]
    return function(t)
        local function line(k,v,c)
            c=U.C[c or "text"]
            t:AddDoubleLine(k,v,.8,.8,.8,c[1],c[2],c[3])
        end
        if not bar then t:SetText("Before this hunt",1,1,1)
        else
            t:SetText(bar.now and "This minute, so far" or bar.ago.." active minute"..(bar.ago==1 and "" or "s").." ago",1,1,1)
            local b=bar.block
            if b then
                line("Value",H.coins(H.blockValue(b,data.value)),"gold")
                if b.c>0 then line("Coins",H.coins(b.c)) end
                if b.k>0 then line("Kills",H.group(b.k)) end
                if b.xp>0 then line("XP",H.group(b.xp)) end
                local items,s=H.blockItems(b,data.value),H.db.session
                if #items>0 then t:AddLine(" ") end
                for k=1,math.min(3,#items) do
                    local it=s.loot[items[k].key]
                    line(U.itemName(it and it.link,items[k].key).."  x"..items[k].q,H.short(items[k].worth),"gold")
                end
            else t:AddLine("Nothing gained.",.8,.8,.8) end
        end
        t:AddLine("Click for value, XP or kills. Pauses are not counted. A white top means the bar is taller than shown.",.56,.6,.66,true)
    end
end
local function point(x)
    local i=under(x)
    x.at=i
    if not i then return end
    local a,b=math.floor((i-1)*x.w/x.data.n),math.floor(i*x.w/x.data.n)
    put(x,x.mark,a,0,math.max(1,b-a),PLOT)
    U.tooltip(x.hit,tip(x,i))
end
function H.drawChart(x)
    local data=H.chartData()
    if not data then return end
    x.data=data
    local c=U.C[COLOR[data.measure]]
    local gap=data.n>30 and 1 or 2
    local function tall(v) return data.top>0 and math.max(1,math.floor(math.min(1,v/data.top)*(PLOT-2)+.5)) or 1 end
    local cuts=0
    for i,bar in ipairs(data.bars) do
        local t=texture(x,x.bars,i,"ARTWORK")
        if not bar then t:Hide()
        else
            local a,b=math.floor((i-1)*x.w/data.n),math.floor(i*x.w/data.n)
            local w=math.max(1,b-a-gap)
            put(x,t,a,0,w,tall(bar.v))
            if bar.v>0 then t:SetColorTexture(c[1],c[2],c[3],bar.now and .5 or .9)
            else t:SetColorTexture(.3,.32,.4,1) end
            if bar.v>data.top then
                cuts=cuts+1
                local cap=texture(x,x.cuts,cuts,"OVERLAY")
                cap:SetColorTexture(1,1,1,1)
                put(x,cap,a,PLOT-3,w,3)
            end
        end
    end
    hideFrom(x.bars,data.n+1)
    hideFrom(x.cuts,cuts+1)
    local dashes=0
    if data.avg and data.avg>0 then
        local y=tall(data.avg)
        for left=0,x.w-4,8 do
            dashes=dashes+1
            local t=texture(x,x.dashes,dashes,"OVERLAY")
            t:SetColorTexture(1,1,1,.45)
            put(x,t,left,y,4,1)
        end
    end
    hideFrom(x.dashes,dashes+1)
    x.left:SetText(data.measure..", last "..data.n.." min")
    x.right:SetText(data.avg and ("avg "..amount(data.measure,data.avg).."/min") or "")
    if x.over then point(x) end
end
-- On a tracker row frame, so dragging and scrolling the tracker work over the chart too.
function H.makeChart(hit)
    local x={hit=hit,bars={},cuts={},dashes={},w=200}
    x.left=U.text(hit,"small","dim")
    x.left:SetPoint("BOTTOMLEFT",hit,"BOTTOMLEFT",0,0)
    x.right=U.text(hit,"small","dim","RIGHT")
    x.right:SetPoint("BOTTOMRIGHT",hit,"BOTTOMRIGHT",0,0)
    x.mark=hit:CreateTexture(nil,"BACKGROUND")
    x.mark:SetColorTexture(1,1,1,.14)
    x.mark:Hide()
    local function out()
        if not x.over then return end
        x.over,x.at=nil,nil
        hit:SetScript("OnUpdate",nil)
        x.mark:Hide()
        U.leave()
    end
    hit:RegisterForClicks("LeftButtonUp")
    hit:SetScript("OnEnter",function()
        x.over=true
        point(x)
        hit:SetScript("OnUpdate",function() if under(x)~=x.at then point(x) end end)
    end)
    hit:SetScript("OnLeave",out)
    hit:SetScript("OnHide",out)
    hit:SetScript("OnClick",function() H.chartNext() H.drawChart(x) if H.redraw then H.redraw() end end)
    hit:Hide()
    return x
end
function H.placeChart(x,parent,left,y,w)
    x.w=w
    U.at(x.hit,parent,left,y)
    x.hit:SetSize(w,HEIGHT)
end
