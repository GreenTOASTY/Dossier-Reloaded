local _,ns=...
-- P5.24 - Further client data found available by diag.api (10.12.2026): loot roll results from the
-- loot history, the game's own calendar holidays, explored areas, lifetime PvP statistics and
-- equipment sets. Read-only: the calendar is not opened or requested, no roll or set is used.
-- Player-created calendar entries (titles written by players) are excluded.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read,bool=E.int,E.text,E.read,E.bool
local H={DELAY=1,MAX=512}
ns.ChronicleJournal=H

local function define(kind,fields) assert(J:RegisterType(kind.."@1","omniview.chronicle",fields)) end
local function emit(kind,f)
    if not kind:find("@") then kind=kind.."@1" end
    if J.active and J.inWorld and not J.loggingOut then return J:Emit(kind,f,int(read(time))) end
end
define("loot.rollresult",{"source:text","key:text","item:text?","itemID:int?","winner:text?","players:texts",
    "kinds:texts","rolls:ints","done:bool?"})
-- P5.29: @1 read the encounter roll states with the classic numbering (need stored as "pass", greed as
-- "disenchant", no roll yet as "transmog"). @2 maps each shape with its own enum and keeps the raw states.
assert(J:RegisterType("loot.rollresult@2","omniview.chronicle",{"source:text","key:text","item:text?","itemID:int?",
    "winner:text?","players:texts","kinds:texts","rolls:ints","states:ints","done:bool?"}))
define("world.holiday",{"title:text","kind:text?","event:int?","starts:text?","ends:text?"})
define("world.explored",{"map:int","areas:ints","overlays:int?"})
define("pvp.stats",{"trigger:text","hk:int?","dk:int?","rank:int?","sessionHK:int?","sessionHonor:int?",
    "yesterdayHK:int?","yesterdayHonor:int?"})
-- enhanced.60 (PvP, ANFORDERUNGSKATALOG A17/A18/A38): weekly honor and rank progress of the classic honor
-- system, and the battleground queue life cycle (queued, invitation, inside, left) with waiting times.
-- Only what the client reports for the own character; nothing is requested, no queue is joined or left.
define("pvp.week",{"trigger:text","thisHK:int?","thisHonor:int?","lastHK:int?","lastDK:int?","lastHonor:int?",
    "lastStanding:int?","rank:int?","progress:int?"})
define("pvp.queue",{"slot:int","status:text","map:text?","waited:int?","estimate:int?","expires:int?","instance:int?"})
define("character.equipset",{"set:int","name:text?","equipped:bool?","slots:ints","items:ints"})

local function num(v)
    if E.restricted(v) or type(v)~="number" or v~=v then return nil end
    return math.floor(v+0.5)
end
local function itemID(link)
    link=text(link)
    return link and tonumber(link:match("|H%a+:(%d+)")) or nil
end
local last={}
local function changed(kind,parts)
    local key=table.concat(parts,"\31")
    if last[kind]==key then return false end
    last[kind]=key
    return true
end
local pending={}
local function later(kind,fn,delay)
    if pending[kind] then return end
    pending[kind]=true
    local run=function() pending[kind]=nil; fn("change") end
    if C_Timer and C_Timer.After then C_Timer.After(delay or H.DELAY,run) else run() end
end

-- Loot history: classic shape (GetItem/GetPlayerInfo) and the encounter shape of newer clients.
H.ROLL={[0]="pass","need","greed","disenchant","transmog"}
-- Enum.EncounterLootDropRollState (confirmed in the real session of 10.12.2026 against the loot lines:
-- need 0, greed 3, not yet rolled 4).
H.ENCOUNTER_ROLL={[0]="need","offspec","transmog","greed","none","pass"}
local function encounterRoll(v)
    local n=num(v)
    local enum=Enum and Enum.EncounterLootDropRollState
    if type(enum)=="table" and n then
        for name,value in pairs(enum) do
            if value==n and type(name)=="string" then
                local map={NeedMainSpec="need",NeedOffSpec="offspec",Transmog="transmog",Greed="greed",NoRoll="none",Pass="pass"}
                return map[name] or name:lower()
            end
        end
    end
    return H.ENCOUNTER_ROLL[n] or tostring(n or "")
end
local function rollKind(v,encounter)
    if type(v)=="string" then return text(v) end
    if encounter then return encounterRoll(v) end
    return H.ROLL[num(v)] or tostring(num(v) or "")
end
local function result(source,key,link,winner,players,kinds,rolls,done,states)
    local parts={tostring(winner),tostring(done)}
    for i,p in ipairs(players) do parts[#parts+1]=p..kinds[i]..rolls[i] end
    if #players>0 and changed("roll"..key,parts) then
        emit("loot.rollresult@2",{source=source,key=key,item=link,itemID=itemID(link),winner=winner,players=players,
            kinds=kinds,rolls=rolls,states=states,done=done})
    end
end
function H.lootHistory()
    local L=C_LootHistory
    if not L then return end
    if L.GetNumItems and L.GetItem and L.GetPlayerInfo then
        for i=1,math.min(num(read(L.GetNumItems)) or 0,64) do
            local rollID,link,count,done,winnerIndex=read(L.GetItem,i)
            local players,kinds,rolls,states,winner={}, {}, {}, {}, nil
            for p=1,math.min(num(count) or 0,40) do
                local name,_,kind,roll,isWinner=read(L.GetPlayerInfo,i,p)
                name=text(name)
                if name then
                    players[#players+1]=name; kinds[#kinds+1]=rollKind(kind); rolls[#rolls+1]=num(roll) or 0
                    states[#states+1]=num(kind) or -1
                    if isWinner==true or p==num(winnerIndex) then winner=name end
                end
            end
            result("classic",tostring(num(rollID) or i),text(link),winner,players,kinds,rolls,bool(done),states)
        end
    elseif L.GetAllEncounterInfos and L.GetSortedDropsForEncounter then
        for _,enc in ipairs(E.table(read(L.GetAllEncounterInfos)) or {}) do
            local encounter=num(type(enc)=="table" and enc.encounterID)
            for index,drop in ipairs(encounter and E.table(read(L.GetSortedDropsForEncounter,encounter)) or {}) do
                if type(drop)=="table" then
                    local players,kinds,rolls,states={}, {}, {}, {}
                    for _,r in ipairs(E.table(drop.rollInfos) or {}) do
                        local name=type(r)=="table" and text(r.playerName)
                        if name and #players<40 then
                            players[#players+1]=name; kinds[#kinds+1]=rollKind(r.state,true); rolls[#rolls+1]=num(r.roll) or 0
                            states[#states+1]=num(r.state) or -1
                        end
                    end
                    local winner=type(drop.winner)=="table" and text(drop.winner.playerName) or nil
                    -- Drops outside a boss encounter share encounter 0 and carry no lootListID: the item
                    -- link keeps them apart, the list position only as a last resort.
                    local list=num(drop.lootListID)
                    local key=encounter..":"..(list and tostring(list) or (itemID(drop.itemHyperlink) and "i"..itemID(drop.itemHyperlink)
                        or "#"..index))
                    result("encounter",key,text(drop.itemHyperlink),winner,players,kinds,rolls,
                        bool(drop.isComplete or winner~=nil),states)
                end
            end
        end
    end
end

-- Calendar holidays of today from the client's cached calendar (never opened here).
H.HOLIDAY_TYPES={HOLIDAY=true,RAID_LOCKOUT=true,RAID_RESET=true,SYSTEM=true}
local function stamp(t)
    if type(t)~="table" then return end
    local y,m,d,h,mi=num(t.year),num(t.month),num(t.monthDay),num(t.hour),num(t.minute)
    if y and m and d then return string.format("%04d-%02d-%02d %02d:%02d",y,m,d,h or 0,mi or 0) end
end
function H.holidays()
    local C=C_Calendar
    if not (C and C.GetNumDayEvents and C.GetDayEvent) then return end
    local now=C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and E.table(read(C_DateAndTime.GetCurrentCalendarTime))
    local day=now and num(now.monthDay)
    if not day then return end
    for i=1,math.min(num(read(C.GetNumDayEvents,0,day)) or 0,32) do
        local e=E.table(read(C.GetDayEvent,0,day,i))
        local kind=e and text(e.calendarType)
        if kind and H.HOLIDAY_TYPES[kind] and text(e.title) then
            local f={title=text(e.title),kind=kind,event=num(e.eventID),starts=stamp(e.startTime),ends=stamp(e.endTime)}
            if changed("holiday"..f.title..tostring(f.starts),{tostring(f.ends)}) then emit("world.holiday",f) end
        end
    end
end

-- Explored areas at the player's position, per map, recorded when they change.
function H.explored()
    local X,M=C_MapExplorationInfo,C_Map
    if not (X and X.GetExploredAreaIDsAtPosition and M and M.GetBestMapForUnit and M.GetPlayerMapPosition) then return end
    local map=num(read(M.GetBestMapForUnit,"player"))
    local pos=map and read(M.GetPlayerMapPosition,map,"player")
    if not pos then return end
    local areas={}
    for _,a in ipairs(E.table(read(X.GetExploredAreaIDsAtPosition,map,pos)) or {}) do
        if num(a) and #areas<H.MAX then areas[#areas+1]=num(a) end
    end
    local overlays=X.GetExploredMapTextures and E.table(read(X.GetExploredMapTextures,map))
    table.sort(areas)
    local f={map=map,areas=areas,overlays=overlays and #overlays or nil}
    if changed("explored"..map,{table.concat(areas,","),tostring(f.overlays)}) then emit("world.explored",f) end
end

function H.pvp(trigger)
    local hk,dk,rank=read(GetPVPLifetimeStats)
    local shk,shonor=read(GetPVPSessionStats)
    local yhk,yhonor=read(GetPVPYesterdayStats)
    local f={trigger=trigger,hk=num(hk),dk=num(dk),rank=num(rank),sessionHK=num(shk),sessionHonor=num(shonor),
        yesterdayHK=num(yhk),yesterdayHonor=num(yhonor)}
    if (f.hk or f.sessionHK) and changed("pvp",{tostring(f.hk),tostring(f.dk),tostring(f.rank),tostring(f.sessionHK),
            tostring(f.sessionHonor)}) then
        emit("pvp.stats",f)
    end
end

function H.pvpWeek(trigger)
    local thk,thonor=read(GetPVPThisWeekStats)
    local lhk,ldk,lhonor,lstanding=read(GetPVPLastWeekStats)
    local rank=read(UnitPVPRank,"player")
    local progress=read(GetPVPRankProgress)
    progress=type(progress)=="number" and not E.restricted(progress) and progress==progress and math.floor(progress*1000+0.5) or nil
    local f={trigger=trigger,thisHK=num(thk),thisHonor=num(thonor),lastHK=num(lhk),lastDK=num(ldk),lastHonor=num(lhonor),
        lastStanding=num(lstanding),rank=num(rank),progress=progress}
    if (f.thisHK or f.lastHK or f.rank) and changed("pvpweek",{tostring(f.thisHK),tostring(f.thisHonor),tostring(f.lastHK),
            tostring(f.lastHonor),tostring(f.lastStanding),tostring(f.rank),tostring(f.progress)}) then
        emit("pvp.week",f)
    end
end
-- One entry per queue slot and status change; "none" after another status means the queue was left
-- or the battleground ended. Times in seconds.
H.QUEUES=3
local queueState={}
function H.pvpQueue()
    if type(GetBattlefieldStatus)~="function" then return end
    local slots=num(read(GetMaxBattlefieldID)) or H.QUEUES
    for i=1,math.min(slots,6) do
        local status,map,instance=read(GetBattlefieldStatus,i)
        status=text(status) or "none"
        map=text(map)
        local key=status.."|"..tostring(map)
        local prev=queueState[i]
        if prev~=key and not (prev==nil and status=="none") then
            queueState[i]=key
            local function sec(fn,div) local v=num(type(fn)=="function" and read(fn,i) or nil); return v and math.floor(v/(div or 1)) or nil end
            emit("pvp.queue",{slot=i,status=status,map=map,instance=num(instance),
                waited=status=="queued" and sec(GetBattlefieldTimeWaited,1000) or nil,
                estimate=status=="queued" and sec(GetBattlefieldEstimatedWaitTime,1000) or nil,
                expires=status=="confirm" and sec(GetBattlefieldPortExpiration) or nil})
        end
    end
end

function H.equipsets()
    local S=C_EquipmentSet
    if not (S and S.GetEquipmentSetIDs and S.GetEquipmentSetInfo) then return end
    for _,id in ipairs(E.table(read(S.GetEquipmentSetIDs)) or {}) do
        id=num(id)
        if id then
            local name,_,_,equipped=read(S.GetEquipmentSetInfo,id)
            local slots,items={},{}
            for slot,item in pairs(S.GetItemIDs and E.table(read(S.GetItemIDs,id)) or {}) do
                if num(slot) and num(item) and num(item)>0 then slots[#slots+1]=num(slot); items[#items+1]=num(item) end
            end
            local parts={tostring(text(name)),tostring(equipped)}
            for i,s in ipairs(slots) do parts[#parts+1]=s..":"..items[i] end
            table.sort(parts)
            if changed("set"..id,parts) then
                emit("character.equipset",{set=id,name=text(name),equipped=bool(equipped),slots=slots,items=items})
            end
        end
    end
end

for _,event in ipairs({"LOOT_HISTORY_ROLL_COMPLETE","LOOT_HISTORY_ROLL_CHANGED","LOOT_HISTORY_FULL_UPDATE",
        "LOOT_HISTORY_UPDATE_DROP","LOOT_HISTORY_UPDATE_ENCOUNTER","LOOT_ROLLS_COMPLETE"}) do
    E.on(event,function() later("loot",H.lootHistory) end)
end
for _,event in ipairs({"CALENDAR_UPDATE_EVENT_LIST","CALENDAR_UPDATE_EVENT"}) do
    E.on(event,function() later("holidays",H.holidays,2) end)
end
for _,event in ipairs({"ZONE_CHANGED","ZONE_CHANGED_INDOORS","ZONE_CHANGED_NEW_AREA","MAP_EXPLORATION_UPDATED",
        "UI_INFO_MESSAGE"}) do
    E.on(event,function() later("explored",H.explored) end)
end
for _,event in ipairs({"PLAYER_PVP_KILLS_CHANGED","HONOR_CURRENCY_UPDATE","PLAYER_PVP_RANK_CHANGED"}) do
    E.on(event,function() later("pvp",H.pvp); later("pvpweek",H.pvpWeek) end)
end
E.on("UPDATE_BATTLEFIELD_STATUS",function() H.pvpQueue() end)
for _,event in ipairs({"EQUIPMENT_SETS_CHANGED","EQUIPMENT_SWAP_FINISHED","PLAYER_EQUIPMENT_CHANGED"}) do
    E.on(event,function() later("sets",H.equipsets,2) end)
end
local function initial(trigger)
    if not (J.active and J.inWorld) then return end
    later("pvp",H.pvp); later("pvpweek",H.pvpWeek); later("queue",H.pvpQueue); later("sets",H.equipsets,2); later("holidays",H.holidays,3); later("explored",H.explored)
end
E.on("OMNIVIEW_SESSION_STARTED",function()
    for k in pairs(last) do last[k]=nil end
    for k in pairs(queueState) do queueState[k]=nil end
    initial("session-start")
end)
E.on("PLAYER_ENTERING_WORLD",function() initial("enter-world") end)
