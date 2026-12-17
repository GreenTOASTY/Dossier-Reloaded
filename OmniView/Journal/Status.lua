local _,ns=...
-- P5.26 - Remaining state the client exposes: transmog shown per slot, key bindings, group finder
-- results of the player's own search (without player-written titles and comments), spell and item
-- cooldowns, tooltip lines of equipped items (C_TooltipInfo data, no frame scanning), player status
-- flags, raid target markers and the hunter's stable. Read-only: nothing is searched, bound, marked
-- or swapped here.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read,bool=E.int,E.text,E.read,E.bool
local S={DELAY=0.5,GCD=1600,MAX_LINES=40}
ns.StatusJournal=S

local function define(kind,fields) assert(J:RegisterType(kind.."@1","omniview.status",fields)) end
local function emit(kind,f)
    if J.active and J.inWorld and not J.loggingOut then return J:Emit(kind.."@1",f,int(read(time))) end
end
define("transmog.slots",{"slots:ints","bases:ints","applied:ints","hidden:ints"})
define("character.bindings",{"part:int","commands:texts","keys:texts"})
assert(J:RegisterType("character.bindings@2","omniview.status",{"part:int","parts:int","commands:texts","keys:texts"}))
define("group.listing",{"total:int?","results:ints","activities:ints","leaders:texts","members:ints","ages:ints","levels:ints"})
define("cooldown.start",{"kind:text","id:int","duration:int","remaining:int?","slot:int?"})
define("item.tooltip",{"slot:int","item:int?","link:text","lines:texts"})
define("player.status",{"afk:bool?","dnd:bool?","pvp:bool?","ffa:bool?","ghost:bool?","dead:bool?","resting:bool?",
    "combat:bool?","mounted:bool?"})
define("raid.marker",{"unit:text","guid:text?","name:text?","marker:int?"})
define("pet.stable",{"slots:ints","names:texts","levels:ints","families:texts","creatures:ints"})
-- P5.29: ready checks, duel course and the breath/fatigue/feign timers (mirror timers).
define("group.readycheck",{"stage:text","name:text?","unit:text?","ready:bool?","seconds:int?"})
define("duel.state",{"stage:text","opponent:text?"})
define("player.timer",{"timer:text","stage:text","value:int?","max:int?","scale:number?","paused:bool?","label:text?"})
-- 13.12.2026 event inventory: combat feedback of the own character and pet (the floating numbers on the
-- portrait) and loss of control (fear, taxi, cinematics). Forever passes the amount as a secret value;
-- it is then left out, never worked around.
define("combat.feedback",{"unit:text","action:text","flag:text?","amount:int?","school:int?"})
define("player.control",{"stage:text"})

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
    local failure,fallback
    local noLocation=0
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
            else
                if not location then noLocation=noLocation+1 end
                if not failure and location then
                    local ok,err=pcall(T.GetSlotVisualInfo,location)
                    failure=ok and ("result:"..type(err)) or tostring(err):sub(1,120)
                end
                -- Without slot data the equipped item's own appearance is the base; applied stays -1
                -- (unknown), never 0 (= nothing applied).
                local link=text(read(GetInventoryItemLink,"player",slot))
                local C=C_TransmogCollection
                local appearance=link and C and C.GetItemInfo and num((read(C.GetItemInfo,link)))
                if appearance then
                    fallback=(fallback or 0)+1
                    f.slots[#f.slots+1]=slot; f.bases[#f.bases+1]=appearance; f.applied[#f.applied+1]=-1; f.hidden[#f.hidden+1]=0
                end
            end
        end
    end
    if (failure or fallback) and ns.NoticeJournal then
        ns.NoticeJournal.note("transmog",{{"slots",#f.slots},{"fallback",fallback or 0},{"error",failure or ""},
            {"noLocation",noLocation}})
    end
    if #f.slots>0 and changed("transmog",{table.concat(f.bases,","),table.concat(f.applied,","),table.concat(f.hidden,"")}) then
        emit("transmog.slots",f)
    end
end
for _,event in ipairs({"TRANSMOGRIFY_SUCCESS","TRANSMOGRIFY_UPDATE","PLAYER_EQUIPMENT_CHANGED"}) do
    E.on(event,function() later("transmog",S.transmog,1) end)
end

-- Read configuration only. Each part belongs to one complete observation; the empty list is meaningful.
local function boundKeys(command,_,...)
    if E.restricted(command) then return nil end
    command=text(command)
    if not command or command=="" then return false end
    local keys={}
    for i=1,select("#",...) do
        local value=select(i,...)
        if E.restricted(value) then return nil end
        local key=text(value)
        if key and key~="" then keys[#keys+1]=key end
    end
    return command,keys
end

function S.bindings()
    if not J.active or not J.inWorld or J.loggingOut or type(GetBinding)~="function" then return end
    local count=int(read(GetNumBindings))
    if not count or count<1 or count>3000 then return end
    local commands,keys,seenCommand={},{},false
    for i=1,count do
        local ok,command,found=pcall(function() return boundKeys(GetBinding(i)) end)
        if not ok or command==nil then return end
        if command then
            seenCommand=true
            for _,key in ipairs(found) do commands[#commands+1]=command; keys[#keys+1]=key end
        end
    end
    if not seenCommand then return end
    local at=int(read(time))
    if not at then return end
    local signature=table.concat(commands,"\30").."\31"..table.concat(keys,"\30")
    if last.bindings==signature then return end
    local parts=math.max(1,math.ceil(#commands/512))
    for part=1,parts do
        local c,k={},{}
        for i=(part-1)*512+1,math.min(#commands,part*512) do c[#c+1]=commands[i]; k[#k+1]=keys[i] end
        if not J:Emit("character.bindings@2",{part=part,parts=parts,commands=c,keys=k},at) then return end
    end
    last.bindings=signature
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
local function cooldownOf(id)
    if C_Spell and C_Spell.GetSpellCooldown then
        local c=E.table(read(C_Spell.GetSpellCooldown,id))
        if c then return c.startTime,c.duration end
    end
    local start,duration=read(GetSpellCooldown,id)
    return start,duration
end
-- 14.12.2026 (owner: "wie oft hatte ich kurz vor meinem Tod einen Zauber bis zu 1 Sekunde auf Abklingzeit?"):
-- start and duration give the remaining time at every moment. A running cooldown is checked again on every
-- SPELL_UPDATE_COOLDOWN, so a shortened, extended or reset cooldown is a new row too (reset: duration 0).
local active={}   -- spell id -> expected end (GetTime seconds)
function S.spellCooldown(id)
    id=num(id)
    if not id then return end
    local start,duration=cooldownOf(id)
    local d=scaled(duration,1000)
    local now=read(GetTime)
    if d and d>S.GCD then
        local remaining=type(now)=="number" and num(start) and scaled((start+duration-now),1000) or nil
        if changed("spellcd"..id,{tostring(scaled(start,1000)),tostring(d)}) then
            emit("cooldown.start",{kind="spell",id=id,duration=d,remaining=remaining})
        end
        if num(start) then active[id]=start+duration end
    elseif active[id] then
        -- ended before its time (reset) or simply over
        if type(now)=="number" and active[id]-now>0.3 and changed("spellcd"..id,{"reset",tostring(now)}) then
            emit("cooldown.start",{kind="spell",id=id,duration=0,remaining=0})
        end
        active[id]=nil
    end
end
function S.recheckCooldowns()
    local now=read(GetTime)
    for id,stop in pairs(active) do
        if type(now)=="number" and stop<now then active[id]=nil else S.spellCooldown(id) end
    end
end
E.on("UNIT_SPELLCAST_SUCCEEDED",function(unit,_,spell) if unit=="player" then later("cd"..tostring(spell),S.spellCooldown,0.1,spell) end end)
E.on("SPELL_UPDATE_COOLDOWN",function() if next(active) then later("cdcheck",S.recheckCooldowns,0.1) end end)
function S.itemCooldowns()
    if type(GetInventoryItemCooldown)~="function" then return end
    for _,slot in ipairs({13,14,1,2,3,5,6,7,8,9,10,11,12,15,16,17}) do
        local start,duration=read(GetInventoryItemCooldown,"player",slot)
        local d=scaled(duration,1000)
        if d and d>S.GCD and changed("itemcd"..slot,{tostring(scaled(start,1000))}) then
            local now=read(GetTime)
            emit("cooldown.start",{kind="item",id=itemID(read(GetInventoryItemLink,"player",slot)) or 0,duration=d,slot=slot,
                remaining=type(now)=="number" and num(start) and scaled(start+duration-now,1000) or nil})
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

S.MARK_UNITS={"player","target","focus","pet","mouseover","party1","party2","party3","party4"}
-- Raid members and visible nameplates carry markers too (a marked mob need not be the target).
for i=1,40 do S.MARK_UNITS[#S.MARK_UNITS+1]="raid"..i end
for i=1,40 do S.MARK_UNITS[#S.MARK_UNITS+1]="nameplate"..i end
function S.markers(probe)
    if type(GetRaidTargetIndex)~="function" then
        if probe and ns.NoticeJournal then ns.NoticeJournal.note("markers",{{"api",type(GetRaidTargetIndex)}}) end
        return
    end
    local found=false
    for _,unit in ipairs(S.MARK_UNITS) do
        local guid=text(read(UnitGUID,unit))
        if guid then
            local marker=num(read(GetRaidTargetIndex,unit))
            if marker then found=true end
            if changed("mark"..guid,{tostring(marker)}) and (marker or last["seenmark"..guid]) then
                last["seenmark"..guid]=true
                emit("raid.marker",{unit=unit,guid=guid,name=text(read(UnitName,unit)),marker=marker})
            end
        end
    end
    -- The real session of 11.12.2026 had 30 RAID_TARGET_UPDATE and no marker: show what the client returns.
    if probe and not found and ns.NoticeJournal then
        local raw=read(GetRaidTargetIndex,"target")
        ns.NoticeJournal.note("markers",{{"target",E.restricted(raw) and "secret" or type(raw)},
            {"guid",E.restricted(read(UnitGUID,"target")) and "secret" or type(read(UnitGUID,"target"))}})
    end
end
E.on("RAID_TARGET_UPDATE",function() later("markers",S.markers,0.2,true) end)
E.on("PLAYER_TARGET_CHANGED",function() later("markers",S.markers,0.2) end)

-- Ready checks: who started it, every answer, the end.
E.on("READY_CHECK",function(initiator,seconds)
    emit("group.readycheck",{stage="start",name=text(initiator),seconds=num(seconds)})
end)
E.on("READY_CHECK_CONFIRM",function(unit,ready)
    unit=text(unit)
    emit("group.readycheck",{stage="confirm",unit=unit,name=unit and text(read(UnitName,unit)),ready=bool(ready)})
end)
E.on("READY_CHECK_FINISHED",function(preempted)
    emit("group.readycheck",{stage=preempted==true and "preempted" or "finished"})
end)
-- Duel course; the winner is in the client's own line (game.notice DUEL_WINNER_*).
E.on("DUEL_REQUESTED",function(opponent) emit("duel.state",{stage="requested",opponent=text(opponent)}) end)
E.on("DUEL_INBOUNDS",function() emit("duel.state",{stage="inbounds"}) end)
E.on("DUEL_OUTOFBOUNDS",function() emit("duel.state",{stage="outofbounds"}) end)
E.on("DUEL_FINISHED",function() emit("duel.state",{stage="finished"}) end)
-- Mirror timers: breath, fatigue, feign death.
E.on("MIRROR_TIMER_START",function(timer,value,max,scale,paused,label)
    timer=text(timer)
    if timer then
        emit("player.timer",{timer=timer,stage="start",value=num(value),max=num(max),
            scale=type(scale)=="number" and not E.restricted(scale) and scale or nil,paused=paused==true or (num(paused) or 0)>0,
            label=text(label)})
    end
end)
E.on("MIRROR_TIMER_PAUSE",function(timer,paused)
    timer=text(timer)
    if timer then emit("player.timer",{timer=timer,stage="pause",paused=paused==true or (num(paused) or 0)>0}) end
end)
E.on("MIRROR_TIMER_STOP",function(timer)
    timer=text(timer)
    if timer then emit("player.timer",{timer=timer,stage="stop"}) end
end)
S.FEEDBACK_UNITS={player=true,pet=true}
E.on("UNIT_COMBAT",function(unit,action,flag,amount,school)
    unit=text(unit); action=text(action)
    if not (unit and action and S.FEEDBACK_UNITS[unit]) then return end
    flag=text(flag)
    emit("combat.feedback",{unit=unit,action=action,flag=flag~="" and flag or nil,amount=num(amount),school=num(school)})
end)
E.on("PLAYER_CONTROL_LOST",function() emit("player.control",{stage="lost"}) end)
E.on("PLAYER_CONTROL_GAINED",function() emit("player.control",{stage="gained"}) end)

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
E.on("OMNIVIEW_SESSION_STARTED",function()
    for k in pairs(last) do last[k]=nil end
    initial()
end)
E.on("PLAYER_ENTERING_WORLD",initial)
