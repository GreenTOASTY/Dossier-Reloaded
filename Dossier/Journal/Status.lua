local _,ns=...
-- P5.26 - Remaining state the client exposes: transmog shown per slot, key bindings, group finder
-- results of the player's own search (without player-written titles and comments), spell and item
-- cooldowns, tooltip lines of equipped items (C_TooltipInfo data, no frame scanning), player status
-- flags, raid target markers and the hunter's stable. Read-only: nothing is searched, bound, marked
-- or swapped here.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read,bool=E.int,E.text,E.read,E.bool
local S={DELAY=0.5,COOLDOWN_LIMIT=5000,GCD=1600,MAX_LINES=40}
ns.StatusJournal=S

local function define(kind,fields) assert(J:RegisterType(kind.."@1","dossier.status",fields)) end
local function emit(kind,f)
    if J.active and J.inWorld and not J.loggingOut then return J:Emit(kind.."@1",f,int(read(time))) end
end
define("transmog.slots",{"slots:ints","bases:ints","applied:ints","hidden:ints"})
define("character.bindings",{"part:int","commands:texts","keys:texts"})
define("group.listing",{"total:int?","results:ints","activities:ints","leaders:texts","members:ints","ages:ints","levels:ints"})
define("cooldown.start",{"kind:text","id:int","duration:int","remaining:int?","slot:int?"})
define("item.tooltip",{"slot:int","item:int?","link:text","lines:texts"})
define("player.status",{"afk:bool?","dnd:bool?","pvp:bool?","ffa:bool?","ghost:bool?","dead:bool?","resting:bool?",
    "combat:bool?","mounted:bool?"})
define("raid.marker",{"unit:text","guid:text?","name:text?","marker:int?"})
define("pet.stable",{"slots:ints","names:texts","levels:ints","families:texts","creatures:ints"})

local function num(v,scale)
    if E.restricted(v) or type(v)~="number" or v~=v then return nil end
    return math.floor(v*(scale or 1)+0.5)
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
local function later(kind,fn,delay,...)
    if pending[kind] then return end
    pending[kind]=true
    local n,args=select("#",...),{...}
    local run=function() pending[kind]=nil; fn(unpack(args,1,n)) end
    if C_Timer and C_Timer.After then C_Timer.After(delay or S.DELAY,run) else run() end
end

-- Transmog shown per slot (base appearance and the applied one).
S.SLOTS={1,3,4,5,6,7,8,9,10,15,16,17,19}
S.SLOT_NAMES={[1]="HEADSLOT",[3]="SHOULDERSLOT",[4]="SHIRTSLOT",[5]="CHESTSLOT",[6]="WAISTSLOT",[7]="LEGSSLOT",
    [8]="FEETSLOT",[9]="WRISTSLOT",[10]="HANDSSLOT",[15]="BACKSLOT",[16]="MAINHANDSLOT",[17]="SECONDARYHANDSLOT",[19]="TABARDSLOT"}
function S.transmog()
    local T,U=C_Transmog,TransmogUtil
    if not (T and T.GetSlotVisualInfo and U and U.GetTransmogLocation) then return end
    local appearance=Enum and Enum.TransmogType and Enum.TransmogType.Appearance or 0
    local main=Enum and Enum.TransmogModification and Enum.TransmogModification.Main or 0
    local f={slots={},bases={},applied={},hidden={}}
    for _,slot in ipairs(S.SLOTS) do
        local location=read(U.GetTransmogLocation,slot,appearance,main)
        local info=location and E.table(read(T.GetSlotVisualInfo,location))
        if not info then
            location=read(U.GetTransmogLocation,S.SLOT_NAMES[slot],appearance,main) or location
            info=location and E.table(read(T.GetSlotVisualInfo,location))
        end
        if info then
            f.slots[#f.slots+1]=slot; f.bases[#f.bases+1]=num(info.baseVisualID) or 0
            f.applied[#f.applied+1]=num(info.appliedVisualID) or 0; f.hidden[#f.hidden+1]=info.isHideVisual==true and 1 or 0
        else
            local _,baseVisual,_,appliedVisual,_,_,_,hide=read(T.GetSlotVisualInfo,location)
            if num(baseVisual) then
                f.slots[#f.slots+1]=slot; f.bases[#f.bases+1]=num(baseVisual); f.applied[#f.applied+1]=num(appliedVisual) or 0
                f.hidden[#f.hidden+1]=hide==true and 1 or 0
            end
        end
    end
    if #f.slots<#S.SLOTS and ns.NoticeJournal then ns.NoticeJournal.note("transmog",{{"slots",#f.slots}}) end
    if #f.slots>0 and changed("transmog",{table.concat(f.bases,","),table.concat(f.applied,","),table.concat(f.hidden,"")}) then
        emit("transmog.slots",f)
    end
end
for _,event in ipairs({"TRANSMOGRIFY_SUCCESS","TRANSMOGRIFY_UPDATE","PLAYER_EQUIPMENT_CHANGED"}) do
    E.on(event,function() later("transmog",S.transmog,1) end)
end

-- Key bindings that have a key (own configuration).
function S.bindings()
    if type(GetNumBindings)~="function" or type(GetBinding)~="function" then return end
    local commands,keys={},{}
    for i=1,math.min(num(read(GetNumBindings)) or 0,3000) do
        local command,_,key1,key2=read(GetBinding,i)
        command=text(command)
        local k1,k2=text(key1),text(key2)
        if command and (k1 or k2) then
            commands[#commands+1]=command; keys[#keys+1]=(k1 or "")..(k2 and ("|"..k2) or "")
        end
    end
    if #commands==0 or not changed("bindings",{table.concat(commands,","),table.concat(keys,",")}) then return end
    local part=1
    repeat
        local c,k={},{}
        for i=(part-1)*512+1,math.min(#commands,part*512) do c[#c+1]=commands[i]; k[#k+1]=keys[i] end
        emit("character.bindings",{part=part,commands=c,keys=k})
        part=part+1
    until (part-1)*512>=#commands
end
E.on("UPDATE_BINDINGS",function() later("bindings",S.bindings,2) end)

-- Group finder results of the player's own search. Listing titles and comments are written by
-- players and are left out; only activity, leader, size, age and item level requirement are kept.
function S.listings()
    local L=C_LFGList
    if not (L and L.GetSearchResults and L.GetSearchResultInfo) then return end
    local total,list=read(L.GetSearchResults)
    list=E.table(list) or E.table(total) or {}
    local f={total=num(total),results={},activities={},leaders={},members={},ages={},levels={}}
    for _,id in ipairs(list) do
        local r=num(id) and E.table(read(L.GetSearchResultInfo,id))
        if r and #f.results<200 then
            local activity=num(r.activityID) or (type(r.activityIDs)=="table" and num(r.activityIDs[1]))
            f.results[#f.results+1]=num(id); f.activities[#f.activities+1]=activity or 0
            f.leaders[#f.leaders+1]=text(r.leaderName) or ""; f.members[#f.members+1]=num(r.numMembers) or 0
            f.ages[#f.ages+1]=num(r.age) or 0; f.levels[#f.levels+1]=num(r.requiredItemLevel) or 0
        end
    end
    if #f.results>0 and changed("listings",{table.concat(f.results,","),table.concat(f.members,",")}) then emit("group.listing",f) end
end
for _,event in ipairs({"LFG_LIST_SEARCH_RESULTS_RECEIVED","LFG_LIST_SEARCH_RESULT_UPDATED"}) do
    E.on(event,function() later("listings",S.listings,2) end)
end

-- Cooldowns: started by the player's own successful casts; trinket and item slots on cooldown updates.
local cooldowns=0
local function cooldownOf(id)
    if C_Spell and C_Spell.GetSpellCooldown then
        local c=E.table(read(C_Spell.GetSpellCooldown,id))
        if c then return c.startTime,c.duration end
    end
    local start,duration=read(GetSpellCooldown,id)
    return start,duration
end
function S.spellCooldown(id)
    id=num(id)
    if not id or cooldowns>=S.COOLDOWN_LIMIT then return end
    local start,duration=cooldownOf(id)
    local d=num(duration,1000)
    if d and d>S.GCD then
        local now=read(GetTime)
        local remaining=type(now)=="number" and num(start) and num((start+duration-now),1000) or nil
        if changed("spellcd"..id,{tostring(num(start,1000))}) then
            cooldowns=cooldowns+1
            emit("cooldown.start",{kind="spell",id=id,duration=d,remaining=remaining})
        end
    end
end
E.on("UNIT_SPELLCAST_SUCCEEDED",function(unit,_,spell) if unit=="player" then later("cd"..tostring(spell),S.spellCooldown,0.1,spell) end end)
function S.itemCooldowns()
    if type(GetInventoryItemCooldown)~="function" then return end
    for _,slot in ipairs({13,14,1,2,3,5,6,7,8,9,10,11,12,15,16,17}) do
        local start,duration=read(GetInventoryItemCooldown,"player",slot)
        local d=num(duration,1000)
        if d and d>S.GCD and cooldowns<S.COOLDOWN_LIMIT and changed("itemcd"..slot,{tostring(num(start,1000))}) then
            local now=read(GetTime)
            cooldowns=cooldowns+1
            emit("cooldown.start",{kind="item",id=itemID(read(GetInventoryItemLink,"player",slot)) or 0,duration=d,slot=slot,
                remaining=type(now)=="number" and num(start) and num(start+duration-now,1000) or nil})
        end
    end
end
E.on("BAG_UPDATE_COOLDOWN",function() later("itemcd",S.itemCooldowns,0.2) end)

-- Tooltip lines of equipped items from the client's tooltip data (no hidden tooltip frame).
function S.tooltips()
    local T=C_TooltipInfo
    if not (T and T.GetInventoryItem) then return end
    for slot=1,19 do
        local link=text(read(GetInventoryItemLink,"player",slot))
        if link and changed("tooltip"..slot,{link}) then
            local data=E.table(read(T.GetInventoryItem,"player",slot))
            local lines={}
            for _,line in ipairs(data and E.table(data.lines) or {}) do
                if type(line)=="table" and #lines<S.MAX_LINES then
                    local l,r=text(line.leftText),text(line.rightText)
                    if l or r then lines[#lines+1]=(l or "")..(r and ("\t"..r) or "") end
                end
            end
            if #lines>0 then emit("item.tooltip",{slot=slot,item=itemID(link),link=link,lines=lines}) end
        end
    end
end
E.on("PLAYER_EQUIPMENT_CHANGED",function() later("tooltips",S.tooltips,1) end)

function S.status()
    local f={afk=bool(read(UnitIsAFK,"player")),dnd=bool(read(UnitIsDND,"player")),pvp=bool(read(UnitIsPVP,"player")),
        ffa=bool(read(UnitIsPVPFreeForAll,"player")),ghost=bool(read(UnitIsGhost,"player")),dead=bool(read(UnitIsDead,"player")),
        resting=bool(read(IsResting)),combat=bool(read(UnitAffectingCombat,"player")),mounted=bool(read(IsMounted))}
    local parts={}
    for _,k in ipairs({"afk","dnd","pvp","ffa","ghost","dead","resting","combat","mounted"}) do parts[#parts+1]=tostring(f[k]) end
    if changed("status",parts) then emit("player.status",f) end
end
for _,event in ipairs({"PLAYER_FLAGS_CHANGED","UNIT_FACTION","PLAYER_UPDATE_RESTING","PLAYER_REGEN_DISABLED",
        "PLAYER_REGEN_ENABLED","PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST","PLAYER_MOUNT_DISPLAY_CHANGED"}) do
    E.on(event,function(unit) if unit==nil or unit=="player" or type(unit)~="string" then later("status",S.status,0.2) end end)
end

S.MARK_UNITS={"player","target","focus","pet","party1","party2","party3","party4"}
function S.markers()
    if type(GetRaidTargetIndex)~="function" then return end
    for _,unit in ipairs(S.MARK_UNITS) do
        local guid=text(read(UnitGUID,unit))
        if guid then
            local marker=num(read(GetRaidTargetIndex,unit))
            if changed("mark"..guid,{tostring(marker)}) and (marker or last["seenmark"..guid]) then
                last["seenmark"..guid]=true
                emit("raid.marker",{unit=unit,guid=guid,name=text(read(UnitName,unit)),marker=marker})
            end
        end
    end
end
E.on("RAID_TARGET_UPDATE",function() later("markers",S.markers,0.2) end)
E.on("PLAYER_TARGET_CHANGED",function() later("markers",S.markers,0.2) end)

-- Hunter stable (current pet and stabled pets).
function S.stable()
    local f={slots={},names={},levels={},families={},creatures={}}
    local I=C_StableInfo
    if I and I.GetStablePetInfo then
        for slot=1,210 do
            local p=E.table(read(I.GetStablePetInfo,slot))
            if p and text(p.name) then
                f.slots[#f.slots+1]=slot; f.names[#f.names+1]=text(p.name); f.levels[#f.levels+1]=num(p.level) or 0
                f.families[#f.families+1]=text(p.familyName) or ""; f.creatures[#f.creatures+1]=num(p.creatureID) or 0
            end
        end
    elseif type(GetStablePetInfo)=="function" then
        for slot=0,10 do
            local _,name,level,family=read(GetStablePetInfo,slot)
            if text(name) then
                f.slots[#f.slots+1]=slot; f.names[#f.names+1]=text(name); f.levels[#f.levels+1]=num(level) or 0
                f.families[#f.families+1]=text(family) or ""; f.creatures[#f.creatures+1]=0
            end
        end
    else
        return
    end
    if #f.slots>0 and changed("stable",{table.concat(f.names,","),table.concat(f.levels,",")}) then emit("pet.stable",f) end
end
for _,event in ipairs({"PET_STABLE_SHOW","PET_STABLE_UPDATE"}) do E.on(event,function() later("stable",S.stable,0.5) end) end

local function initial()
    if not (J.active and J.inWorld) then return end
    later("transmog",S.transmog,3); later("bindings",S.bindings,4); later("tooltips",S.tooltips,5); later("status",S.status,1)
end
E.on("DOSSIER_SESSION_STARTED",function()
    for k in pairs(last) do last[k]=nil end
    cooldowns=0
    initial()
end)
E.on("PLAYER_ENTERING_WORLD",initial)
