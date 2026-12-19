local _,H=...
-- Shared look: flat dark panels, 1px borders, one amber accent, small text buttons.
local U={}
H.U=U
local WHITE="Interface\\Buttons\\WHITE8X8"
U.WHITE=WHITE
local C={
    bg={.035,.04,.055,.94},header={.075,.085,.11,1},raised={.11,.12,.155,1},hover={.17,.18,.23,1},
    line={.2,.22,.28,1},accent={1,.76,.3,1},accentDim={.3,.22,.08,1},text={.92,.92,.94,1},
    dim={.56,.59,.66,1},good={.38,.86,.48,1},warn={1,.62,.26,1},bad={.95,.4,.35,1},gold={1,.84,.3,1},
    xp={.7,.55,1,1},
}
U.C=C
function U.hex(c) return ("|cff%02x%02x%02x"):format(c[1]*255,c[2]*255,c[3]*255) end
function U.paint(name,text) return U.hex(C[name])..tostring(text).."|r" end

local FLAT={bgFile=WHITE,edgeFile=WHITE,edgeSize=1}
function U.skin(f,bg,border)
    if not f.SetBackdrop then return end
    f:SetBackdrop(FLAT)
    bg,border=C[bg or "bg"],C[border or "line"]
    f:SetBackdropColor(bg[1],bg[2],bg[3],bg[4])
    f:SetBackdropBorderColor(border[1],border[2],border[3],border[4])
end
function U.at(w,parent,x,y)
    w:ClearAllPoints()
    w:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    return w
end
function U.right(w,parent,x,y)
    w:ClearAllPoints()
    w:SetPoint("TOPRIGHT",parent,"TOPRIGHT",-x,-y)
    return w
end

local fonts={small="GameFontHighlightSmall",normal="GameFontHighlight",title="GameFontNormal",
    big="GameFontNormalLarge",number="GameFontHighlightLarge"}
function U.text(parent,font,color,justify,width)
    local t=parent:CreateFontString(nil,"OVERLAY",fonts[font or "small"] or font)
    t:SetJustifyH(justify or "LEFT")
    t:SetWordWrap(false)
    if width then t:SetWidth(width) end
    if color then U.color(t,color) end
    return t
end
function U.color(t,name)
    local c=C[name] or C.text
    t:SetTextColor(c[1],c[2],c[3])
end

function U.tooltip(owner,lines)
    if not GameTooltip or not lines then return end
    GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
    if type(lines)=="function" then lines(GameTooltip)
    else
        if type(lines)=="string" then lines={lines} end
        GameTooltip:SetText(lines[1],1,1,1)
        for i=2,#lines do GameTooltip:AddLine(lines[i],.78,.8,.85,true) end
    end
    GameTooltip:Show()
end
local function leave() if GameTooltip then GameTooltip:Hide() end end
U.leave=leave

function U.paintButton(b)
    local on=not b.IsEnabled or b:IsEnabled()
    local bg=(b.selected or b.kind=="primary") and "accentDim" or (b.hot and on) and "hover" or "raised"
    local edge=(b.selected or b.kind=="primary" or (b.hot and on)) and "accent" or "line"
    if b.kind=="danger" and b.hot and on then edge="bad" end
    U.skin(b,bg,edge)
    if b.label then U.color(b.label,not on and "dim" or (b.selected or b.kind=="primary") and "accent" or "text") end
end
function U.button(parent,w,h,text,click,tip,kind)
    local b=CreateFrame("Button",nil,parent,"BackdropTemplate")
    b:SetSize(w,h)
    local fs=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    fs:SetPoint("CENTER",0,0)
    fs:SetWordWrap(false)
    b:SetFontString(fs)
    b.label,b.kind,b.tip=fs,kind,tip
    if text then b:SetText(text) end
    b:SetScript("OnClick",click)
    b:SetScript("OnEnter",function(self)
        self.hot=true
        U.paintButton(self)
        U.tooltip(self,self.tip)
    end)
    b:SetScript("OnLeave",function(self) self.hot=nil U.paintButton(self) leave() end)
    b:SetScript("OnEnable",U.paintButton)
    b:SetScript("OnDisable",U.paintButton)
    U.paintButton(b)
    return b
end
function U.select(b,on)
    b.selected=on and true or nil
    U.paintButton(b)
end
function U.enable(b,on)
    b:SetEnabled(on and true or false)
    U.paintButton(b)
end
function U.icon(parent,size,texture,click,tip)
    local b=CreateFrame("Button",nil,parent,"BackdropTemplate")
    b:SetSize(size,size)
    U.skin(b,"raised","line")
    local t=b:CreateTexture(nil,"ARTWORK")
    t:SetPoint("TOPLEFT",1,-1)
    t:SetPoint("BOTTOMRIGHT",-1,1)
    t:SetTexture(texture)
    t:SetTexCoord(.08,.92,.08,.92)
    b.texture,b.tip=t,tip
    b:SetScript("OnClick",click)
    b:SetScript("OnEnter",function(self) U.skin(self,"hover","accent") U.tooltip(self,self.tip) end)
    b:SetScript("OnLeave",function(self) U.skin(self,"raised","line") leave() end)
    return b
end
-- A row of buttons where exactly one is selected.
-- w: the width of every button, or a list with the width of each.
function U.segment(parent,w,h,options,get,set,tips)
    local g=CreateFrame("Frame",nil,parent)
    g.buttons={}
    local x=0
    for i,o in ipairs(options) do
        local bw=type(w)=="table" and w[i] or w
        local b=U.button(g,bw,h,o,function() set(o) g:refresh() end,tips and tips[o])
        b:SetPoint("TOPLEFT",g,"TOPLEFT",x,0)
        g.buttons[i]=b
        x=x+bw-1
    end
    g:SetSize(x+1,h)
    function g:refresh()
        local v=get()
        for i,o in ipairs(options) do U.select(self.buttons[i],o==v) end
    end
    return g
end
function U.bar(parent,w,h)
    local b=CreateFrame("StatusBar",nil,parent)
    b:SetSize(w,h)
    b:SetStatusBarTexture(WHITE)
    local bg=b:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1,1,1,.08)
    b:SetMinMaxValues(0,1)
    b:SetValue(0)
    return b
end
function U.fill(b,p)
    p=math.max(0,math.min(1,p or 0))
    b:SetValue(p)
    local c=p>=1 and C.good or C.accent
    b:SetStatusBarColor(c[1],c[2],c[3])
end
function U.input(parent,w,h,numeric,change)
    local e=CreateFrame("EditBox",nil,parent,"BackdropTemplate")
    e:SetSize(w,h)
    U.skin(e,"bg","line")
    e:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
    e:SetTextInsets(6,6,0,0)
    e:SetAutoFocus(false)
    if numeric then
        e:SetNumeric(true)
        e:SetMaxLetters(6)
        e:SetJustifyH("CENTER")
    end
    e:SetScript("OnEscapePressed",e.ClearFocus)
    e:SetScript("OnEnterPressed",e.ClearFocus)
    e:SetScript("OnEditFocusGained",function(self) U.skin(self,"bg","accent") end)
    e:SetScript("OnEditFocusLost",function(self) U.skin(self,"bg","line") end)
    e:SetScript("OnTextChanged",function(self,user)
        if user and change then change(numeric and (self:GetNumber() or 0) or (self:GetText() or "")) end
    end)
    return e
end
-- Set a number unless the player is typing in the box.
function U.number(e,v)
    if not e:HasFocus() then e:SetNumber(v or 0) end
end
function U.section(parent,text,x,y,w)
    local t=U.text(parent,"small","accent")
    U.at(t,parent,x,y)
    t:SetText(text:upper())
    local line=parent:CreateTexture(nil,"ARTWORK")
    line:SetColorTexture(C.line[1],C.line[2],C.line[3],1)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-(y+13))
    line:SetWidth(w)
    return t
end
function U.window(name,w,h,title)
    local f=CreateFrame("Frame",name,UIParent,"BackdropTemplate")
    f:SetSize(w,h)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    U.skin(f,"bg","line")
    -- Windows are opaque so a window behind never shows through.
    f:SetBackdropColor(C.bg[1],C.bg[2],C.bg[3],1)
    local head=CreateFrame("Frame",nil,f,"BackdropTemplate")
    head:SetPoint("TOPLEFT",f,"TOPLEFT",1,-1)
    head:SetPoint("TOPRIGHT",f,"TOPRIGHT",-1,-1)
    head:SetHeight(26)
    U.skin(head,"header","header")
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart",function() f:StartMoving() end)
    head:SetScript("OnDragStop",function() f:StopMovingOrSizing() end)
    local accent=head:CreateTexture(nil,"ARTWORK")
    accent:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],.7)
    accent:SetHeight(1)
    accent:SetPoint("BOTTOMLEFT",head,"BOTTOMLEFT",0,0)
    accent:SetPoint("BOTTOMRIGHT",head,"BOTTOMRIGHT",0,0)
    f.title=U.text(head,"title","accent",nil,w-200)
    U.at(f.title,head,10,7)
    f.title:SetText(title)
    f.close=U.button(head,20,18,"X",function() f:Hide() end,"Close (Esc)")
    U.right(f.close,head,4,4)
    f.head=head
    f:Hide()
    if name and UISpecialFrames then table.insert(UISpecialFrames,name) end
    return f
end
-- Row widgets scrolled with the mouse wheel over a data array. l:resize(width,count)
-- grows or shrinks the visible rows; cells anchored to both edges stretch with it.
function U.list(parent,count,height,width,build)
    local l=CreateFrame("Frame",nil,parent)
    l.rows,l.offset,l.data,l.count,l.height,l.width={},0,{},count,height,width
    local function make(i)
        local r=CreateFrame("Button",nil,l)
        r:SetSize(l.width-6,height)
        r:SetPoint("TOPLEFT",l,"TOPLEFT",0,-(i-1)*height)
        if i%2==0 then
            local z=r:CreateTexture(nil,"BACKGROUND")
            z:SetAllPoints()
            z:SetColorTexture(1,1,1,.025)
        end
        local hl=r:CreateTexture(nil,"BORDER")
        hl:SetAllPoints()
        hl:SetColorTexture(1,.76,.3,.08)
        hl:Hide()
        r.hl=hl
        r:RegisterForClicks("LeftButtonUp","RightButtonUp")
        r:SetScript("OnEnter",function(self)
            self.hl:Show()
            if self.enter then self.enter(self) end
        end)
        r:SetScript("OnLeave",function(self) self.hl:Hide() leave() end)
        r:SetScript("OnClick",function(self,button) if self.click then self.click(self,button) end end)
        build(r,i)
        l.rows[i]=r
        return r
    end
    for i=1,count do make(i) end
    local thumb=l:CreateTexture(nil,"OVERLAY")
    thumb:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],.5)
    thumb:SetWidth(3)
    l.thumb=thumb
    l.empty=U.text(l,"small","dim",nil,width-12)
    U.at(l.empty,l,6,6)
    l:SetSize(width,count*height)
    l:EnableMouseWheel(true)
    l:SetScript("OnMouseWheel",function(self,delta) self:scroll(-delta) end)
    function l:resize(w,n)
        n=math.max(1,math.min(40,math.floor(n)))
        self.width,self.count=w,n
        for i=#self.rows+1,n do make(i) end
        for _,r in ipairs(self.rows) do r:SetWidth(w-6) end
        self.empty:SetWidth(w-12)
        self:SetSize(w,n*height)
        self:scroll(0)
    end
    function l:scroll(n)
        local top=math.max(0,#self.data-self.count)
        self.offset=math.max(0,math.min(top,self.offset+(n or 0)))
        self:draw()
    end
    -- Keeps the scroll position across redraws; call l:top() to reset it.
    function l:set(data,render,empty)
        self.data,self.render=data,render
        self.empty:SetText(empty or "")
        self:scroll(0)
    end
    function l:top() self.offset=0 end
    function l:draw()
        if not self.render then return end
        for i,r in ipairs(self.rows) do
            local x=i<=self.count and self.data[self.offset+i] or nil
            r.value=x
            r:SetShown(x~=nil)
            if x~=nil then self.render(r,x,self.offset+i) end
        end
        self.empty:SetShown(#self.data==0)
        local n,rows=#self.data,self.count
        self.thumb:SetShown(n>rows)
        if n>rows then
            local h=rows*height
            local th=math.max(12,h*rows/n)
            self.thumb:SetHeight(th)
            self.thumb:ClearAllPoints()
            self.thumb:SetPoint("TOPRIGHT",self,"TOPRIGHT",0,-(h-th)*self.offset/(n-rows))
        end
    end
    return l
end
-- Column headers that sit on top of a list and stretch with it. Each column is
-- {x, width, justify, text, fromRight}.
function U.columns(list,cols)
    local out={}
    for i,c in ipairs(cols) do
        local t=U.text(list,"small","dim",c[3] or "LEFT",c[2])
        if c[5] then t:SetPoint("BOTTOMRIGHT",list,"TOPRIGHT",-(c[1]+6),3)
        else t:SetPoint("BOTTOMLEFT",list,"TOPLEFT",c[1],3) end
        t:SetText(c[4] or "")
        out[i]=t
    end
    return out
end
function U.cell(row,x,w,justify,font,color)
    local t=U.text(row,font or "small",color or "text",justify or "LEFT",w)
    t:SetPoint("LEFT",row,"LEFT",x,0)
    return t
end
-- Anchored to the row's right edge: stays aligned when the row stretches.
function U.rcell(row,x,w,justify,font,color)
    local t=U.text(row,font or "small",color or "text",justify or "RIGHT",w)
    t:SetPoint("RIGHT",row,"RIGHT",-x,0)
    return t
end
-- Fills the space between a left offset and a right inset.
function U.flex(row,x,right,font,color)
    local t=U.text(row,font or "small",color or "text","LEFT")
    t:SetPoint("LEFT",row,"LEFT",x,0)
    t:SetPoint("RIGHT",row,"RIGHT",-right,0)
    return t
end

-- Drag the bottom-right grip to resize. layout(w,h,done) runs while dragging and
-- once on release; the size is saved per key in HuntMasterDB.layout.
local GRIP="Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-"
function U.resizable(f,key,minW,minH,maxW,maxH,layout)
    local d=H.db
    f:SetResizable(true)
    if f.SetResizeBounds then f:SetResizeBounds(minW,minH,maxW,maxH)
    elseif f.SetMinResize then f:SetMinResize(minW,minH) f:SetMaxResize(maxW,maxH) end
    local g=CreateFrame("Button",nil,f)
    g:SetSize(14,14)
    g:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-2,2)
    g:SetNormalTexture(GRIP.."Up")
    g:SetHighlightTexture(GRIP.."Highlight")
    g:SetPushedTexture(GRIP.."Down")
    g:SetFrameLevel((f:GetFrameLevel() or 1)+20)
    g:SetScript("OnEnter",function(self) U.tooltip(self,{"Resize","Drag to resize. /hm reset layout restores the default size."}) end)
    g:SetScript("OnLeave",leave)
    g:SetScript("OnMouseDown",function()
        if g.locked then return end
        f.sizing=true
        f:StartSizing("BOTTOMRIGHT")
    end)
    g:SetScript("OnMouseUp",function()
        if not f.sizing then return end
        f:StopMovingOrSizing()
        f.sizing=nil
        local w,h=math.floor(f:GetWidth()+.5),math.floor(f:GetHeight()+.5)
        d.layout[key]={w=w,h=h}
        layout(w,h,true)
    end)
    f:SetScript("OnSizeChanged",function(_,w,h) if f.sizing then layout(w,h,false) end end)
    f.grip=g
    return g
end
-- Saved size for a key, clamped to its bounds, or the default.
function U.size(key,w,h,minW,minH,maxW,maxH)
    local s=H.db.layout[key]
    if s then
        w=math.max(minW,math.min(maxW,s.w or w))
        h=math.max(minH,math.min(maxH,s.h or h))
    end
    return w,h
end

function U.check(parent,label,get,set,tip)
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(260,18)
    local box=CreateFrame("Frame",nil,b,"BackdropTemplate")
    box:SetSize(14,14)
    box:SetPoint("LEFT",b,"LEFT",0,0)
    U.skin(box,"bg","line")
    local mark=box:CreateTexture(nil,"OVERLAY")
    mark:SetPoint("TOPLEFT",box,"TOPLEFT",2,-2)
    mark:SetPoint("BOTTOMRIGHT",box,"BOTTOMRIGHT",-2,2)
    mark:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],1)
    local t=U.text(b,"small","text")
    t:SetPoint("LEFT",box,"RIGHT",7,0)
    t:SetText(label)
    b.box,b.mark,b.label,b.tip=box,mark,t,tip
    function b:refresh() self.mark:SetShown(get() and true or false) end
    b:SetScript("OnClick",function(self) set(not get()) self:refresh() end)
    b:SetScript("OnEnter",function(self) U.skin(self.box,"bg","accent") U.tooltip(self,self.tip) end)
    b:SetScript("OnLeave",function(self) U.skin(self.box,"bg","line") leave() end)
    b:refresh()
    return b
end
function U.slider(parent,w,label,lo,hi,step,get,set,fmt)
    local f=CreateFrame("Frame",nil,parent)
    f:SetSize(w,34)
    f.label=U.at(U.text(f,"small","text"),f,0,0)
    f.label:SetText(label)
    f.value=U.right(U.text(f,"small","accent","RIGHT",60),f,0,0)
    local s=CreateFrame("Slider",nil,f,"BackdropTemplate")
    s:SetOrientation("HORIZONTAL")
    s:SetSize(w,12)
    s:SetPoint("TOPLEFT",f,"TOPLEFT",0,-17)
    U.skin(s,"bg","line")
    local thumb=s:CreateTexture(nil,"OVERLAY")
    thumb:SetColorTexture(C.accent[1],C.accent[2],C.accent[3],1)
    thumb:SetSize(8,12)
    s:SetThumbTexture(thumb)
    s:SetMinMaxValues(lo,hi)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel",function(self,delta) self:SetValue((self:GetValue() or lo)+delta*step) end)
    s:SetScript("OnValueChanged",function(_,v,user)
        v=math.floor(v/step+.5)*step
        f.value:SetText(fmt and fmt(v) or tostring(v))
        if user~=false then set(v) end
    end)
    f.slider=s
    function f:refresh()
        local v=get()
        self.value:SetText(fmt and fmt(v) or tostring(v))
        self.slider:SetValue(v)
    end
    f:refresh()
    return f
end

-- Item display helpers.
function U.itemName(link,fallback)
    local name=link and link:match("|h%[(.-)%]|h") or fallback or "?"
    local color=link and link:match("^(|c[^|]+)|H")
    return color and (color..name.."|r") or name
end
function U.itemIcon(id)
    if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(id) end
    if GetItemIcon then return GetItemIcon(id) end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end
