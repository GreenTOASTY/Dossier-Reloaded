local _,ns=...
-- P5.15 - Optional connections to popular add-ons (selection from the most downloaded WoW Forever
-- add-ons, 10.12.2026, see BACKLOG.md) plus the client's own encounter events. Only public read
-- APIs and public callback registries are used; every call is protected. A missing add-on leaves
-- its data absent; integration.status records per session which adapter was available, so later
-- installs start contributing automatically. No add-on is modified, no code is copied.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read=E.int,E.text,E.read
local I={adapters={}}
ns.IntegrationJournal=I

local function define(kind,fields) assert(J:RegisterType(kind.."@1","omniview.integration",fields)) end
local function emit(kind,f)
    if J.active and not J.loggingOut then return J:Emit(kind.."@1",f,int(read(time))) end
end
local function stamp()
    local M=ns.MovementJournal
    if M then return M.now() end
end
define("integration.status",{"name:text","state:text","detail:text?"})
define("encounter.state",{"source:text","state:text","id:text?","name:text?","difficulty:int?","size:int?",
    "success:bool?","ms:int?","anchor:ref?"})
define("combat.meter",{"source:text","seconds:int?","names:texts","damage:ints","healing:ints"})
define("quest.meta",{"source:text","quest:int","level:int?","requiredLevel:int?","zone:int?","starts:ints"})
define("item.rating",{"source:text","item:text","itemID:int?","scales:texts","values:ints","upgrade:bool?"})
define("rare.seen",{"source:text","npc:int?","map:int?","x:number?","y:number?","dead:bool?","via:text?"})

local function num(v)
    if not E.restricted(v) and type(v)=="number" and v==v then return math.floor(v+0.5) end
end
local function encounter(source,state,id,name,difficulty,size,success)
    local ms,anchor=stamp()
    emit("encounter.state",{source=source,state=state,id=id and tostring(id) or nil,name=text(name),
        difficulty=int(difficulty),size=int(size),success=success,ms=ms,anchor=anchor})
end

-- Client encounter events (no add-on needed; recorded as unavailable when the client lacks them).
E.on("ENCOUNTER_START",function(id,name,difficulty,size) encounter("client","start",num(id),name,difficulty,size) end)
E.on("ENCOUNTER_END",function(id,name,difficulty,size,success)
    encounter("client","end",num(id),name,difficulty,size,success==1 or success==true)
end)

-- Adapter: name, test whether the add-on is present, setup once per UI session.
local function adapter(name,present,setup) I.adapters[#I.adapters+1]={name=name,present=present,setup=setup} end

adapter("DBM",function() return type(DBM)=="table" and type(DBM.RegisterCallback)=="function" end,function()
    local function on(event,state)
        DBM:RegisterCallback(event,function(_,mod,...)
            if type(mod)~="table" then return end
            local info=type(mod.combatInfo)=="table" and mod.combatInfo or {}
            encounter("dbm",state,text(mod.id) or num(mod.id),text(info.name) or text(mod.localization
                and mod.localization.general and mod.localization.general.name),nil,nil,state=="kill" or nil)
        end)
    end
    on("DBM_Pull","pull"); on("DBM_Kill","kill"); on("DBM_Wipe","wipe")
end)

adapter("BigWigs",function() return type(BigWigsLoader)=="table" and type(BigWigsLoader.RegisterMessage)=="function" end,function()
    local owner={}
    local function on(message,state)
        BigWigsLoader.RegisterMessage(owner,message,function(_,module)
            if type(module)~="table" then return end
            encounter("bigwigs",state,num(module.engageId) or text(module.moduleName),text(module.displayName),
                nil,nil,state=="kill" or nil)
        end)
    end
    on("BigWigs_OnBossEngage","pull"); on("BigWigs_OnBossWin","kill"); on("BigWigs_OnBossWipe","wipe")
end)

adapter("SilverDragon",function() return type(SilverDragon)=="table" and type(SilverDragon.RegisterCallback)=="function" end,function()
    SilverDragon.RegisterCallback(I,"Seen",function(_,id,zone,x,y,dead,source)
        emit("rare.seen",{source="silverdragon",npc=int(num(id)),map=int(num(zone)),
            x=not E.restricted(x) and type(x)=="number" and x or nil,y=not E.restricted(y) and type(y)=="number" and y or nil,
            dead=dead==true or nil,via=text(source)})
    end)
end)

-- Details!: totals of the segment that just ended (all actors of the group, up to 40).
-- R4-159 (owner 18.12.2026: "redundante daten sind der tod"): add-ons cannot read the combat log in Forever, so
-- Details shows what the built-in damage meter computed, which OmniView records itself (combat.damagemeter).
-- Details is read only where the game offers no built-in damage meter.
function I.builtinMeter()
    local M=rawget(_G,"C_DamageMeter")
    if type(M)~="table" or type(M.IsDamageMeterAvailable)~="function" then return false end
    local ok,available=pcall(M.IsDamageMeterAvailable)
    return ok and available==true
end
function I.details()
    if I.builtinMeter() then return end
    if type(Details)~="table" or type(Details.GetCurrentCombat)~="function" then return end
    local combat=read(Details.GetCurrentCombat,Details)
    if type(combat)~="table" or type(combat.GetActorList)~="function" then return end
    local rows,names_seen={},{}
    for attribute,field in pairs({[1]="damage",[2]="healing"}) do
        -- Public API (Details API.lua): combat:GetActorList(attribute) is a numeric list of actors;
        -- actor:name() gives the name, actor.total the amount (damage or healing done).
        local list=type(combat.GetActorList)=="function" and read(combat.GetActorList,combat,attribute)
        if type(list)=="table" then
            for _,actor in ipairs(list) do
                local name=type(actor)=="table" and type(actor.name)=="function" and text(read(actor.name,actor))
                if name and #names_seen<200 then
                    if not rows[name] then rows[name]={damage=0,healing=0}; names_seen[#names_seen+1]=name end
                    rows[name][field]=num(actor.total) or 0
                end
            end
        end
    end
    local names,damage,healing={},{},{}
    for name,r in pairs(rows) do
        if #names<40 and (r.damage>0 or r.healing>0) then names[#names+1]=name; damage[#damage+1]=r.damage; healing[#healing+1]=r.healing end
    end
    if #names>0 then
        emit("combat.meter",{source="details",seconds=num(type(combat.GetCombatTime)=="function" and read(combat.GetCombatTime,combat)),
            names=names,damage=damage,healing=healing})
    end
end
E.on("PLAYER_REGEN_ENABLED",function()
    if C_Timer and C_Timer.After then C_Timer.After(1,I.details) else I.details() end
end)

-- Questie: static quest data for accepted quests. Primary: the documented provider contract
-- (QuestieDB docs/api.md): GetLibQuestieDB(6, addonName) -> LibQuestieDB.Quest.<field>(id) with
-- fields questLevel, requiredLevel, zoneOrSort, startedBy = {npcIds, objectIds, itemIds}.
-- Fallback for older Questie releases: QuestieLoader:ImportModule("QuestieDB").GetQuest(id).
function I.questie(quest)
    local meta
    if type(GetLibQuestieDB)=="function" then
        local db=read(GetLibQuestieDB,6,"OmniView")
        local Q=type(db)=="table" and db.Quest
        if type(Q)=="table" then
            local function field(name) if type(Q[name])=="function" then return read(Q[name],quest) end end
            local started=field("startedBy")
            meta={level=field("questLevel"),requiredLevel=field("requiredLevel"),zone=field("zoneOrSort"),
                npcs=type(started)=="table" and started[1] or nil}
        end
    end
    if not meta and type(QuestieLoader)=="table" and type(QuestieLoader.ImportModule)=="function" then
        local m=read(QuestieLoader.ImportModule,QuestieLoader,"QuestieDB")
        local q=type(m)=="table" and type(m.GetQuest)=="function" and read(m.GetQuest,quest)
        if type(q)=="table" then
            meta={level=q.level or q.questLevel,requiredLevel=q.requiredLevel,zone=q.zoneOrSort,
                npcs=type(q.Starts)=="table" and q.Starts.NPC or nil}
        end
    end
    if not meta then return end
    local starts={}
    if type(meta.npcs)=="table" then
        for _,id in ipairs(meta.npcs) do if #starts<32 and int(id) then starts[#starts+1]=id end end
    end
    emit("quest.meta",{source="questie",quest=quest,level=int(meta.level),requiredLevel=int(meta.requiredLevel),
        zone=num(meta.zone),starts=starts})
end
E.on("QUEST_ACCEPTED",function(a,b)
    local quest=int(b) or int(a)
    if quest then I.questie(quest) end
end)

-- Pawn (globals in Pawn.lua, read from its source 10.12.2026): PawnGetItemData(link) -> item;
-- PawnGetSingleValueFromItem(item, scale) -> value, unenchanted; visible scales via
-- PawnCommon.Scales + PawnIsScaleVisible(name); PawnIsItemDefinitivelyAnUpgrade(link) -> true/false/nil.
-- Called for each item seen in the bags (once per item and session); values in hundredths.
local rated={}
function I.rate(link,id)
    if type(PawnGetItemData)~="function" or type(PawnGetSingleValueFromItem)~="function" then return end
    local key=id or link
    if rated[key] then return end
    rated[key]=true
    local item=read(PawnGetItemData,link)
    if type(item)~="table" then return end
    local scales,values={},{}
    local all=type(PawnCommon)=="table" and PawnCommon.Scales
    if type(all)=="table" then
        for name in pairs(all) do
            local visible=type(PawnIsScaleVisible)~="function" or read(PawnIsScaleVisible,name)
            if visible and type(name)=="string" and #scales<16 then
                local value=read(PawnGetSingleValueFromItem,item,name)
                if not E.restricted(value) and type(value)=="number" then
                    scales[#scales+1]=name; values[#values+1]=math.floor(value*100+0.5)
                end
            end
        end
    end
    local upgrade
    if type(PawnIsItemDefinitivelyAnUpgrade)=="function" then
        local u=read(PawnIsItemDefinitivelyAnUpgrade,link)
        if u==true or u==false then upgrade=u end
    end
    if #scales>0 or upgrade~=nil then
        emit("item.rating",{source="pawn",item=link,itemID=id,scales=scales,values=values,upgrade=upgrade})
    end
end

local ready={}
local function setup()
    for _,a in ipairs(I.adapters) do
        local ok,present=pcall(a.present)
        if ok and present then
            if not ready[a.name] then
                local done,err=pcall(a.setup)
                ready[a.name]=done and "active" or "error"
                if not done then emit("integration.status",{name=a.name,state="error",detail=string.sub(tostring(err),1,160)}) end
            end
            emit("integration.status",{name=a.name,state=ready[a.name]})
        else
            emit("integration.status",{name=a.name,state="absent"})
        end
    end
    for name,probe in pairs({Details=function() return type(Details)=="table" end,
            Questie=function() return type(GetLibQuestieDB)=="function" or type(QuestieLoader)=="table" end,
            Pawn=function() return type(PawnGetItemData)=="function" end}) do
        emit("integration.status",{name=name,state=probe() and "active" or "absent"})
    end
end
E.on("OMNIVIEW_SESSION_STARTED",function() for k in pairs(rated) do rated[k]=nil end; setup() end)
