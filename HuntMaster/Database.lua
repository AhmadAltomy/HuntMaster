local _,H=...
-- LibForeverData (shipped with Polestar), read only when the player has it installed:
-- which mobs drop an item and how often, mob levels, ranks and spawn points. Its data is
-- GPL, so HuntMaster never ships or saves any of it: everything here lives in memory.
local ITEMS_PER_STEP=1000 -- about 12 ms of work a frame
local MOBS_PER_STEP=400
local AUTO_DELAY=15 -- seconds after login before database tooltips build the index
local DUNGEON=4 -- Enum.UIMapType.Dungeon
local EMPTY={}
local function readable(v) return v~=nil and (not issecretvalue or not issecretvalue(v)) end

local function lib()
    local d=H.db
    local L=LibForeverData
    if not d or not d.settings.useDatabase or type(L)~="table" or L.api~=1 or type(L.Get)~="function" then return end
    return L
end
H.lfd=lib
function H.dbVersion() local L=lib() return L and L.version end

-- NPC IDs are strings in HuntMaster (from GUIDs) and numbers in the database.
local function read(L,iid)
    local ok,it=pcall(L.Get,"item",iid)
    if not ok or type(it)~="table" or it.questItem then return end
    local list
    for _,src in ipairs(it.sources or EMPTY) do
        if src.kind=="npc" and src.id and type(src.chance)=="number" and src.chance>0 then
            list=list or {}
            list[#list+1]={id=tostring(src.id),chance=math.min(1,src.chance/100)}
        end
    end
    if not list then return end
    table.sort(list,function(a,b)
        if a.chance~=b.chance then return a.chance>b.chance end
        return a.id<b.id
    end)
    return list,it.name
end
local drops={}
-- The mobs that drop an item, most likely first: { {id=npcID,chance=0..1}, ... }.
function H.dbDrops(iid)
    local L=lib()
    if not L or type(iid)~="number" then return EMPTY end
    local c=drops[iid]
    if c==nil then
        c=read(L,iid) or EMPTY
        drops[iid]=c
    end
    return c
end

local mobs={}
local function mainMap(spawns)
    local best,n
    for map,points in pairs(spawns or EMPTY) do
        if not n or #points>n or (#points==n and map<best) then best,n=map,#points end
    end
    return best
end
local function mapType(map)
    local info=map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    return info and info.mapType
end
-- A mob's levels, rank (0 normal, 1 elite, 2 rare elite, 3 boss, 4 rare), spawns per map
-- in percent, its main map and whether it lives in a dungeon.
function H.dbMob(id)
    local L=lib()
    local n=tonumber(id)
    if not L or not n then return end
    local c=mobs[n]
    if c==nil then
        local ok,m=pcall(L.Get,"npc",n)
        if ok and type(m)=="table" then
            c={name=m.name,min=m.minLevel,max=m.maxLevel,rank=m.rank or 0,spawns=m.spawns or {}}
            c.map=mainMap(c.spawns)
            c.dungeon=c.map~=nil and mapType(c.map)==DUNGEON
            c.rare=c.rank==2 or c.rank==4
        else c=false end
        mobs[n]=c
    end
    return c or nil
end
function H.dbName(id)
    local m=H.dbMob(id)
    return m and m.name
end
function H.mapName(map)
    local info=map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    local name=info and info.name
    return readable(name) and name or nil
end

---------------------------------------------------------------- Index
-- Mob → items (for tooltips and Best farms) and item names (for search), built a slice
-- per frame so opening the Plan tab never stalls the game.
local index,build
local delay=AUTO_DELAY
function H.dbStart()
    local L=lib()
    if not L or index or build then return end
    local ok,ids=pcall(L.Ids,"item")
    if not ok or type(ids)~="table" then return end
    build={ids=ids,i=1,npcs={},names={},list={},j=1}
end
function H.dbStep(dt)
    if not build then
        if index or delay<=0 then return end
        delay=delay-(dt or 0)
        if delay<=0 and H.db and H.db.settings.tipDatabase then H.dbStart() end
        return
    end
    local L=lib()
    if not L then build=nil return end
    local ids=build.ids
    if build.i<=#ids then
        local last=math.min(#ids,build.i+ITEMS_PER_STEP-1)
        for k=build.i,last do
            local iid=ids[k]
            local list,name=read(L,iid)
            drops[iid]=list or EMPTY
            if list then
                if type(name)=="string" then build.names[#build.names+1]={id=iid,name=name,low=name:lower()} end
                for _,x in ipairs(list) do
                    local t=build.npcs[x.id]
                    if not t then
                        t={}
                        build.npcs[x.id]=t
                        build.list[#build.list+1]=x.id
                    end
                    t[iid]=x.chance
                end
            end
        end
        build.i=last+1
        if H.planProgress then H.planProgress() end
        return
    end
    -- Then each mob once, so Best farms can filter by level without more lookups.
    local list=build.list
    local last=math.min(#list,build.j+MOBS_PER_STEP-1)
    for k=build.j,last do H.dbMob(list[k]) end
    build.j=last+1
    if H.planProgress then H.planProgress() end
    if build.j>#list then
        index={npcs=build.npcs,names=build.names,list=list}
        build=nil
        H.dropReset()
        if H.planReady then H.planReady() end
    end
end
-- ready, share done (0..1), started.
function H.dbProgress()
    if index then return true,1,true end
    if not build then return false,0,false end
    local total=#build.ids+math.max(1,#build.list)
    return false,((build.i-1)+(build.j-1))/total,true
end
function H.dbReady() return index~=nil and lib()~=nil end
-- What a mob drops by the database: {[itemID]=chance}, once the index is ready.
function H.dbLoot(id)
    if not index or not lib() then return end
    return index.npcs[tostring(id)]
end
function H.dbMobs()
    if not index or not lib() then return EMPTY end
    return index.list
end
-- Items with known mob sources whose name contains text.
function H.dbSearch(text,limit)
    local out={}
    if not index or not lib() or type(text)~="string" or #text<3 then return out end
    local low=text:lower()
    for _,x in ipairs(index.names) do
        if x.low:find(low,1,true) then
            out[#out+1]={id=x.id,name=x.name}
            if #out>=(limit or 30) then break end
        end
    end
    return out
end
-- For tests and when the setting changes: forget every cached answer.
function H.dbReset()
    drops,mobs,index,build={},{},nil,nil
    delay=AUTO_DELAY
end

---------------------------------------------------------------- Tooltips
-- A mob no saved hunt knows: its database drops, valued at today's prices.
function H.dbTip(tip,id,full)
    local S=H.db.settings
    if not S.tipDatabase then return false end
    local loot=H.dbLoot(id)
    if not loot then return false end
    local list,per={},0
    for iid,c in pairs(loot) do
        local w=H.itemWorth(iid) or 0
        per=per+c*w
        list[#list+1]={id=iid,chance=c,worth=c*w}
    end
    if #list==0 then return false end
    table.sort(list,function(a,b)
        if a.worth~=b.worth then return a.worth>b.worth end
        if a.chance~=b.chance then return a.chance>b.chance end
        return a.id<b.id
    end)
    local dim=H.U.C.dim
    tip:AddDoubleLine("HuntMaster",(per>0 and ("~"..H.short(per).."/kill  •  ") or "").."not killed yet",1,.8,.4,dim[1],dim[2],dim[3])
    local limit=full and 6 or (S.tipDrops or 3)
    if full then
        for i=1,math.min(limit,#list) do
            local x=list[i]
            tip:AddDoubleLine(H.itemLabel(x.id),H.pct(x.chance).."  db",.8,.8,.8,dim[1],dim[2],dim[3])
        end
    elseif limit>0 then
        local out={}
        for i=1,math.min(limit,#list) do out[#out+1]=H.itemLabel(list[i].id).." "..H.pct(list[i].chance) end
        tip:AddLine(table.concat(out,"  •  ").."  "..H.U.paint("dim","db"),.8,.8,.8)
    end
    return true
end
