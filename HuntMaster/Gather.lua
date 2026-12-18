local _,H=...
-- Gathering: herb and ore nodes, skinning and fishing. A node is one object or corpse
-- gathered once; its items are kept per node type (key) in session.nodes:
--   "o<objectID>" an herb, vein or fishing pool, "m<npcID>" a corpse skinned (or
--   gathered), "fishing" open water.
local function readable(v) return v~=nil and (not issecretvalue or not issecretvalue(v)) end
local TRADE_GOODS=7
-- Trade Goods subclasses: 9 Herb, 7 Metal & Stone, 6 Leather.
local KIND={[9]="herb",[7]="ore",[6]="skin"}
H.KINDS={"herb","ore","skin","fish"}
H.KIND_LABEL={herb="Herb",ore="Ore",skin="Skin",fish="Fish"}
local OBJECT="^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"

function H.gatherClass(id)
    if not id or not (C_Item and C_Item.GetItemInfoInstant) then return end
    local _,_,_,_,_,class,sub=C_Item.GetItemInfoInstant(id)
    if readable(class) and class==TRADE_GOODS and readable(sub) then return KIND[sub] end
end
function H.objectID(guid)
    if type(guid)=="string" and readable(guid) then return guid:match(OBJECT) end
end
-- What a loot source is: a node {key,kind}, or nil for mob loot and chests.
function H.gatherNode(guid,g,fishing,seen,cast)
    local S=H.db.settings
    if not S.gather then return end
    local kind=(g.classes.herb and "herb") or (g.classes.ore and "ore") or (g.classes.skin and "skin")
    local obj=H.objectID(guid)
    if obj then
        if fishing then return {key="o"..obj,kind="fish"} end
        if kind=="herb" or kind=="ore" then return {key="o"..obj,kind=kind} end
        return
    end
    local npc=H.id(guid)
    if npc then
        -- Skinning or gathering: a corpse looted before, or one opened right after a gathering
        -- cast that holds only leather, herbs or ore. A rock elemental's first loot of only
        -- stone is still that mob's drop.
        if not kind or not (seen or (cast and not g.money and not g.other)) then return end
        if kind=="skin" and not S.gatherSkin then return end
        return {key="m"..npc,kind=kind}
    end
    if fishing then return {key="fishing",kind="fish"} end
end
-- One node gathered: counts it and advances node goals.
function H.gathered(node)
    local d=H.db
    local s=d.session
    s.nodes=s.nodes or {}
    local x=s.nodes[node.key]
    if not x then
        x={key=node.key,kind=node.kind,n=0,items={}}
        s.nodes[node.key]=x
    end
    x.n=x.n+1
    H.notePosition(s)
    for _,g in ipairs(d.items) do
        if g.nodes and (g.nodes=="any" or g.nodes==node.kind) then
            local old=g.n
            g.n=g.n+1
            H.bumped(g,old)
        end
    end
    if d.state=="running" then H.evaluate() end
    H.dropReset()
    H.soon()
end

---------------------------------------------------------------- Names
function H.nodeLabel(key,x)
    local Sh=H.shared
    local name=Sh and Sh.nodeNames and Sh.nodeNames[key]
    if name then return name end
    if key=="fishing" then return "Fishing" end
    local npc=key:match("^m(%d+)$")
    if npc then return H.nameOf(npc)..((x and x.kind=="skin") and " (skinned)" or " (gathered)") end
    -- The node's main item: "Copper Ore node".
    local best,most
    for k,q in pairs(x and x.items or {}) do
        if not most or q>most then best,most=k,q end
    end
    local iid=best and H.itemOf(best)
    return iid and (H.itemLabel(iid).." node") or ((x and H.KIND_LABEL[x.kind] or "Gathering").." node")
end

---------------------------------------------------------------- Session totals
-- {nodes, kinds={herb=n...}, value, list=sorted node types}
function H.gatherStats(s,v)
    local out={nodes=0,kinds={},value=0,list={}}
    if not s or not s.nodes then return out end
    v=v or H.value(s)
    for key,x in pairs(s.nodes) do
        local worth=0
        for k,q in pairs(x.items) do
            local line=v.lines[k]
            worth=worth+(line and (line.net or line.price) or 0)*q
        end
        out.nodes=out.nodes+x.n
        out.kinds[x.kind]=(out.kinds[x.kind] or 0)+x.n
        out.value=out.value+worth
        out.list[#out.list+1]={key=key,x=x,value=worth,each=x.n>0 and worth/x.n or 0}
    end
    table.sort(out.list,function(a,b)
        if a.x.n~=b.x.n then return a.x.n>b.x.n end
        return a.key<b.key
    end)
    return out
end
function H.kindsText(st,sep)
    local parts={}
    for _,k in ipairs(H.KINDS) do
        if (st.kinds[k] or 0)>0 then parts[#parts+1]=H.KIND_LABEL[k].." "..H.group(st.kinds[k]) end
    end
    return table.concat(parts,sep or "  •  ")
end
-- The gathering line shows after the first gather (Auto), always, or never.
function H.gatherShown(s)
    local S=H.db.settings
    if not S.gather or S.gatherLine=="Off" then return false end
    if S.gatherLine=="Always" then return true end
    return s and s.nodes and next(s.nodes)~=nil or false
end
function H.gatherTip(tip)
    local d=H.db
    local s=d.session
    if not s then return end
    local v=H.value(s)
    local st=H.gatherStats(s,v)
    local secs=H.activeSecs(s)
    local function line(label,value,c) c=c or {1,1,1} tip:AddDoubleLine(label,value,.8,.8,.8,c[1],c[2],c[3]) end
    tip:SetText("Gathering",1,1,1)
    line("This hunt",H.group(st.nodes).." node"..(st.nodes==1 and "" or "s"))
    if secs>=60 then line("Per active hour",H.num(st.nodes*3600/secs)) end
    line("Value",H.coins(st.value),{1,.84,.3})
    if st.nodes>0 then line("Per node",H.coins(st.value/st.nodes),{1,.84,.3}) end
    if #st.list>0 then tip:AddLine(" ") end
    for i=1,math.min(6,#st.list) do
        local e=st.list[i]
        local items=0
        for _,q in pairs(e.x.items) do items=items+q end
        line(H.nodeLabel(e.key,e.x),H.group(e.x.n).."  •  "..("%.1f"):format(items/math.max(1,e.x.n)).." each  •  "..H.short(e.each).."/node",{.8,.8,.8})
    end
    local best
    for _,e in ipairs(st.list) do if not best or e.each>best.each then best=e end end
    if best and #st.list>1 then line("Best",H.nodeLabel(best.key,best.x),{.4,.85,.45}) end
    tip:AddLine("Settings → Gathering turns this line and counting on or off.",.56,.6,.66,true)
end

---------------------------------------------------------------- Saved nodes and tooltips
-- Everything known about a node type: saved hunts plus the running one.
function H.nodeInfo(key)
    local m=H.shared and H.shared.nodes and H.shared.nodes[key]
    local s=H.liveSession()
    local k=s and s.nodes and s.nodes[key]
    if not m and not k then return end
    local out={key=key,kind=(k and k.kind) or m.kind,n=0,items={}}
    if m then
        out.n,out.tn,out.secs=m.n,m.tn,m.secs
        for iid,q in pairs(m.items) do out.items[iid]=q end
    end
    if k then
        out.n=out.n+k.n
        out.tn,out.secs=(out.tn or 0)+k.n,(out.secs or 0)+H.activeSecs(s)
        for key2,q in pairs(k.items) do
            local iid=H.itemOf(key2)
            if iid then out.items[iid]=(out.items[iid] or 0)+q end
        end
    end
    return out
end
-- Nodes of one type you gather per active hour, over the hunts that had any. Nil until
-- RATED of them are timed.
local RATED=5
function H.nodeRate(key)
    local info=H.nodeInfo(key)
    if not info or (info.tn or 0)<RATED or (info.secs or 0)<60 then return end
    return info.tn*3600/info.secs
end
-- Loot value of one node at today's prices.
function H.nodeWorth(info)
    local value=0
    for iid,q in pairs(info.items) do value=value+q*(H.itemWorth(iid) or 0) end
    return info.n>0 and value/info.n or 0
end
-- 2.4 per node, or 1 per 3 nodes.
function H.perNodeText(per)
    if per>=1 then return (("%.1f per node"):format(per):gsub("%.0 "," ")) end
    return (("1 per %.1f nodes"):format(1/per):gsub("%.0 "," "))
end
-- Node types known to yield an item: {[itemID]={[key]=true}}.
function H.nodeIndex()
    if H.byNode then return H.byNode end
    local idx={}
    for key,m in pairs(H.shared and H.shared.nodes or {}) do
        for iid in pairs(m.items) do
            idx[iid]=idx[iid] or {}
            idx[iid][key]=true
        end
    end
    H.byNode=idx
    return idx
end
function H.nodeTip(tip,key)
    local info=H.nodeInfo(key)
    if not info or info.n<=0 then return false end
    local list,value={},0
    for iid,q in pairs(info.items) do
        list[#list+1]={id=iid,each=q/info.n}
        value=value+q*(H.itemWorth(iid) or 0)
    end
    table.sort(list,function(a,b) return a.each>b.each end)
    tip:AddDoubleLine("HuntMaster",H.group(info.n).." gathered"..(value>0 and ("  •  "..H.short(value/info.n).."/node") or ""),1,.8,.4,1,1,1)
    local out={}
    for i=1,math.min(3,#list) do out[#out+1]=H.itemLabel(list[i].id)..(" %.1f"):format(list[i].each) end
    if #out>0 then tip:AddLine(table.concat(out,"  •  ").." per node",.8,.8,.8) end
    return true
end
-- Node names come from object tooltips. A tooltip without a GUID is matched by its name:
-- the node gathered right after hovering it is the one it named.
local NAMED=10
local lastObject
H.objectTips=0
function H.lastObjectTip() return lastObject end
local function nodeByName(name)
    local best,most
    for key,n in pairs(H.shared and H.shared.nodeNames or {}) do
        local info=n==name and H.nodeInfo(key)
        if info and (not most or info.n>most) then best,most=key,info.n end
    end
    return best
end
-- A node was just gathered: the object hovered a moment ago names it.
function H.noteObject(key)
    local Sh=H.shared
    if not Sh or type(key)~="string" or not key:match("^o%d+$") or not lastObject then return end
    if GetTime()-lastObject.t<=NAMED and not lastObject.obj then Sh.nodeNames[key]=lastObject.name end
end
local function onObject(tooltip,data)
    local d=H.db
    if not d or tooltip~=GameTooltip or (tooltip.IsForbidden and tooltip:IsForbidden()) then return end
    local g=data and data.guid
    local obj=H.objectID(g)
    local line=data and data.lines and data.lines[1]
    local name=line and line.leftText
    if not readable(name) or type(name)~="string" or name=="" then name=nil end
    H.objectTips=H.objectTips+1
    lastObject=name and {name=name,obj=obj,t=GetTime(),type=data and data.type,guid=readable(g) and g or nil} or nil
    if H.debug then print("HuntMaster object tooltip",tostring(data and data.type),readable(g) and tostring(g) or "secret",tostring(name)) end
    local key=obj and ("o"..obj) or (name and nodeByName(name))
    if not key then return end
    -- Only nodes you gathered keep a name: never mailboxes, doors or chairs.
    if obj and name and H.shared and H.nodeInfo(key) then H.shared.nodeNames[key]=name end
    local S=d.settings
    if not S.nodeTips or (S.tipsHunting and d.state=="setup") then return end
    if H.nodeTip(tooltip,key) then tooltip:Show() end
end
H.onObjectTip=onObject
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Object then
    pcall(TooltipDataProcessor.AddTooltipPostCall,Enum.TooltipDataType.Object,onObject)
end

---------------------------------------------------------------- Type goals
-- Besides single items, an item goal can be any herb, ore or leather, or a number of nodes.
H.TYPE_GOALS={
    {id="any:herb",kind="herb",name="Any herb",icon="Interface\\Icons\\INV_Misc_Herb_07"},
    {id="any:ore",kind="ore",name="Any ore",icon="Interface\\Icons\\INV_Ore_Copper_01"},
    {id="any:skin",kind="skin",name="Any leather",icon="Interface\\Icons\\INV_Misc_LeatherScrap_03"},
    {id="nodes:herb",nodes="herb",name="Herb nodes",icon="Interface\\Icons\\Trade_Herbalism"},
    {id="nodes:ore",nodes="ore",name="Mining nodes",icon="Interface\\Icons\\Trade_Mining"},
    {id="nodes:any",nodes="any",name="Nodes (any)",icon="Interface\\Icons\\INV_Misc_Bag_10"},
}
function H.isTypeGoal(g) return g.kind~=nil or g.nodes~=nil end
function H.goalIcon(g)
    for _,t in ipairs(H.TYPE_GOALS) do if t.id==g.id then return t.icon end end
    return H.U.itemIcon(g.id)
end
-- What this hunt already has toward a goal (used when a goal is added mid-hunt).
function H.goalCount(g)
    local s=H.db.session
    if not s or H.db.state=="setup" then return 0 end
    local n=0
    if g.nodes then
        for _,x in pairs(s.nodes or {}) do
            if g.nodes=="any" or x.kind==g.nodes then n=n+x.n end
        end
        return n
    end
    for _,item in pairs(s.loot) do
        if item.id==g.id or (g.kind and H.gatherClass(item.id)==g.kind) then n=n+item.n end
    end
    return n
end
function H.typeGoal(t,goal)
    return {id=t.id,item=true,kind=t.kind,nodes=t.nodes,name=t.name,goal=goal or 20,n=0,bags=false}
end
-- Gatherable items for the New Hunt picker: known from nodes, or in your bags.
function H.gatherables()
    local seen,list={},{}
    local function add(iid,source)
        if seen[iid] or not H.gatherClass(iid) then return end
        seen[iid]=true
        list[#list+1]={id=iid,kind=H.gatherClass(iid),source=source}
    end
    for _,m in pairs(H.shared and H.shared.nodes or {}) do
        for iid in pairs(m.items) do add(iid,"gathered") end
    end
    local s=H.liveSession()
    for _,item in pairs(s and s.loot or {}) do add(item.id,"this hunt") end
    local C=C_Container
    if C and C.GetContainerNumSlots and C.GetContainerItemID then
        for bag=0,(NUM_BAG_SLOTS or 4) do
            for slot=1,(C.GetContainerNumSlots(bag) or 0) do
                local iid=C.GetContainerItemID(bag,slot)
                if readable(iid) and iid then add(iid,"in bags") end
            end
        end
    end
    table.sort(list,function(a,b)
        if a.kind~=b.kind then return a.kind<b.kind end
        return H.itemLabel(a.id)<H.itemLabel(b.id)
    end)
    return list
end
