local _,ns=...
-- P5.4 - Quests with objective progress, own death and revival, reputation, skills and own auras.
-- Lists are read as the client shows them; collapsed headers are not expanded (that would change
-- the user's interface), the number of collapsed headers is stored as coverage instead.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read,bool=E.int,E.text,E.read,E.bool
local G={quests={},objectives={}}
ns.ProgressJournal=G

local function define(kind,fields) assert(J:RegisterType(kind.."@1","omniview.progress",fields)) end
local function emit(kind,f)
    if J.active and J.inWorld and not J.loggingOut then return J:Emit(kind.."@1",f,int(read(time))) end
end
local function stamp() local M=ns.MovementJournal; if M then return M.now() end end
define("quest.state",{"state:text","quest:int?","title:text?","level:int?","complete:bool?","xp:int?","money:int?","ms:int?"})
define("quest.removal",{"quest:int","map:int?","x:number?","y:number?","ms:int?","anchor:ref?"})
define("quest.objective",{"quest:int","index:int","text:text?","kind:text?","done:bool?","have:int?","need:int?"})
define("player.life",{"state:text","map:int?","x:number?","y:number?","ms:int?"})
define("progress.list",{"list:text","trigger:text","keys:texts","values:ints","maxima:ints","collapsed:int"})
define("progress.change",{"list:text","key:text","value:int?","maximum:int?","before:int?","removed:bool?"})
define("player.aura",{"state:text","spell:int?","instance:int?","stacks:int?","duration:int?","remaining:int?",
    "harmful:bool","source:text?","ms:int?"})

-- Quests -------------------------------------------------------------------------------------
local function questEntries()
    local list,full={},true
    local Q=C_QuestLog
    local n=int(read(Q and Q.GetNumQuestLogEntries or GetNumQuestLogEntries))
    -- The count includes headers. Treat an implausible count as an incomplete scan.
    if not n or n>4096 then return list,false end
    for i=1,n do
        local id,title,level,header,complete
        local info=Q and Q.GetInfo and E.table(read(Q.GetInfo,i))
        if info then
            id,title,level,header=int(info.questID),text(info.title),int(info.level),bool(info.isHeader)
            if header and bool(info.isCollapsed)~=false then full=false end
            complete=id and Q.IsComplete and bool(read(Q.IsComplete,id))
        else
            local t,l,_,h,collapsed,c,_,qid=read(GetQuestLogTitle,i)
            if bool(h) and bool(collapsed)~=false then full=false end
            id,title,level,header,complete=int(qid),text(t),int(l),bool(h),c==1 or c==true
        end
        if not header and (not id or id==0) then full=false end
        if id and id>0 and not header then list[#list+1]={id=id,index=i,title=title,level=level,complete=complete} end
    end
    return list,full
end
local function objectives(q)
    local out={}
    local rows=C_QuestLog and C_QuestLog.GetQuestObjectives and E.table(read(C_QuestLog.GetQuestObjectives,q.id))
    if rows then
        for i=1,math.min(#rows,32) do
            local o=E.table(rows[i])
            if o then out[i]={text=text(o.text),kind=text(o.type),done=bool(o.finished),have=int(o.numFulfilled),need=int(o.numRequired)} end
        end
    elseif type(GetQuestLogLeaderBoard)=="function" then
        for i=1,32 do
            local t,kind,done=read(GetQuestLogLeaderBoard,i,q.index)
            t=text(t)
            if not t then break end
            local have,need=t:match("(%d+)%s*/%s*(%d+)")
            out[i]={text=t,kind=text(kind),done=done==true or done==1,have=int(tonumber(have)),need=int(tonumber(need))}
        end
    end
    return out
end
local function scanQuests(trigger)
    local present={}
    local entries,full=questEntries()
    for _,q in ipairs(entries) do
        present[q.id]=true
        local known=G.quests[q.id]
        if not known then
            emit("quest.state",{state=trigger=="accepted" and "accepted" or "present",quest=q.id,title=q.title,
                level=q.level,complete=q.complete,ms=(stamp())})
        elseif known.complete~=q.complete and q.complete then
            emit("quest.state",{state="complete",quest=q.id,title=q.title,ms=(stamp())})
        end
        G.quests[q.id]={complete=q.complete,title=q.title}
        for i,o in ipairs(objectives(q)) do
            local key=q.id..":"..i
            local value=E.key(o,{"text","done","have","need"})
            if G.objectives[key]~=value then
                G.objectives[key]=value
                emit("quest.objective",{quest=q.id,index=i,text=o.text,kind=o.kind,done=o.done,have=o.have,need=o.need})
            end
        end
    end
    if not full then return end
    for id,q in pairs(G.quests) do
        if not present[id] then
            G.quests[id]=nil
            if not q.turnedIn then emit("quest.state",{state="removed",quest=id,title=q.title,ms=(stamp())}) end
        end
    end
end
local pendingScan
local function requestScan(trigger)
    if C_Timer and C_Timer.After then
        if pendingScan then return end
        pendingScan=true
        C_Timer.After(0.2,function() pendingScan=nil; if J.active and J.inWorld then scanQuests(trigger) end end)
    else scanQuests(trigger) end
end
E.on("QUEST_ACCEPTED",function() scanQuests("accepted") end)
E.on("QUEST_LOG_UPDATE",function() requestScan("update") end)
E.on("QUEST_TURNED_IN",function(id,xp,money)
    id=int(id)
    local q=id and G.quests[id]
    if q then q.turnedIn=true end
    emit("quest.state",{state="turned-in",quest=id,title=q and q.title,xp=int(xp),money=int(money),ms=(stamp())})
end)

-- Death and revival ---------------------------------------------------------------------------
local function playerPosition()
    local map=int(read(C_Map and C_Map.GetBestMapForUnit,"player"))
    local pos=map and E.table(read(C_Map.GetPlayerMapPosition,map,"player"))
    local x,y=read(pos and pos.GetXY,pos)
    local function c(n) if not E.restricted(n) and type(n)=="number" and n>=0 and n<=1 then return n end end
    return map,c(x),c(y)
end

-- This signal also fires for turn-ins. Keep the observation distinct from an inferred abandonment.
E.on("QUEST_REMOVED",function(id)
    id=int(id)
    if not id or id==0 then return end
    local map,x,y=playerPosition()
    local ms,anchor=stamp()
    emit("quest.removal",{quest=id,map=map,x=x,y=y,ms=ms,anchor=anchor})
end)

local function life(state)
    local map,x,y=playerPosition()
    emit("player.life",{state=state,map=map,x=x,y=y,ms=(stamp())})
end
for event,state in pairs({PLAYER_DEAD="dead",PLAYER_ALIVE="alive",PLAYER_UNGHOST="unghost",
        PLAYER_SKINNED="spirit-released-forced",RESURRECT_REQUEST="resurrect-offered"}) do
    E.on(event,function() life(state) end)
end

-- Reputation and skills as lists: one baseline row, then single changes ----------------------
local function factions()
    local keys,values,maxima,collapsed={}, {}, {}, 0
    local R=C_Reputation
    local n=int(read(R and R.GetNumFactions or GetNumFactions))
    if not n or n>512 then return end
    for i=1,n do
        local id,value,max,header,isCollapsed,hasRep
        local d=R and R.GetFactionDataByIndex and E.table(read(R.GetFactionDataByIndex,i))
        if d then
            id,value,max,header,isCollapsed,hasRep=int(d.factionID),int(d.currentStanding),int(d.nextReactionThreshold),
                bool(d.isHeader),bool(d.isCollapsed),bool(d.isHeaderWithRep)
        else
            local _,_,_,_,bmax,bval,_,_,h,c,hr,_,_,fid=read(GetFactionInfo,i)
            id,value,max,header,isCollapsed,hasRep=int(fid),tonumber(bval),int(bmax),bool(h),bool(c),bool(hr)
            value=E.restricted(value) and nil or value
        end
        if isCollapsed then collapsed=collapsed+1 end
        if id and type(value)=="number" and (not header or hasRep) then
            keys[#keys+1]=tostring(id); values[#values+1]=math.floor(value); maxima[#maxima+1]=max or 0
        end
    end
    return keys,values,maxima,collapsed
end
-- Forever 1.60 has no GetNumSkillLines (diag.api 10.12.2026): professions via GetProfessions.
local function professions()
    if type(GetProfessions)~="function" or type(GetProfessionInfo)~="function" then return end
    local keys,values,maxima={}, {}, {}
    local list={read(GetProfessions)}
    for i=1,math.min(select("#",read(GetProfessions)),8) do
        local index=int(list[i])
        if index then
            local name,_,rank,max=read(GetProfessionInfo,index)
            name=text(name)
            if name and int(rank) then keys[#keys+1]=name; values[#values+1]=int(rank); maxima[#maxima+1]=int(max) or 0 end
        end
    end
    return keys,values,maxima,0
end
local function skills()
    local keys,values,maxima,collapsed={}, {}, {}, 0
    local n=int(read(GetNumSkillLines))
    if not n then return professions() end
    if n>256 then return end
    for i=1,n do
        local name,header,expanded,rank,_,_,max=read(GetSkillLineInfo,i)
        name=text(name)
        if bool(header) and expanded==false then collapsed=collapsed+1 end
        if name and not bool(header) and int(rank) then
            keys[#keys+1]=name; values[#values+1]=int(rank); maxima[#maxima+1]=int(max) or 0
        end
    end
    return keys,values,maxima,collapsed
end
local function durability()
    if type(GetInventoryItemDurability)~="function" then return end
    local keys,values,maxima={}, {}, {}
    for slot=1,19 do
        local cur,max=read(GetInventoryItemDurability,slot)
        if int(cur) and int(max) then keys[#keys+1]=tostring(slot); values[#values+1]=int(cur); maxima[#maxima+1]=int(max) end
    end
    return keys,values,maxima,0
end
local function currencies()
    local C=C_CurrencyInfo
    if not (C and C.GetCurrencyListSize and C.GetCurrencyListInfo) then return end
    local n=int(read(C.GetCurrencyListSize))
    if not n or n>512 then return end
    local keys,values,maxima,collapsed={}, {}, {}, 0
    for i=1,n do
        local d=E.table(read(C.GetCurrencyListInfo,i))
        if d then
            if bool(d.isHeader) and d.isHeaderExpanded==false then collapsed=collapsed+1 end
            local name=text(d.name)
            local id=C.GetCurrencyListLink and text(read(C.GetCurrencyListLink,i))
            id=id and id:match("currency:(%d+)")
            if name and not bool(d.isHeader) and int(d.quantity) then
                keys[#keys+1]=id or name; values[#values+1]=int(d.quantity); maxima[#maxima+1]=int(d.maxQuantity) or 0
            end
        end
    end
    return keys,values,maxima,collapsed
end
local LISTS={faction=factions,skill=skills,durability=durability,currency=currencies}
local function scanList(list,trigger)
    local keys,values,maxima,collapsed=LISTS[list]()
    if not keys then return end
    local known=G[list]
    if not known then
        if emit("progress.list",{list=list,trigger=trigger,keys=keys,values=values,maxima=maxima,collapsed=collapsed}) then
            known={}
            for i,k in ipairs(keys) do known[k]={values[i],maxima[i]} end
            G[list]=known
        end
        return
    end
    local seenKeys={}
    for i,k in ipairs(keys) do
        seenKeys[k]=true
        local old=known[k]
        if not old or old[1]~=values[i] or old[2]~=maxima[i] then
            emit("progress.change",{list=list,key=k,value=values[i],maximum=maxima[i],before=old and old[1]})
            known[k]={values[i],maxima[i]}
        end
    end
    -- An entry hidden by a collapsed header is not reported as removed.
    if collapsed==0 then
        for k in pairs(known) do
            if not seenKeys[k] then emit("progress.change",{list=list,key=k,removed=true}); known[k]=nil end
        end
    end
end
E.on("UPDATE_FACTION",function() scanList("faction","update") end)
E.on("SKILL_LINES_CHANGED",function() scanList("skill","update") end)
E.on("CURRENCY_DISPLAY_UPDATE",function() scanList("currency","update") end)
E.on("UPDATE_INVENTORY_DURABILITY",function() scanList("durability","update") end)

-- Own auras: additions, removals and stack/duration changes by aura instance ------------------
local function auraSource(unit)
    unit=text(unit)
    if unit=="player" or unit=="pet" then return unit end
    if unit and (unit:find("^party") or unit:find("^raid")) then return "group" end
    if unit then return "other" end
end
local function num(v) if not E.restricted(v) and type(v)=="number" and v==v then return v end end
local function scanAuras()
    local U=C_UnitAuras
    if not U or type(U.GetAuraDataByIndex)~="function" then return end
    local now=read(GetTime)
    local current={}
    for _,filter in ipairs({"HELPFUL","HARMFUL"}) do
        for i=1,80 do
            local a=E.table(read(U.GetAuraDataByIndex,"player",i,filter))
            if not a then break end
            local id=int(a.auraInstanceID)
            if id then
                local expires,duration=num(a.expirationTime),num(a.duration)
                local remaining
                if expires and expires>0 and num(now) then remaining=E.int(math.floor((expires-now)*1000+0.5)) end
                current[id]={spell=int(a.spellId),stacks=int(a.applications),
                    duration=duration and E.int(math.floor(duration*1000+0.5)),
                    remaining=remaining,harmful=filter=="HARMFUL",source=auraSource(a.sourceUnit),expires=expires}
            end
        end
    end
    local known=G.auras or {}
    local ms=stamp()
    for id,a in pairs(current) do
        local old=known[id]
        if not old then
            emit("player.aura",{state=G.auras and "added" or "present",spell=a.spell,instance=id,stacks=a.stacks,
                duration=a.duration,remaining=a.remaining,harmful=a.harmful,source=a.source,ms=ms})
        -- Block 30: every change of a stored value gives a row, so G.auras always equals the last row per instance
        elseif old.stacks~=a.stacks or old.expires~=a.expires or old.duration~=a.duration or old.spell~=a.spell
            or old.harmful~=a.harmful or old.source~=a.source then
            emit("player.aura",{state="changed",spell=a.spell,instance=id,stacks=a.stacks,duration=a.duration,
                remaining=a.remaining,harmful=a.harmful,source=a.source,ms=ms})
        end
    end
    if G.auras then
        for id,old in pairs(known) do
            if not current[id] then emit("player.aura",{state="removed",spell=old.spell,instance=id,harmful=old.harmful,ms=ms}) end
        end
    end
    G.auras=current
    G.fresh=true
end
G.scanAuras=scanAuras
-- G.fresh: the scan of the UNIT_AURA being handled now ran (EventStream checks it, then clears it)
E.on("UNIT_AURA",function(unit) G.fresh=nil; if text(unit)=="player" then scanAuras() end end)

local function initial(trigger)
    if not J.active or not J.inWorld then return end
    scanQuests(trigger); scanList("faction",trigger); scanList("skill",trigger); scanList("durability",trigger); scanList("currency",trigger); scanAuras()
end
-- In the client the session starts after PLAYER_ENTERING_WORLD; the first scan runs at whichever
-- comes last. Later world entries (loading screens) only report differences.
E.on("OMNIVIEW_SESSION_STARTED",function()
    G.quests,G.objectives,G.faction,G.skill,G.durability,G.auras={},{},nil,nil,nil,nil
    initial("session-start")
end)
E.on("PLAYER_ENTERING_WORLD",function() initial("enter-world") end)
E.on("PLAYER_LEAVING_WORLD",function() pendingScan=nil end)
