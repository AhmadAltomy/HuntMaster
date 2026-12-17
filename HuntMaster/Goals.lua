local _,H=...
local U=H.U
-- Journal → Goals: the savings goal on this character, and your chases on every character.
-- The buttons below act on the selected chase: Plan, Again and Remove.
local LIST_Y=196
local ROW=20

function H.buildGoals(gl,open)
    local d=H.db
    local draw
    local function redraw() if H.redraw then H.redraw() end end

    ------------------------------------------------------------ Savings goal
    gl.saveHead=U.at(U.text(gl,"small","accent"),gl,10,70)
    gl.saveHead:SetText("SAVINGS GOAL")
    gl.saveName=U.at(U.text(gl,"title","text"),gl,10,88)
    gl.saveValue=U.text(gl,"title","gold","RIGHT",220)
    gl.saveBar=U.at(U.bar(gl,660,8),gl,10,112)
    gl.saveSub=U.at(U.text(gl,"small","dim"),gl,10,126)
    gl.nameBox=U.input(gl,140,22,false)
    gl.nameBox.tip={"Name","What you are saving for, for example Epic mount."}
    gl.goldBox=U.input(gl,64,22,true)
    gl.goldBox.tip={"Gold","The gold to reach on this character."}
    local function set()
        local gold=gl.goldBox:GetNumber() or 0
        gl.nameBox:ClearFocus() gl.goldBox:ClearFocus()
        if gold<=0 then H.say("Type the gold to save, for example 1000.") return end
        H.setSavings(gl.nameBox:GetText(),gold)
        redraw()
    end
    gl.goldBox:SetScript("OnEnterPressed",set)
    gl.nameBox:SetScript("OnEnterPressed",function() gl.goldBox:SetFocus() end)
    gl.setButton=U.button(gl,48,22,"Set",set,{"Set","Saves the goal. Progress is the gold on this character."},"primary")
    gl.clearButton=U.button(gl,56,22,"Clear",function()
        H.setSavings(nil,0)
        gl.nameBox:SetText("") gl.goldBox:SetText("")
        redraw()
    end,{"Clear","Removes the savings goal."})

    ------------------------------------------------------------ Chases
    gl.chaseHead=U.at(U.text(gl,"small","accent"),gl,10,160)
    gl.chaseHead:SetText("CHASES")
    local input=U.input(gl,220,22,false)
    gl.input=input
    input.tip={"Chase an item","Shift-click or drag an item here, or type its ID, then press Enter."}
    local function add()
        local text=input:GetText() or ""
        input:ClearFocus()
        local c,err=H.chaseAdd(text)
        if not c then H.say(err) return end
        input:SetText("")
        gl.sel=c.id
        redraw()
    end
    input:SetScript("OnEnterPressed",add)
    local function drop(self)
        local kind,id,link=GetCursorInfo()
        if kind=="item" then
            self:SetText(link or tostring(id))
            ClearCursor()
            add()
        end
    end
    input:SetScript("OnReceiveDrag",drop)
    input:SetScript("OnMouseUp",drop)
    local function paste(link)
        if gl:IsShown() and input:HasFocus() and type(link)=="string" and link:find("|Hitem:",1,true) then
            input:SetText(link)
            add()
        end
    end
    if hooksecurefunc then
        if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink",paste) end
        if HandleModifiedItemClick then hooksecurefunc("HandleModifiedItemClick",function(link)
            if IsModifiedClick and IsModifiedClick("CHATLINK") then paste(link) end
        end) end
    end
    gl.addButton=U.button(gl,60,22,"Chase",add,{"Chase","Starts counting tries for the item in the box."},"primary")

    gl.list=U.at(U.list(gl,10,ROW,680,function(r)
        r.sel=r:CreateTexture(nil,"BORDER")
        r.sel:SetAllPoints()
        r.sel:SetColorTexture(1,.76,.3,.14)
        r.sel:Hide()
        r.icon=r:CreateTexture(nil,"ARTWORK")
        r.icon:SetSize(16,16)
        r.icon:SetPoint("LEFT",r,"LEFT",4,0)
        r.icon:SetTexCoord(.08,.92,.08,.92)
        r.name=U.flex(r,24,500)
        r.tries=U.rcell(r,448,48)
        r.luck=U.rcell(r,392,52)
        r.best=U.rcell(r,236,152,"LEFT","small","dim")
        r.per=U.rcell(r,176,56)
        r.to50=U.rcell(r,96,76)
        r.chars=U.rcell(r,4,88,"RIGHT","small","dim")
        r.click=function(self)
            if not self.value then return end
            gl.sel,gl.confirm=self.value.id,nil
            draw()
        end
    end),gl,10,LIST_Y)
    gl.head=U.columns(gl.list,{{24,200,"LEFT","Item"},{448,48,"RIGHT","Tries",true},{392,52,"RIGHT","By now",true},
        {236,152,"LEFT","Best source",true},{176,56,"RIGHT","Per try",true},{96,76,"RIGHT","To 50%",true},{4,88,"RIGHT","Characters",true}})

    ------------------------------------------------------------ Footer
    gl.status=U.text(gl,"small","dim")
    gl.status:SetPoint("BOTTOMLEFT",gl,"BOTTOMLEFT",10,18)
    local function selected()
        return gl.sel and H.chase(gl.sel)
    end
    local function act(xr,w,text,fn,tip,kind)
        local b=U.button(gl,w,22,text,function() local c=selected() if c then fn(c) end end,tip,kind)
        b:SetPoint("BOTTOMRIGHT",gl,"BOTTOMRIGHT",-xr,12)
        return b
    end
    gl.remove=act(10,70,"Remove",function(c)
        if gl.confirm~=c.id then gl.confirm=c.id draw() return end
        gl.confirm,gl.sel=nil,nil
        H.chaseRemove(c.id)
        redraw()
    end,{"Remove","Stops the chase and forgets its tries. Click twice."})
    gl.again=act(86,64,"Again",function(c)
        H.chaseAgain(c.id)
        redraw()
    end,{"Again","Chase one more of it: tries start again, earlier finds are kept."})
    gl.plan=act(156,56,"Plan",function(c) open("Plan",c.id) end,
        {"Plan","Opens Plan → Find item for it: every mob that drops it and the time at your pace."})

    ------------------------------------------------------------ Drawing
    local function sourceName(key)
        if key:find("^[mo]%d") or key=="fishing" then
            local m=H.shared and H.shared.nodes and H.shared.nodes[key]
            return H.nodeLabel(key,m)
        end
        local name=H.db.names[key] or H.shared and H.shared.mobs[key] and H.shared.mobs[key].name or H.dbName(key)
        return name or ("NPC #"..key)
    end
    local function rowTip(c)
        return function(tip)
            if c.link then tip:SetHyperlink(c.link) tip:AddLine(" ") else tip:SetText(H.chaseName(c),1,1,1) end
            H.chaseLines(tip,c)
            local from={}
            for key,n in pairs(c.from) do from[#from+1]={key=key,n=n} end
            table.sort(from,function(a,b) if a.n~=b.n then return a.n>b.n end return a.key<b.key end)
            if #from>0 then tip:AddLine(" ") tip:AddLine("Tries by source",.56,.6,.66) end
            for i,x in ipairs(from) do
                if i>6 then break end
                tip:AddDoubleLine("   "..sourceName(x.key),H.group(x.n),.8,.8,.8,1,1,1)
            end
            local earlier=H.chaseEarlier(c)
            if earlier>0 then tip:AddLine("Earlier: "..H.group(earlier).." corpses of its sources looted in saved hunts, not counted.",.56,.6,.66,true) end
            tip:AddLine("Chasing since "..(date and c.added and date("%d %b %Y",c.added) or "?")..".",.56,.6,.66)
        end
    end
    local function drawSavings()
        local x=H.savings()
        local on=x~=nil
        gl.saveBar:SetShown(on)
        gl.saveValue:SetShown(on)
        if not on then
            gl.saveName:SetText(U.paint("dim","No savings goal"))
            gl.saveSub:SetText("Name it and type the gold, for example Epic mount and 1000. Progress is the gold on this character.")
            return
        end
        gl.saveName:SetText(x.name)
        gl.saveValue:SetText(H.short(x.have).." / "..H.short(x.goal))
        U.fill(gl.saveBar,x.goal>0 and x.have/x.goal or 1)
        local sub
        if x.left<=0 then sub=U.paint("good","Reached.").." Set a new goal, or clear it."
        elseif x.hours then
            sub=("%s to go  •  ~%s of hunting at %s/h net  (your last %d hunt%s)"):format(H.short(x.left),H.shortTime(x.hours*3600),
                H.short(x.rate),x.hunts,x.hunts==1 and "" or "s")
        else
            sub=H.short(x.left).." to go  •  save a hunt of 10 minutes or more for the hours it takes"
        end
        gl.saveSub:SetText(sub)
        if not gl.nameBox:HasFocus() and gl.nameBox:GetText()=="" then gl.nameBox:SetText(x.name) end
        U.number(gl.goldBox,math.floor(x.goal/10000))
    end
    draw=function()
        drawSavings()
        local rows=H.chases()
        local active,found=0,0
        for _,c in ipairs(rows) do if c.done then found=found+1 else active=active+1 end end
        gl.list:set(rows,function(r,c)
            local luck=H.chaseLuck(c)
            r.icon:SetTexture(U.itemIcon(c.id))
            r.sel:SetShown(c.id==gl.sel)
            local name=c.link and U.itemName(c.link) or H.chaseName(c)
            if c.done then
                local f=c.found[#c.found]
                r.name:SetText(U.paint("dim",H.chaseName(c).."  found"..(#c.found>1 and (" ×"..#c.found) or "")))
                r.tries:SetText(U.paint("dim",H.group(math.max(1,f and f.try or 0))))
                r.luck:SetText(U.paint("dim",f and f.luck and H.chancePct(f.luck) or "-"))
                r.best:SetText(f and f.luck and ("luckier than "..H.chancePct(1-f.luck)) or "")
                r.per:SetText("")
                r.to50:SetText(U.paint("dim",f and f.at and H.ago(H.now()-f.at) or ""))
            else
                r.name:SetText(name..(c.goal>1 and U.paint("dim","  copy "..c.goal) or ""))
                r.tries:SetText(H.group(c.tries))
                r.luck:SetText(luck.chance and H.chancePct(luck.chance) or U.paint("dim","-"))
                r.best:SetText(luck.best and luck.best.name or "no known source")
                r.per:SetText(luck.best and H.chancePct(luck.best.p) or U.paint("dim","-"))
                r.to50:SetText(not luck.best and U.paint("dim","-") or luck.to50==0 and U.paint("good","passed")
                    or (H.group(luck.to50)..(luck.hours50 and U.paint("dim","  ~"..H.shortTime(luck.hours50*3600)) or "")))
            end
            local n=0
            for _ in pairs(c.chars) do n=n+1 end
            r.chars:SetText(n>0 and (n.." char"..(n==1 and "" or "s")) or "")
            r.enter=function(self) U.tooltip(self,rowTip(c)) end
        end,"No chases yet. Shift-click an item into the box above, use /hm chase [item], or Plan → Find item → Chase.")
        if gl.sel and not H.chase(gl.sel) then gl.sel=nil end
        local c=selected()
        U.enable(gl.plan,c~=nil)
        U.enable(gl.again,c~=nil and c.done==true)
        U.enable(gl.remove,c~=nil)
        gl.remove:SetText(c and gl.confirm==c.id and "Sure?" or "Remove")
        local parts={("%d chase%s"):format(active,active==1 and "" or "s")}
        if found>0 then parts[#parts+1]=found.." found" end
        parts[#parts+1]=d.settings.chase and "tries count with or without a hunt, on every character" or U.paint("warn","counting is off (Settings → Hunting)")
        gl.status:SetText(table.concat(parts,"  •  "))
    end
    local function layout(w,h)
        local iw=w-20
        U.right(gl.clearButton,gl,10,84)
        U.right(gl.setButton,gl,72,84)
        U.right(gl.goldBox,gl,126,84)
        U.right(gl.nameBox,gl,196,84)
        U.right(gl.saveValue,gl,10,64)
        gl.saveName:SetWidth(iw-360)
        gl.saveBar:SetWidth(iw)
        gl.saveSub:SetWidth(iw)
        U.right(gl.addButton,gl,10,156)
        U.right(input,gl,76,156)
        gl.status:SetWidth(iw-230)
        gl.list:resize(iw,math.floor((h-LIST_Y-44)/ROW))
    end
    return draw,layout
end
