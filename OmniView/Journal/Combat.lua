local _,ns=...
-- P5.1 - Kills and the units they concern, recorded only from signals the client reports to
-- add-ons: kill and death events, the player's own combat system messages and unit information
-- of visible units. Nothing is inferred from missing data. Other players' public character data
-- (GUID, name, realm, class, race, level, guild) is kept locally by decision of the owner
-- (10.12.2026, PRIVACY.md); it is never published. Chat content is never recorded.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read,bool=E.int,E.text,E.read,E.bool
local K={units={},kills={},names={}}
ns.CombatJournal=K

local function define(kind,fields) assert(J:RegisterType("combat."..kind.."@1","omniview.combat",fields)) end
local function emit(kind,f,at)
    if J.active and J.inWorld and not J.loggingOut then return J:Emit("combat."..kind.."@1",f,at or int(read(time))) end
end
define("unit",{"guid:text","npc:int?","token:text","name:text?","level:int?","classification:text?",
    "creatureType:text?","family:text?","reaction:int?","tapDenied:bool?","maxHealth:int?","dead:bool?",
    "map:int?","x:number?","y:number?"})
define("kill",{"signal:text","guid:text?","unit:ref?","npc:int?","killer:text","name:text?","tapDenied:bool?",
    "map:int?","x:number?","y:number?"})
define("state",{"state:text","map:int?"})
define("target",{"kind:text","guid:text?","unit:ref?","npc:int?"})
define("player",{"guid:text","token:text","name:text?","realm:text?","level:int?","class:int?","race:text?",
    "guild:text?","faction:text?","reaction:int?","map:int?","x:number?","y:number?"})
-- R4-183 (owner 19.12.2026): with the sex; earlier rows stay combat.player@1
assert(J:RegisterType("combat.player@2","omniview.combat",{"guid:text","token:text","name:text?","realm:text?","level:int?",
    "class:int?","race:text?","guild:text?","faction:text?","reaction:int?","map:int?","x:number?","y:number?","sex:int?"}))
define("presence",{"guid:text","stage:text","sighting:int","map:int?","x:number?","y:number?"})
define("killer",{"kill:ref","guid:text","name:text?","realm:text?"})
define("message",{"kind:text","message:text?","name:text?","amount:int?"})
define("threat",{"mob:text","unit:text","tanking:bool?","status:int?","scaled:int?","raw:int?","value:int?"})
-- P5.35 (L7) The model file a creature is drawn with, once per NPC kind and session. Murlocs are
-- "Humanoid" for the API and many carry no "Murloc" in their name; the model groups them.
define("model",{"npc:int","model:int","guid:text?","token:text?"})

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

local models,modelFrame,pendingModel={},nil,nil
local function readModel()
    local p=pendingModel
    if not p or not modelFrame then return end
    local id=int(read(modelFrame.GetModelFileID,modelFrame))
    if id and id>0 then
        pendingModel=nil
        emit("model",{npc=p.npc,model=id,guid=p.guid,token=p.token})
    end
end
-- A hidden, off-screen model widget shows the unit; reading its file ID changes nothing in the game.
local function model(token,guid,npc)
    if not npc or models[npc] or type(CreateFrame)~="function" then return end
    models[npc]=true
    if not modelFrame then
        local ok,f=pcall(CreateFrame,"PlayerModel")
        if not ok or type(f)~="table" then return end
        modelFrame=f
        pcall(f.SetSize,f,1,1); pcall(f.SetAlpha,f,0)
        pcall(f.SetPoint,f,"TOPLEFT",UIParent,"TOPLEFT",-50,50)
        pcall(f.SetScript,f,"OnModelLoaded",readModel)
    end
    pendingModel={npc=npc,guid=guid,token=token:gsub("%d+$","")}
    if pcall(modelFrame.SetUnit,modelFrame,token) then readModel() end
end
K.models=models
local seen,seenCount=K.units,0
local players={}
-- What the game still knows about a player who is no longer visible: name, class, race and sex by GUID.
local CLASS={WARRIOR=1,PALADIN=2,HUNTER=3,ROGUE=4,PRIEST=5,DEATHKNIGHT=6,SHAMAN=7,MAGE=8,WARLOCK=9,MONK=10,DRUID=11,DEMONHUNTER=12,EVOKER=13}
local function known(guid)
    local _,class,_,race,sex,name,realm,level=read(GetPlayerInfoByGUID,guid)
    name,race,realm,level=text(name),text(race),text(realm),int(level)
    if not name or name=="" or not race or race=="" then return end
    return {guid=guid,name=name,realm=realm~="" and realm or nil,class=CLASS[text(class) or ""],race=race,sex=int(sex),
        level=level and level>0 and level or nil}
end
local function writePlayer(f,at)
    if not (J.active and J.inWorld and not J.loggingOut) then return end
    local seq=J:Emit("combat.player@2",f,at or int(read(time)))
    if seq then players[f.guid]=seq end
    return seq
end
-- R4-183: a player who vanished before the details could be read (measured: 21 of 25,322, up to 20 in one evening
-- of another user) is looked up by GUID, again every two seconds while the game is still loading them.
K.LOOKUP_TRIES=15
local lookups={}    -- guid -> {at,map,x,y,tries}
local function lookup(guid,job)
    if players[guid] then lookups[guid]=nil; return end
    if ns.Recording and not ns.Recording.enabled("combat.player@2") then lookups[guid]=nil; return end
    local f=known(guid)
    if f then
        f.token,f.map,f.x,f.y="guid",job.map,job.x,job.y
        writePlayer(f,job.at)
        lookups[guid]=nil
        return
    end
    job.tries=(job.tries or 0)+1
    lookups[guid]=job.tries<K.LOOKUP_TRIES and job or nil
end
K.lookups=lookups
function K.retryLookups()
    local list
    for guid in pairs(lookups) do list=list or {}; list[#list+1]=guid end
    for _,guid in ipairs(list or {}) do lookup(guid,lookups[guid]) end
end
local function playerSnapshot(token,guid)
    if players[guid] then return players[guid] end
    -- QA-054: switched off means not asked, not only "not written"
    if ns.Recording and not ns.Recording.enabled("combat.player@2") then return end
    local map,x,y=position()
    local name,realm=read(UnitName,token)
    local _,_,class=read(UnitClass,token)
    local _,race=read(UnitRace,token)
    local f={guid=guid,token=token:gsub("%d+$",""),name=text(name),realm=text(realm),level=int(read(UnitLevel,token)),
        class=int(class),race=text(race),guild=text((read(GetGuildInfo,token))),faction=text((read(UnitFactionGroup,token))),
        reaction=int(read(UnitReaction,token,"player")),map=map,x=x,y=y,sex=int(read(UnitSex,token))}
    if not f.name or not f.race or not f.class or not f.sex then
        for key,value in pairs(known(guid) or {}) do if f[key]==nil then f[key]=value end end
    end
    return writePlayer(f)
end
K.playerSnapshot=playerSnapshot
local function snapshot(token,force,raw)
    token=text(token)
    if not token then return end
    raw=raw or text(read(UnitGUID,token))
    if raw and raw:find("^Player%-") then
        if raw~=text(read(UnitGUID,"player")) then return playerSnapshot(token,raw) end
        return
    end
    local guid,npc=npcGUID(raw)
    if not guid then return end
    if ns.Recording and not ns.Recording.enabled("combat.unit@1") then return end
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
        if not guid:find("^GameObject") and not guid:find("^Pet") then model(token,guid,npc) end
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

local function kill(signal,guid,killer,attacker)
    local target,npc=npcGUID(guid)
    if not target then return end
    if target==text(read(UnitGUID,"pet")) then
        -- The own pet died; it is not a kill.
        if not K.kills["pet\0"..target..signal] then
            K.kills["pet\0"..target..signal]=true
            emit("state",{state="pet-died",map=(position())})
        end
        return
    end
    local key=signal.."\0"..target
    if K.kills[key] then return end
    local token=tokenFor(target)
    local unit=token and snapshot(token,true) or (seen[target] and seen[target].seq)
    local map,x,y=position()
    local tapDenied
    if token then tapDenied=bool(read(UnitIsTapDenied,token)) end
    local seq=emit("kill",{signal=signal,guid=target,npc=npc,unit=unit,killer=killer,
        tapDenied=tapDenied,map=map,x=x,y=y})
    if seq then
        K.kills[key]=seq; K.last={guid=target,seq=seq,time=int(read(time))}
        attacker=text(attacker)
        if attacker and killer~="player" and killer~="pet" then
            local tok=text(read(UnitTokenFromGUID,attacker))
            local name,realm
            if tok then name,realm=read(UnitName,tok) end
            emit("killer",{kill=seq,guid=attacker,name=text(name),realm=text(realm)})
        end
    end
    return seq
end

E.on("PARTY_KILL",function(attacker,target) kill("party-kill",target,killerOf(attacker),attacker) end)
E.on("UNIT_DIED",function(guid) kill("unit-died",guid,"unknown") end)
-- COMBAT_LOG_EVENT_UNFILTERED is reserved for the Blizzard UI in Forever 1.60.1.71346: even the
-- registration attempt raises the "AddOn blocked" notice (real session 10.12.2026). It is never
-- registered; kills come from PARTY_KILL and UNIT_DIED only.

-- QA-054/065: queries that cost time in a crowd can be left out one by one (Recording.PARTS).
local function part(id)
    local R=ns.Recording
    return not (R and R.part) or R.part(id)
end
-- The own target as a sequence of changes.
E.on("PLAYER_TARGET_CHANGED",function()
    local raw=text(read(UnitGUID,"target"))
    local guid,npc=npcGUID(raw)
    local isPlayer=raw and raw:find("^Player%-")~=nil
    local kind=guid and (raw:match("^(%a+)%-") or "unit"):lower() or isPlayer and "player" or raw and "other" or "none"
    emit("target",{kind=kind,guid=guid or (isPlayer and raw) or nil,npc=npc,unit=(guid or isPlayer) and snapshot("target") or nil})
end)
for event,token in pairs({UPDATE_MOUSEOVER_UNIT="mouseover",PLAYER_SOFT_ENEMY_CHANGED="softenemy"}) do
    E.on(event,function() if part("mouseover") then snapshot(token) end end)
end
-- A nameplate is a client observation, not a distance measurement or an interaction.
-- Pair the callbacks by token: UnitGUID may already be unavailable when the plate is removed.
-- 14.12.2026: turning the camera in a crowd hides and shows the same plates many times a second (measured:
-- 6,237 plate callbacks in 4 minutes in Orgrimmar, up to 1.5 ms each, felt as micro stutter). A sighting
-- now spans short gaps: a plate removed and shown again for the same player within PRESENCE_GAP seconds
-- continues the sighting; "removed" is written once, dated to the real removal, when the gap has passed.
K.PRESENCE_GAP=10
local plates,sighting={},0
local open={}       -- guid -> {id=sighting, tokens=count of visible plates, gone=removal time or nil, map,x,y}
-- The player's own position, read at most four times a second for plate sightings.
local posAt,posMap,posX,posY
local function platePosition()
    local now=read(GetTime)
    if type(now)~="number" or not posAt or now-posAt>=0.25 or now<posAt then
        posAt=type(now)=="number" and now or nil
        posMap,posX,posY=position()
    end
    return posMap,posX,posY
end
local function presence(stage,guid,id,at,map,x,y)
    if not map then map,x,y=platePosition() end
    return emit("presence",{guid=guid,stage=stage,sighting=id,map=map,x=x,y=y},at)
end
-- 14.12.2026 (Orgrimmar, stutter when turning in a crowd): a new plate cost up to 2 ms (reading the player
-- and writing two rows), and turning shows 20-30 new plates at once. The bookkeeping stays immediate and
-- cheap; reading and writing go into a queue worked off with at most QUEUE_MS per frame. Rows keep the time
-- and place of the sighting. If the plate token changed meanwhile, the player is found by GUID; if not
-- visible any more, the details come from the game's own list (lookup).
K.QUEUE_MS=1
local queue,qHead,qTail,qFrame={},1,0,nil
local function drain(all)
    local clock=type(debugprofilestop)=="function" and debugprofilestop
    local start=clock and clock()
    while qHead<=qTail do
        if not all and clock and clock()-start>=K.QUEUE_MS then break end
        local job=queue[qHead]
        queue[qHead]=nil
        qHead=qHead+1
        local token=job.token
        if text(read(UnitGUID,token))~=job.guid then token=text(read(UnitTokenFromGUID,job.guid)) end
        if token then snapshot(token,nil,job.guid) elseif job.id then lookup(job.guid,{at=job.at,map=job.map,x=job.x,y=job.y}) end
        if job.id then presence("appeared",job.guid,job.id,job.at,job.map,job.x,job.y) end
    end
    if qHead>qTail then
        queue,qHead,qTail={},1,0
        if qFrame then qFrame:SetScript("OnUpdate",nil) end
    end
end
local function enqueue(job)
    qTail=qTail+1
    queue[qTail]=job
    if not (type(CreateFrame)=="function" and type(debugprofilestop)=="function") then drain(true); return end
    qFrame=qFrame or CreateFrame("Frame")
    qFrame:SetScript("OnUpdate",function() E.measure("nameplate-queue",drain,false) end)
end
K.drainSightings=function() drain(true) end
K.sightingQueue=function() return qTail-qHead+1 end
-- Writes the removals whose gap has passed (all of them with force, e.g. on leaving the world).
function K.closePresence(now,force)
    if force then drain(true) end
    now=now or int(read(time)) or 0
    for guid,o in pairs(open) do
        if o.gone and (force or now-o.gone>=(ns.Recording and ns.Recording.sightingGap and ns.Recording.sightingGap() or K.PRESENCE_GAP)) then
            open[guid]=nil
            presence("removed",guid,o.id,o.gone,o.map,o.x,o.y)
        end
    end
end
E.on("NAME_PLATE_UNIT_ADDED",function(token)
    token=text(token)
    if not token or not token:match("^nameplate%d+$") then return end
    local withPlayers,withCreatures=part("players"),part("creatures")
    if not withPlayers and not withCreatures then return end
    local guid=text(read(UnitGUID,token))
    if not guid then return end
    if not (guid:sub(1,7)=="Player-" and withPlayers or guid:sub(1,7)~="Player-" and withCreatures) then return end
    if plates[token] and plates[token].guid==guid then return end
    -- If the token was reassigned without a removal callback, the earlier end is unknown: that sighting
    -- ends without a "removed" row once no other plate shows the player.
    local before=plates[token] and open[plates[token].guid]
    if before then
        before.tokens=before.tokens-1
        if before.tokens<=0 and not before.gone then open[plates[token].guid]=nil end
    end
    plates[token]=nil
    if guid:match("^Player%-%d+%-%x%x%x%x%x%x%x%x$") and guid~=text(read(UnitGUID,"player")) then
        local o=open[guid]
        if o then
            -- seen again within the gap (or on a second plate): the same sighting continues
            o.gone=nil
            o.tokens=o.tokens+1
            plates[token]={guid=guid,id=o.id}
            return
        end
        local id=sighting+1
        sighting=id
        plates[token]={guid=guid,id=id}
        open[guid]={id=id,tokens=1}
        local map,x,y=platePosition()
        enqueue({token=token,guid=guid,id=id,at=int(read(time)),map=map,x=x,y=y})
    else
        enqueue({token=token,guid=guid})
    end
end)
-- P5.35 (L1) Inside instances the client withholds PARTY_KILL and UNIT_DIED from add-ons (two real
-- dungeon runs on 11.12.2026: no kill at all). A visible creature (target or nameplate) that turns
-- dead is a death observation with its own signal; credit stays "observed" unless other signals add more.
local function observeDeath(token)
    token=text(token)
    if not token or not (token=="target" or token:find("^nameplate%d+$")) then return end
    if token~="target" and not part("deaths") then return end
    if bool(read(UnitIsDead,token))~=true then return end
    local guid=npcGUID(text(read(UnitGUID,token)))
    if guid and not guid:find("^GameObject") then kill("unit-dead-observed",guid,"unknown") end
end
E.on("UNIT_HEALTH",observeDeath)
E.on("NAME_PLATE_UNIT_REMOVED",function(token)
    token=text(token)
    if not token then return end
    local plate=plates[token]
    if plate then
        plates[token]=nil
        local o=open[plate.guid]
        if o then
            o.tokens=o.tokens-1
            if o.tokens<=0 then
                o.tokens=0
                o.gone=int(read(time))
                o.map,o.x,o.y=platePosition()
            end
        else
            presence("removed",plate.guid,plate.id)
        end
        return
    end
    observeDeath(token)
end)
E.on("UNIT_TARGET",function(unit) if text(unit)=="pet" then snapshot("pettarget") end end)
-- P5.19 Threat of the player and the own pet on the current target, from the client's own threat API
-- Emit every changed readable threat observation. Secret or missing values stay empty.
local threatState={}
local function pct(v)
    if E.restricted(v) or type(v)~="number" or v~=v or v<0 then return end
    return math.floor(v+0.5)
end
local function threat(unit)
    if not UnitDetailedThreatSituation then return end
    if unit=="pet" and not read(UnitExists,"pet") then return end
    local mob=npcGUID(read(UnitGUID,"target"))
    if not mob then return end
    local tanking,status,scaled,rawPct,value=read(UnitDetailedThreatSituation,unit,"target")
    local f={mob=mob,unit=unit,tanking=bool(tanking),status=int(status),scaled=pct(scaled),raw=pct(rawPct),value=pct(value)}
    local key=mob.."|"..unit
    local state=E.key(f,{"tanking","status","scaled","raw","value"})
    if threatState[key]==state then return end
    threatState[key]=state
    emit("threat",f)
end
K.threat=threat
E.on("UNIT_THREAT_SITUATION_UPDATE",function(unit)
    unit=text(unit)
    if unit=="player" or unit=="pet" then threat(unit) end
end)
E.on("UNIT_THREAT_LIST_UPDATE",function(unit)
    if text(unit)=="target" then threat("player"); threat("pet") end
end)
E.on("PLAYER_REGEN_DISABLED",function() emit("state",{state="combat-start",map=(position())}) end)
E.on("PLAYER_REGEN_ENABLED",function() emit("state",{state="combat-end",map=(position())}) end)

-- Own combat system messages (the client's notices to the player, no chat).
local formats
local function patterns()
    if formats then return formats end
    formats={}
    local function add(name,kind)
        local f=_G[name]
        if type(f)~="string" or E.restricted(f) then return end
        -- R4-33 (13.12.2026): placeholders first (also numbered ones like %1$s in German texts), then
        -- escape the rest; the order list maps each capture to its argument number
        local order,n={},0
        -- a doubled %% in a format string is one literal percent sign
        local p=f:gsub("%%%%","\3"):gsub("%%(%d?)%$?([sd])",function(pos,t)
            n=n+1
            order[n]=tonumber(pos) or n
            return t=="s" and "\1" or "\2"
        end)
        p=p:gsub("([%%%(%)%.%+%-%*%?%[%]%^%$])","%%%1"):gsub("\1","(.+)"):gsub("\2","(%%d+)"):gsub("\3","%%%%")
        formats[#formats+1]={pattern="^"..p.."$",kind=kind,order=order}
    end
    add("SELFKILLOTHER","slain")
    add("COMBATLOG_XPGAIN_FIRSTPERSON","xp-kill")
    add("COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED","xp")
    add("UNITDIESOTHER","dies")
    return formats
end
local function message(event,msg)
    local raw=msg
    msg=text(msg)
    if not msg then
        -- Diagnose a message the client delivers but keeps unreadable (secret value).
        if raw~=nil then emit("message",{kind=(event=="CHAT_MSG_COMBAT_XP_GAIN" and "xp" or "death").."-unreadable"}) end
        return
    end
    if #msg>512 then return end
    for _,p in ipairs(patterns()) do
        local caps={msg:match(p.pattern)}
        local args={}
        for i,v in ipairs(caps) do args[p.order[i] or i]=v end
        local a,b=args[1],args[2]
        if a then
            local name,amount=a,b
            if p.kind=="xp" then name,amount=nil,a end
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
-- CHAT_MSG_COMBAT_HOSTILE_DEATH does not exist in Forever 1.60.1.71346 (unavailable-event); not registered.
E.on("CHAT_MSG_COMBAT_XP_GAIN",function(msg) message("CHAT_MSG_COMBAT_XP_GAIN",msg) end)
E.on("PLAYER_LEAVING_WORLD",function() K.closePresence(nil,true); open={}; K.last=nil; plates={} end)
E.on("PLAYER_LOGOUT",function() K.closePresence(nil,true) end)
if C_Timer and type(C_Timer.NewTicker)=="function" then C_Timer.NewTicker(2,function() K.closePresence(); K.retryLookups() end) end
E.on("OMNIVIEW_SESSION_STARTED",function()
    plates,sighting={},0
    for k in pairs(seen) do seen[k]=nil end
    for k in pairs(K.kills) do K.kills[k]=nil end
    for k in pairs(K.names) do K.names[k]=nil end
    for k in pairs(players) do players[k]=nil end
    for k in pairs(threatState) do threatState[k]=nil end
    seenCount=0
end)
