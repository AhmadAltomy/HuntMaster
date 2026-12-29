local _, H = ...
local min,max = math.min,math.max

function H.init(db)
    H.db = db
    db.mobs = db.mobs or {}
    db.mode = db.mode or "Individual"
    db.goal = db.goal or 100
    db.state = db.state or "setup"
    db.elapsed = db.elapsed or 0
    H.migrate(db)
    H.seen = {}
    -- A hunt running at logout or /reload waits paused; with Auto-resume on, the first
    -- fight or loot resumes it.
    if db.state == "running" then db.state,db.auto = "paused",db.settings.autoResume and "reload" or nil end
end

function H.id(guid)
    if guid and not (issecretvalue and issecretvalue(guid)) then
        return guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    end
end

function H.find(id)
    for _,m in ipairs(H.db.mobs) do
        if m.id == id then return m end
    end
end

-- Targets and goals can be edited before and during a hunt. Kills only ever count
-- selected mobs, so removing one takes its kills out of the totals.
function H.add(id,name,goal)
    local d = H.db
    if not id or not name then return "Target an attackable creature first." end
    if H.find(id) then return "Already on the list." end
    if not goal or goal < 1 or goal > 999999 or goal%1 ~= 0 then return "Choose a goal from 1 to 999999." end
    table.insert(d.mobs,{id=id,name=name,goal=goal,n=0})
    H.edited()
end
-- A Loot goal added mid-hunt starts from what this hunt already looted.
function H.addItem(g)
    local d=H.db
    for _,x in ipairs(d.items) do if x.id==g.id then return "That item is already a goal." end end
    g.n=H.goalCount(g)
    table.insert(d.items,g)
    H.edited()
end
-- Removing a mob mid-hunt also takes it out of the kill ledger and, in Free mode,
-- stops counting it for the rest of this hunt. ignore=true stops it in every hunt.
function H.removeGoal(x,ignore)
    local d=H.db
    for _,list in ipairs({d.mobs,d.items}) do
        for i,v in ipairs(list) do
            if v==x then
                table.remove(list,i)
                if not x.item then
                    if ignore then d.ignore[x.id]=x.name or true end
                    local s=d.state~="setup" and d.session
                    if s then
                        s.ledger[x.id]=nil
                        s.skip[x.id]=true
                    end
                end
                H.edited()
                return true
            end
        end
    end
end
function H.setCount(x,n)
    n=tonumber(n)
    if not n or (x.item and x.bags) then return end
    x.n=max(0,math.floor(n))
    H.edited()
end
function H.setGoal(x,goal)
    goal=tonumber(goal)
    if not goal or goal<1 then return end
    x.goal=math.floor(goal)
    H.edited()
end
function H.setTimer(minutes)
    local d=H.db
    d.minutes=max(0,math.floor(tonumber(minutes) or 0))
    if d.state~="setup" then d.deadline=d.minutes>0 and d.minutes*60 or nil end
    H.edited()
end
-- Re-check a running hunt after an edit: it can complete, reopen as paused, or
-- leave a timeout when the new deadline is later.
function H.edited()
    local d=H.db
    if d.state=="setup" or not d.session then return end
    d.session.edited=true
    H.valueReset()
    for _,m in ipairs(d.mobs) do H.syncKill(m) end
    H.bags()
    if d.state=="timeout" and (not d.deadline or d.elapsed<d.deadline) then
        d.state,H.timedOut="paused",nil
    end
    H.evaluate(true)
end

function H.start()
    local d = H.db
    local err=H.validate()
    if err then return err end
    if d.mode == "Combined" and d.goal < 1 then return "Enter a combined goal." end
    for _,m in ipairs(d.mobs) do
        if d.mode == "Individual" and m.goal < 1 then return "Enter a goal for each mob." end
    end
    H.dropFree()
    H.newSession()
    H.flashes={}
    for _,m in ipairs(d.mobs) do m.n=0 end
    d.state,d.elapsed,d.continued,d.hidden = "running",0,nil,nil
    H.resetRates()
    H.bags()
    H.evaluate()
    H.generation = (H.generation or 0)+1
end

function H.mode()
    return H.db.continued and "Free" or H.db.mode
end
-- Mobs added automatically by a Free hunt do not carry into the next hunt.
function H.dropFree()
    local d=H.db
    for i=#d.mobs,1,-1 do if d.mobs[i].free then table.remove(d.mobs,i) end end
end

function H.stats()
    local d,mode = H.db,H.mode()
    local total,progress,goal,pace = 0,0,0,0
    for _,m in ipairs(d.mobs) do
        total = total+m.n
        if mode == "Individual" then
            progress = progress+min(m.n,m.goal)
            goal = goal+m.goal
            if m.n<m.goal then pace=pace+m.n end
        end
    end
    if mode == "Combined" and #d.mobs>0 then
        goal,progress,pace = d.goal,min(total,d.goal),total
    end
    local eta
    if goal>0 and progress==goal then eta=0
    elseif pace>0 and d.elapsed>0 then eta=(goal-progress)*d.elapsed/pace end
    return {total=total,progress=progress,goal=goal,eta=eta,
        rate=d.elapsed>0 and total*3600/d.elapsed or 0}
end

function H.adjust(m,delta)
    local d=H.db
    if d.state=="setup" then return end
    local old=m.n
    m.n=max(0,m.n+delta)
    H.syncKill(m)
    H.bumped(m,old)
    H.evaluate(true)
end
-- Runtime only: row flashes, goal-reached messages, last kill and recent pace.
H.flashes,H.last={},{}
function H.bumped(x,old)
    if x.n<=old then return end
    H.flashes[x]=GetTime()
    local goal=(x.item or H.mode()=="Individual") and x.goal
    local S=H.db.settings
    if goal and old<goal and x.n>=goal then
        H.flashes[x]=-GetTime() -- negative: flash green
        if S and S.announce and H.say then H.say((x.name or "Goal").." goal reached"..(x.xp and "" or " ("..goal..(x.worth and "g" or "")..")")) end
    end
end
-- Every credited kill goes into the session's kill ledger. Listed mobs also advance
-- their goals; in Free mode a new mob is added to the list at its first kill.
function H.credit(guid)
    if not H.tracking() then return end
    local id=H.id(guid)
    if not id or H.seen[guid] then return end
    H.corpseAt(guid)
    local d=H.db
    local m=H.find(id)
    if not m then
        if not H.countable(id) then return end
        if H.mode()=="Free" then
            m={id=id,name=H.nameOf(id),goal=10,n=0,free=true}
            table.insert(d.mobs,m)
        end
    end
    H.seen[guid]=GetTime()
    H.last[id]=GetTime()
    H.countZone(d.session)
    H.notePosition(d.session,id)
    H.activity()
    H.loopKill(id)
    H.note("kills",1)
    if m then H.adjust(m,1)
    else
        local k=H.kill(id)
        k.n=k.n+1
    end
    H.timeKill(id)
    return true
end

-- Every way out of a session saves it once (keyed by session ID) before counts clear.
-- A stopped or reset hunt with nothing gained is not worth a history entry.
local function save()
    local d=H.db
    H.archive(d.state=="running" or d.state=="paused")
end
-- Back to setup with counts cleared, after the hunt was saved or discarded.
local function close()
    local d=H.db
    H.stoppedAt=GetTime()
    d.state,d.continued,d.elapsed,d.deadline,d.auto="setup",nil,0,nil,nil
    d.session=nil
    H.dropFree()
    for _,m in ipairs(d.mobs) do m.n=0 end
    for _,g in ipairs(d.items) do g.n=0 end
    -- A quick Free hunt puts the New Hunt setup back as it was.
    if d.stash then H.loadPreset(d.stash) d.stash=nil end
end
function H.action(cmd)
    local d=H.db
    if cmd=="pause" and d.state=="running" then d.state,d.auto="paused",nil
    elseif cmd=="pause" and d.state=="paused" and d.auto then d.auto=nil
    elseif cmd=="resume" and d.state=="paused" then
        -- Resuming by hand overrides the current auto-pause reason until it clears.
        H.suppress=d.auto
        d.state,d.auto="running",nil
        H.activity()
    elseif d.state=="timeout" and (cmd=="extend" or cmd=="continue") then
        if cmd=="extend" then d.deadline=d.elapsed+900
        else d.deadline=nil end
        d.state,H.timedOut="running",nil
    elseif cmd=="continue" and d.state=="complete" then
        d.continued,d.state,d.deadline=true,"running",nil
    elseif cmd=="stop" and d.state~="setup" then
        save()
        close()
    elseif cmd=="discard" and d.state~="setup" then
        -- Ends the hunt without a history entry. Chases already counted stay counted.
        close()
    elseif cmd=="free" and d.state=="setup" then
        d.stash=H.config()
        d.mode,d.rule,d.minutes,d.mobs,d.items,d.valueGoal="Free","All",0,{},{},0
        d.xpGoal={kind=d.xpGoal.kind,n=0}
        return H.start()
    elseif cmd=="reset" or (cmd=="start" and d.state=="setup") then
        if d.state~="setup" then
            -- A goal that can no longer start keeps this hunt instead of losing it.
            H.nextLevelGoal()
            local err=H.validate()
            if err then return err end
            save()
        end
        d.auto=nil
        return H.start()
    end
    if cmd=="continue" or cmd=="extend" then H.activity() end
    if d.state=="running" then H.bags() H.evaluate() end
end
