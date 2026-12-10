local _,ns=...
-- P5.1 - Kills and the units they concern, recorded only from signals the client reports to
-- add-ons: kill and death events, the combat log where the client permits it, the player's
-- own combat system messages and unit information of visible units. Nothing is inferred from
-- missing data, and other players are never identified: their GUIDs and names are not stored.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read,bool=E.int,E.text,E.read,E.bool
local K={units={},kills={},names={}}
ns.CombatJournal=K

local function define(kind,fields) assert(J:RegisterType("combat."..kind.."@1","dossier.combat",fields)) end
local function emit(kind,f)
    if J.active and J.inWorld and not J.loggingOut then return J:Emit("combat."..kind.."@1",f,int(read(time))) end
end
define("unit",{"guid:text","npc:int?","token:text","name:text?","level:int?","classification:text?",
    "creatureType:text?","family:text?","reaction:int?","tapDenied:bool?","maxHealth:int?","dead:bool?",
    "map:int?","x:number?","y:number?"})
define("kill",{"signal:text","guid:text?","unit:ref?","npc:int?","killer:text","name:text?","tapDenied:bool?",
    "map:int?","x:number?","y:number?"})
define("state",{"state:text","map:int?"})
define("target",{"kind:text","guid:text?","unit:ref?","npc:int?"})
define("message",{"kind:text","message:text?","name:text?","amount:int?"})

-- Only units that are no player and no foreign player-controlled unit.
local function npcGUID(guid)
    guid=text(guid)
    if not guid or #guid>96 then return end
    local kind=guid:match("^(%a+)%-")
    if kind=="Creature" or kind=="Vehicle" or kind=="GameObject" then return guid,int(tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))) end
    if kind=="Pet" and guid==text(read(UnitGUID,"pet")) then return guid end
end
K.npcGUID=npcGUID

local function position()
    local map=int(read(C_Map and C_Map.GetBestMapForUnit,"player"))
    local pos=map and E.table(read(C_Map.GetPlayerMapPosition,map,"player"))
    local x,y=read(pos and pos.GetXY,pos)
    local function c(n) if not E.restricted(n) and type(n)=="number" and n>=0 and n<=1 then return n end end
    return map,c(x),c(y)
end

local seen,seenCount=K.units,0
local function snapshot(token,force)
    token=text(token)
    if not token then return end
    local guid,npc=npcGUID(read(UnitGUID,token))
    if not guid then return end
    local dead=bool(read(UnitIsDead,token))
    if seen[guid] and not force and not (dead and not seen[guid].dead) then return seen[guid].seq end
    local map,x,y=position()
    local f={guid=guid,npc=npc,token=token:gsub("%d+$",""),name=text(read(UnitName,token)),
        level=int(read(UnitLevel,token)),classification=text(read(UnitClassification,token)),
        creatureType=text(read(UnitCreatureType,token)),family=text(read(UnitCreatureFamily,token)),
        reaction=int(read(UnitReaction,token,"player")),tapDenied=bool(read(UnitIsTapDenied,token)),
        maxHealth=int(read(UnitHealthMax,token)),dead=dead,map=map,x=x,y=y}
    local seq=emit("unit",f)
    if seq then
        if not seen[guid] then seenCount=seenCount+1 end
        -- A runaway guard, not a sampling limit: the table restarts, later sightings are re-emitted.
        if seenCount>50000 then for k in pairs(seen) do seen[k]=nil end; seenCount=1 end
        seen[guid]={seq=seq,dead=dead}
        if f.name then K.names[f.name]=true end
    end
    return seq
end
K.snapshot=snapshot

local function tokenFor(guid)
    local token=text(read(UnitTokenFromGUID,guid))
    if token then return token end
    for _,unit in ipairs({"target","mouseover","softenemy","pettarget","focus"}) do
        if text(read(UnitGUID,unit))==guid then return unit end
    end
end

local function killerOf(guid,flags)
    guid=text(guid)
    if guid then
        if guid==text(read(UnitGUID,"player")) then return "player" end
        if guid==text(read(UnitGUID,"pet")) then return "pet" end
        local token=text(read(UnitTokenFromGUID,guid))
        if token and (token:find("^party") or token:find("^raid")) then return "group" end
    end
    flags=int(flags)
    if flags and bit and bit.band then
        local ok,mine=pcall(bit.band,flags,0x00000001)
        if ok and mine==1 then return "mine" end
    end
    return guid and "other" or "unknown"
end

local function kill(signal,guid,killer)
    local target,npc=npcGUID(guid)
    if not target then return end
    local key=signal.."\0"..target
    if K.kills[key] then return end
    local token=tokenFor(target)
    local unit=token and snapshot(token,true) or (seen[target] and seen[target].seq)
    local map,x,y=position()
    local tapDenied
    if token then tapDenied=bool(read(UnitIsTapDenied,token)) end
    local seq=emit("kill",{signal=signal,guid=target,npc=npc,unit=unit,killer=killer,
        tapDenied=tapDenied,map=map,x=x,y=y})
    if seq then K.kills[key]=seq; K.last={guid=target,seq=seq,time=int(read(time))} end
    return seq
end

E.on("PARTY_KILL",function(attacker,target) kill("party-kill",target,killerOf(attacker)) end)
E.on("UNIT_DIED",function(guid) kill("unit-died",guid,"unknown") end)
-- The combat log is read only where the client allows the registration; otherwise a
-- diagnostic records the event as unavailable. Only the two death subevents are kept here.
E.on("COMBAT_LOG_EVENT_UNFILTERED",function()
    local _,sub,_,source,_,flags,_,dest=read(CombatLogGetCurrentEventInfo)
    if sub=="PARTY_KILL" then kill("combat-log-party-kill",dest,killerOf(source,flags))
    elseif sub=="UNIT_DIED" then kill("combat-log-unit-died",dest,"unknown") end
end)

-- The own target as a sequence of changes; players are recorded only as the kind "player".
E.on("PLAYER_TARGET_CHANGED",function()
    local raw=text(read(UnitGUID,"target"))
    local guid,npc=npcGUID(raw)
    local kind=guid and (raw:match("^(%a+)%-") or "unit"):lower() or raw and (raw:find("^Player%-") and "player" or "other") or "none"
    emit("target",{kind=kind,guid=guid,npc=npc,unit=guid and snapshot("target") or nil})
end)
for event,token in pairs({UPDATE_MOUSEOVER_UNIT="mouseover",PLAYER_SOFT_ENEMY_CHANGED="softenemy"}) do
    E.on(event,function() snapshot(token) end)
end
E.on("NAME_PLATE_UNIT_ADDED",function(token) snapshot(token) end)
E.on("UNIT_TARGET",function(unit) if text(unit)=="pet" then snapshot("pettarget") end end)
E.on("PLAYER_REGEN_DISABLED",function() emit("state",{state="combat-start",map=(position())}) end)
E.on("PLAYER_REGEN_ENABLED",function() emit("state",{state="combat-end",map=(position())}) end)

-- Own combat system messages. A counterpart name is kept only when it is the name of a non-player
-- unit seen in this session, so messages about other players never store a player name. Death
-- lines of unknown units keep neither text nor name; their count stays observable.
local formats
local function patterns()
    if formats then return formats end
    formats={}
    local function add(name,kind)
        local f=_G[name]
        if type(f)~="string" or E.restricted(f) then return end
        local p=f:gsub("([%(%)%.%+%-%*%?%[%]%^%$])","%%%1"):gsub("%%%d?%$?s","(.+)"):gsub("%%%d?%$?d","(%%d+)")
        formats[#formats+1]={pattern="^"..p.."$",kind=kind}
    end
    add("SELFKILLOTHER","slain")
    add("COMBATLOG_XPGAIN_FIRSTPERSON","xp-kill")
    add("COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED","xp")
    add("UNITDIESOTHER","dies")
    return formats
end
local function message(event,msg)
    msg=text(msg)
    if not msg or #msg>512 then return end
    for _,p in ipairs(patterns()) do
        local a,b=msg:match(p.pattern)
        if a then
            local name,amount=a,b
            if p.kind=="xp" then name,amount=nil,a end
            if name and not K.names[name] then
                emit("message",{kind=p.kind.."-unknown-unit",amount=int(tonumber(amount))})
                return
            end
            emit("message",{kind=p.kind,message=msg,name=name,amount=int(tonumber(amount))})
            if p.kind=="slain" then
                local map,x,y=position()
                emit("kill",{signal="self-slain-message",killer="player",name=name,map=map,x=x,y=y})
            end
            return
        end
    end
    emit("message",{kind=event=="CHAT_MSG_COMBAT_XP_GAIN" and "xp-unparsed" or "death-unparsed"})
end
E.on("CHAT_MSG_COMBAT_HOSTILE_DEATH",function(msg) message("CHAT_MSG_COMBAT_HOSTILE_DEATH",msg) end)
E.on("CHAT_MSG_COMBAT_XP_GAIN",function(msg) message("CHAT_MSG_COMBAT_XP_GAIN",msg) end)
E.on("PLAYER_LEAVING_WORLD",function() K.last=nil end)
E.on("DOSSIER_SESSION_STARTED",function()
    for k in pairs(seen) do seen[k]=nil end
    for k in pairs(K.kills) do K.kills[k]=nil end
    for k in pairs(K.names) do K.names[k]=nil end
    seenCount=0
end)
