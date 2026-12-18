local _,H=...
-- World map pins: your farming spots (a coin sized by value per hour), the spawns of the
-- running hunt's targets, and the spawns of the mob picked in the Planner. Pins are shown
-- only on the map they belong to. H.mapPins builds the list; the provider draws it.
local TEMPLATE="HuntMasterPinTemplate"
local MAX_PINS=300
local PIN_SCALE=1.5
local COIN="Interface\\MoneyFrame\\UI-GoldIcon"
local DOT="Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local COLORS={target={.45,.85,.55},preview={1,.76,.3}}
local FRAME_LEVEL="PIN_FRAME_LEVEL_AREA_POI"

-- The mob shown by the Planner's Map button: {id, name}.
function H.setPreview(id,name)
    H.preview=id and {id=id,name=name} or nil
    H.mapRefresh()
end

-- Mobs whose spawns the running hunt shows: its targets (not every mob a Free hunt
-- picked up) and the best source of each item goal.
local function targets()
    local d=H.db
    local out,seen={},{}
    local function add(id,name)
        if id and not seen[id] then seen[id]=true out[#out+1]={id=id,name=name} end
    end
    for _,m in ipairs(d.mobs) do if not m.free then add(m.id,m.name) end end
    for _,g in ipairs(d.items) do
        if not H.isTypeGoal(g) then
            local b=H.dropInfo(g).best
            if b then add(b.id,b.name) end
        end
    end
    return out
end
-- Every pin for one map: {kind="spot"|"target"|"preview", x, y (percent), size, ...}.
function H.mapPins(map)
    local d=H.db
    local S=d.settings
    local out={}
    local function full() return #out>=MAX_PINS end
    local function spawns(kind,id,name,size)
        local m=H.spawnsOf(id)
        local points=m and m.spawns[map]
        if not points then return end
        for i=1,#points-1,2 do
            if full() then return end
            out[#out+1]={kind=kind,map=map,x=points[i],y=points[i+1],size=size,id=id,name=name or m.name}
        end
    end
    if S.mapPreview and H.preview then spawns("preview",H.preview.id,H.preview.name,1) end
    if S.mapSpots then
        local list=H.spots(map)
        local top=list[1] and H.spotRates(list[1]) or 0
        for _,spot in ipairs(list) do
            if full() then break end
            local v=H.spotRates(spot)
            out[#out+1]={kind="spot",x=spot.x,y=spot.y,size=.8+(top>0 and .6*v/top or 0),spot=spot}
        end
    end
    if S.mapTargets and d.state~="setup" then
        for _,t in ipairs(targets()) do
            if not (H.preview and H.preview.id==t.id) then spawns("target",t.id,t.name,.6) end
        end
    end
    return out
end

---------------------------------------------------------------- Pins
HuntMasterPinMixin=CreateFromMixins and MapCanvasPinMixin and CreateFromMixins(MapCanvasPinMixin) or {}
local P=HuntMasterPinMixin
function P:OnAcquired(data,x,y)
    self.data=data
    if self.UseFrameLevelType then self:UseFrameLevelType(FRAME_LEVEL,data.kind=="spot" and 1 or 0) end
    local icon=self.Icon
    if data.kind=="spot" then
        icon:SetTexture(COIN)
        icon:SetVertexColor(1,1,1)
        self:SetSize(16,16)
    else
        local c=COLORS[data.kind]
        icon:SetTexture(DOT)
        icon:SetVertexColor(c[1],c[2],c[3])
        self:SetSize(12,12)
    end
    self.factor=data.size or 1
    self:SetPosition(x,y)
    self:ApplyCurrentScale()
end
function P:ApplyCurrentScale()
    local map=self.GetMap and self:GetMap()
    local canvas=map and map.GetCanvasScale and map:GetCanvasScale()
    if not canvas or canvas<=0 then return end
    local scale=PIN_SCALE*(self.factor or 1)/canvas
    if map.GetGlobalPinScale then scale=scale*map:GetGlobalPinScale() end
    self:SetScale(scale)
    if self.ApplyCurrentPosition then self:ApplyCurrentPosition() end
end
-- Hover text for a pin's data, for the tooltip and the tests.
function H.pinTip(tip,data)
    local dim={.56,.6,.66}
    if data.kind=="spot" then
        local spot=data.spot
        local name=H.spotName(spot)
        local v,xp,k=H.spotRates(spot)
        tip:SetText(name,1,1,1)
        if spot.zone then tip:AddLine(spot.zone,dim[1],dim[2],dim[3]) end
        tip:AddDoubleLine("Value",H.short(v).."/h",.8,.8,.8,1,.84,.3)
        if xp>0 then tip:AddDoubleLine("XP",H.num(xp).."/h",.8,.8,.8,1,1,1) end
        tip:AddDoubleLine("Kills",H.num(k).."/h",.8,.8,.8,1,1,1)
        tip:AddDoubleLine("Hunts",H.group(spot.hunts).."  •  "..H.duration(spot.seconds),.8,.8,.8,1,1,1)
        if spot.last then tip:AddDoubleLine("Last",H.ago(H.now()-spot.last),.8,.8,.8,1,1,1) end
        if spot.char then tip:AddDoubleLine("Best by",H.charName(spot.char),.8,.8,.8,1,1,1) end
        if spot.guess then tip:AddLine("Place estimated from its main mob: these hunts noted no position.",dim[1],dim[2],dim[3],true) end
        tip:AddLine(" ")
        tip:AddLine((spot.config and "Click: load this spot's best hunt into New Hunt. " or "").."Right-click: waypoint.",dim[1],dim[2],dim[3],true)
    else
        local a=H.mobAbout(data.id)
        tip:SetText(data.name or H.dbName(data.id) or "?",1,1,1)
        if a.level then tip:AddLine("Level "..a.level..(a.elite and "  elite" or ""),dim[1],dim[2],dim[3]) end
        tip:AddLine(data.kind=="preview" and "Picked in the Planner." or "A target of this hunt.",dim[1],dim[2],dim[3])
        tip:AddLine("Click: waypoint.",dim[1],dim[2],dim[3])
    end
end
function P:OnMouseEnter()
    if not GameTooltip or not self.data then return end
    GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
    H.pinTip(GameTooltip,self.data)
    GameTooltip:Show()
end
function P:OnMouseLeave() if GameTooltip then GameTooltip:Hide() end end
-- Spot: left loads its preset (only while no hunt runs), right sets a waypoint. Dots: waypoint.
function H.pinClick(data,button)
    local d=H.db
    if data.kind=="spot" then
        local spot=data.spot
        if button~="RightButton" and spot.config then
            if d.state~="setup" then H.say("Stop the running hunt first, then load this spot.") return end
            H.loadPreset(spot.config)
            H.say("Loaded "..H.spotName(spot).." into New Hunt.")
            if H.setup then H.setup:Show() end
            if H.refresh then H.refresh() end
            return
        end
        H.waypoint(spot.map,spot.x,spot.y,H.spotName(spot))
    else
        H.waypoint(data.map,data.x,data.y,data.name)
    end
end
function P:OnClick(button) if self.data then H.pinClick(self.data,button) end end

---------------------------------------------------------------- Provider
local provider,added,signature
local function on()
    local S=H.db.settings
    return S.mapSpots or S.mapTargets or S.mapPreview
end
local function build()
    if provider or not (CreateFromMixins and MapCanvasDataProviderMixin) then return provider end
    provider=CreateFromMixins(MapCanvasDataProviderMixin)
    function provider:RemoveAllData()
        local map=self:GetMap()
        if map then map:RemoveAllPinsByTemplate(TEMPLATE) end
    end
    function provider:RefreshAllData()
        self:RemoveAllData()
        local map=self:GetMap()
        if not map or not on() then return end
        local id=map:GetMapID()
        for _,p in ipairs(H.mapPins(id)) do map:AcquirePin(TEMPLATE,p,p.x/100,p.y/100) end
    end
    return provider
end
-- Adds the provider once the world map exists.
function H.mapInit()
    if added or not WorldMapFrame or not WorldMapFrame.AddDataProvider then return end
    if not build() then return end
    WorldMapFrame:AddDataProvider(provider)
    added=true
end
function H.mapRefresh()
    signature=nil
    if added and WorldMapFrame:IsShown() then provider:RefreshAllData() end
end
-- Once a second: redraw when what the pins show has changed while the map is open.
function H.mapTick()
    if not added then H.mapInit() return end
    if not WorldMapFrame:IsShown() then return end
    local d=H.db
    local S=d.settings
    local spots=H.shared and H.shared.spots or {}
    local sig=table.concat({d.state,#d.mobs,#d.items,#spots,H.preview and H.preview.id or "",
        tostring(S.mapSpots),tostring(S.mapTargets),tostring(S.mapPreview),tostring(S.useDatabase)},"|")
    if sig~=signature then
        signature=sig
        provider:RefreshAllData()
    end
end
-- Opens the world map on a map. In combat it waits for the fight to end.
local after
function H.openMap(map)
    if not map then return end
    if InCombatLockdown and InCombatLockdown() then
        after=map
        H.say("The map opens after combat.")
        return
    end
    after=nil
    if OpenWorldMap then OpenWorldMap(map)
    elseif C_Map and C_Map.OpenWorldMap then C_Map.OpenWorldMap(map) end
    H.mapRefresh()
end
function H.mapAfterCombat()
    if after then H.openMap(after) end
end
-- Opens the world map on a mob's (or node's) main map with its spawns shown.
function H.showOnMap(id,name)
    -- A corpse you skin lives where its mob does.
    id=tostring(id):match("^m(%d+)$") or id
    local m=H.spawnsOf(id)
    local c=H.camp(id)
    local map=(c and c.map) or (m and m.map)
    if not map then H.say("No known place for "..(name or "that")..".") return end
    H.setPreview(id,name)
    H.openMap(map)
end
