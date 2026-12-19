local _,H=...
-- The next stops of a farm loop on the minimap: an amber dot for the next one, dim dots for
-- the two after it, held at the edge while they are out of view. Runs only during a loop.
local EVERY=.05
local SHOWN=3
local DOT="Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local SIZE={10,7,6}
local dots,f={}
local function readable(v) return v~=nil and (not issecretvalue or not issecretvalue(v)) end
-- Where a stop is on the minimap: right and up from its middle, as a part of its radius, and
-- whether it was out of view. east and north in yards; facing turns the map with you.
function H.miniPlace(east,north,radius,facing,square)
    local sin,cos=math.sin(facing),math.cos(facing)
    local x,y=(east*cos+north*sin)/radius,(north*cos-east*sin)/radius
    local far=square and math.max(math.abs(x),math.abs(y)) or math.sqrt(x*x+y*y)
    if far>.92 then return x*.92/far,y*.92/far,true end
    return x,y,false
end
local function hide() for _,t in ipairs(dots) do t:Hide() end end
local function place()
    local l=H.db.settings.loopMini and H.loopShown() and H.db.session.loop
    local wx,wy,_,continent
    if l and not l.held and UnitPosition then wx,wy,_,continent=UnitPosition("player") end
    if not readable(wx) or not readable(wy) then hide() return end
    local radius=C_Minimap and C_Minimap.GetViewRadius and C_Minimap.GetViewRadius()
    if not readable(radius) or radius<=0 then hide() return end
    local facing=0
    if C_CVar and C_CVar.GetCVarBool and C_CVar.GetCVarBool("rotateMinimap") then
        facing=GetPlayerFacing and GetPlayerFacing()
        facing=readable(facing) and facing or 0
    end
    local square=GetMinimapShape and GetMinimapShape()=="SQUARE"
    local i=l.i
    for k=1,SHOWN do
        local t=dots[k]
        local s=k<=#l.stops and l.stops[i]
        local w=s and H.loopWorld(l,s)
        if w and w[1]==continent then
            -- The world's x runs north and its y runs west.
            local x,y,out=H.miniPlace(wy-w[3],w[2]-wx,radius,facing,square)
            t:ClearAllPoints()
            t:SetPoint("CENTER",Minimap,"CENTER",x*Minimap:GetWidth()/2,y*Minimap:GetHeight()/2)
            t:SetAlpha((k==1 and 1 or .7)*(out and .6 or 1))
            t:Show()
        else t:Hide() end
        i=(i-1+l.dir)%#l.stops+1
    end
end
-- Once a second: starts and stops the dots with the loop.
function H.miniTick()
    local on=H.db.settings.loopMini and H.loopShown()
    if not on then
        if f and f:IsShown() then f:Hide() hide() end
        return
    end
    if not f then
        if not Minimap then return end
        f=CreateFrame("Frame",nil,Minimap)
        f:SetAllPoints(Minimap)
        for k=1,SHOWN do
            local t=f:CreateTexture(nil,"OVERLAY")
            t:SetTexture(DOT)
            if k==1 then t:SetVertexColor(1,.76,.3) else t:SetVertexColor(.75,.82,.9) end
            t:SetSize(SIZE[k],SIZE[k])
            dots[k]=t
        end
        local wait=0
        f:SetScript("OnUpdate",function(_,dt)
            wait=wait+dt
            if wait<EVERY then return end
            wait=0
            place()
        end)
    end
    if not f:IsShown() then f:Show() end
    place()
end
