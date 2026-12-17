local _,ns=...
-- P5.25 - Game texts and offers of NPC windows the player opened: gossip text and options, quest
-- texts with objectives and rewards per stage, trainer offers, and the map's points of interest.
-- Read-only: no option is selected, no quest accepted, no service bought; windows are never opened.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read=E.int,E.text,E.read
local G={DELAY=0.2,TEXT=4096}
ns.DialogueJournal=G

local function define(kind,fields) assert(J:RegisterType(kind.."@1","omniview.dialogue",fields)) end
local function emit(kind,f)
    if J.active and J.inWorld and not J.loggingOut then return J:Emit(kind.."@1",f,int(read(time))) end
end
define("npc.gossip",{"npc:int?","name:text?","text:text?","options:texts","optionIDs:ints","quests:ints","questTitles:texts"})
define("quest.text",{"stage:text","quest:int?","npc:int?","title:text?","text:text?","objective:text?","money:int?",
    "xp:int?","rewards:ints","rewardCounts:ints","choices:ints","choiceCounts:ints"})
define("trainer.offer",{"npc:int?","name:text?","services:texts","ranks:texts","states:texts","costs:ints","levels:ints"})
define("world.poi",{"map:int","ids:ints","names:texts","xs:ints","ys:ints","atlases:texts"})

local function scaled(v,scale)
    if E.restricted(v) or type(v)~="number" or v~=v then return nil end
    return math.floor(v*(scale or 1)+0.5)
end
-- One value only: a second return value of read(...) must never become the scale (P5.29:
-- GetCategoryNumAchievements returned count and completed, the product was used as count).
local function num(v) return scaled(v) end
local function itemID(link)
    link=text(link)
    return link and tonumber(link:match("|H%a+:(%d+)")) or nil
end
local function long(v) v=text(v); return v and v:sub(1,G.TEXT) end
local function npc()
    local guid=text(read(UnitGUID,"npc"))
    return guid and tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)")),text(read(UnitName,"npc"))
end
local last={}
local function changed(kind,parts)
    local key=table.concat(parts,"\31")
    if last[kind]==key then return false end
    last[kind]=key
    return true
end
local pending={}
local function later(kind,fn,delay,...)
    if pending[kind] then return end
    pending[kind]=true
    local n,args=select("#",...),{...}
    local run=function() pending[kind]=nil; fn(unpack(args,1,n)) end
    if C_Timer and C_Timer.After then C_Timer.After(delay or G.DELAY,run) else run() end
end

function G.gossip()
    local C=C_GossipInfo
    local id,name=npc()
    local f={npc=id,name=name,options={},optionIDs={},quests={},questTitles={}}
    if C and C.GetText then
        f.text=long(read(C.GetText))
        for _,o in ipairs(C.GetOptions and E.table(read(C.GetOptions)) or {}) do
            if type(o)=="table" and text(o.name) then f.options[#f.options+1]=text(o.name); f.optionIDs[#f.optionIDs+1]=num(o.gossipOptionID) or 0 end
        end
        for _,getter in ipairs({C.GetAvailableQuests,C.GetActiveQuests}) do
            for _,q in ipairs(getter and E.table(read(getter)) or {}) do
                if type(q)=="table" then f.quests[#f.quests+1]=num(q.questID) or 0; f.questTitles[#f.questTitles+1]=text(q.title) or "" end
            end
        end
    elseif type(GetGossipText)=="function" then
        f.text=long(read(GetGossipText))
    else
        return
    end
    if changed("gossip",{tostring(id),tostring(f.text),table.concat(f.options,"\30")}) then emit("npc.gossip",f) end
end
E.on("GOSSIP_SHOW",function() later("gossip",G.gossip) end)
E.on("GOSSIP_CLOSED",function() last.gossip=nil end)

local function items(kind,count)
    local ids,counts={},{}
    for i=1,math.min(num(count) or 0,16) do
        local id=itemID(read(GetQuestItemLink,kind,i))
        local _,_,n=read(GetQuestItemInfo,kind,i)
        if id then ids[#ids+1]=id; counts[#counts+1]=num(n) or 1 end
    end
    return ids,counts
end
G.STAGES={QUEST_DETAIL={"detail",GetQuestText="text",GetObjectiveText="objective"},
    QUEST_PROGRESS={"progress",GetProgressText="text"},QUEST_COMPLETE={"complete",GetRewardText="text"},
    QUEST_GREETING={"greeting",GetGreetingText="text"}}
function G.quest(event)
    local stage=G.STAGES[event]
    if not stage then return end
    local id,_=npc()
    local f={stage=stage[1],quest=num(read(GetQuestID)),npc=id,title=text(read(GetTitleText)),rewards={},rewardCounts={},choices={},choiceCounts={}}
    for fn,field in pairs(stage) do
        if type(fn)=="string" then f[field]=long(read(_G[fn])) end
    end
    if stage[1]~="greeting" then
        f.money=num(read(GetRewardMoney)); f.xp=num(read(GetRewardXP))
        f.rewards,f.rewardCounts=items("reward",read(GetNumQuestRewards))
        f.choices,f.choiceCounts=items("choice",read(GetNumQuestChoices))
    end
    if (f.text or f.title) and changed("quest",{f.stage,tostring(f.quest),tostring(f.text)}) then emit("quest.text",f) end
end
for event in pairs(G.STAGES) do E.on(event,function() later("quest"..event,G.quest,G.DELAY,event) end) end
E.on("QUEST_FINISHED",function() last.quest=nil end)
-- P5.35 (L13) Quests accepted without a dialog (shared, automatic): the quest log text instead. The log
-- selection is restored in the same call, so the player's quest log does not change.
local detailed={}
E.on("QUEST_DETAIL",function() detailed[num(read(GetQuestID)) or 0]=true end)
function G.questLog(a,b)
    local id=num(b) or num(a)
    if not id or detailed[id] then return end
    local Q=C_QuestLog
    local description,objective
    if Q and Q.GetLogIndexForQuestID and Q.SetSelectedQuest and Q.GetSelectedQuest and type(GetQuestLogQuestText)=="function" then
        if not num(read(Q.GetLogIndexForQuestID,id)) then return end
        local before=read(Q.GetSelectedQuest)
        read(Q.SetSelectedQuest,id)
        description,objective=read(GetQuestLogQuestText)
        if before then read(Q.SetSelectedQuest,before) end
    elseif type(GetQuestLogSelection)=="function" and type(SelectQuestLogEntry)=="function" and type(GetQuestLogQuestText)=="function" then
        local index=num(a)
        if not index then return end
        local before=num(read(GetQuestLogSelection))
        read(SelectQuestLogEntry,index)
        description,objective=read(GetQuestLogQuestText)
        read(SelectQuestLogEntry,before or 0)
    else
        return
    end
    local f={stage="log",quest=id,text=long(description),objective=long(objective),rewards={},rewardCounts={},
        choices={},choiceCounts={}}
    if f.text or f.objective then emit("quest.text",f) end
end
E.on("QUEST_ACCEPTED",function(a,b) later("questlog"..tostring(b or a),G.questLog,G.DELAY,a,b) end)

function G.trainer()
    if type(GetNumTrainerServices)~="function" or type(GetTrainerServiceInfo)~="function" then
        if ns.NoticeJournal then ns.NoticeJournal.note("trainer",{{"api","missing"}}) end
        return
    end
    local id,name=npc()
    local f={npc=id,name=name,services={},ranks={},states={},costs={},levels={}}
    for i=1,math.min(num(read(GetNumTrainerServices)) or 0,400) do
        local service,rank,state=read(GetTrainerServiceInfo,i)
        service=text(service)
        if service and state~="header" then
            f.services[#f.services+1]=service; f.ranks[#f.ranks+1]=text(rank) or ""; f.states[#f.states+1]=text(state) or ""
            f.costs[#f.costs+1]=num(read(GetTrainerServiceCost,i)) or 0; f.levels[#f.levels+1]=num(read(GetTrainerServiceLevelReq,i)) or 0
        end
    end
    if #f.services==0 and ns.NoticeJournal then
        ns.NoticeJournal.note("trainer",{{"count",tostring(num(read(GetNumTrainerServices)))},{"first",tostring(text(read(GetTrainerServiceInfo,1)))}})
    end
    if #f.services>0 and changed("trainer",{tostring(id),table.concat(f.services,"\30"),table.concat(f.states,",")}) then
        emit("trainer.offer",f)
    end
end
E.on("TRAINER_SHOW",function() later("trainer",G.trainer,0.5) end)
E.on("TRAINER_UPDATE",function() later("trainer",G.trainer,0.5) end)

function G.pois()
    local P,M=C_AreaPoiInfo,C_Map
    if not (P and P.GetAreaPOIForMap and P.GetAreaPOIInfo and M and M.GetBestMapForUnit) then return end
    local map=num(read(M.GetBestMapForUnit,"player"))
    if not map then return end
    local f={map=map,ids={},names={},xs={},ys={},atlases={}}
    for _,id in ipairs(E.table(read(P.GetAreaPOIForMap,map)) or {}) do
        local p=num(id) and E.table(read(P.GetAreaPOIInfo,map,id))
        if p and #f.ids<200 then
            local pos=type(p.position)=="table" and p.position or {}
            local x,y=pos.x,pos.y
            if pos.GetXY then x,y=read(pos.GetXY,pos) end
            f.ids[#f.ids+1]=num(id); f.names[#f.names+1]=text(p.name) or ""; f.xs[#f.xs+1]=scaled(x,10000) or -1
            f.ys[#f.ys+1]=scaled(y,10000) or -1; f.atlases[#f.atlases+1]=text(p.atlasName) or ""
        end
    end
    if #f.ids==0 and ns.NoticeJournal then ns.NoticeJournal.note("poi",{{"map",map}}) end
    if #f.ids>0 and changed("poi"..map,{table.concat(f.ids,","),table.concat(f.names,"\30")}) then emit("world.poi",f) end
end
for _,event in ipairs({"AREA_POIS_UPDATED","ZONE_CHANGED_NEW_AREA"}) do E.on(event,function() later("pois",G.pois,1) end) end
E.on("OMNIVIEW_SESSION_STARTED",function()
    for k in pairs(last) do last[k]=nil end
    later("pois",G.pois,2)
end)
