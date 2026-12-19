local _,ns=...
-- P6.4 Recording filter: which data set types are written from now on. Settings live in
-- OmniViewDB.recording; existing history is never touched. Technically necessary types always stay
-- on. A type whose prerequisite is off is off as well (shown in the tree, never hidden). Every
-- change, and the state at each session start, is journaled as journal.recording, so an export can
-- tell "not recorded" from "did not happen".
local R={VERSION=1}
ns.Recording=R
local K=ns.Catalog
local J=ns.ReloadedJournal

assert(J:RegisterType("journal.recording@1","omniview.core",{"all:bool","off:texts","reason:text"}))

local function settings()
    if type(OmniViewDB)~="table" then return {version=R.VERSION,all=true,off={}} end
    local s=OmniViewDB.recording
    if type(s)~="table" or s.version~=R.VERSION then
        s={version=R.VERSION,all=true,off={}}
        OmniViewDB.recording=s
    end
    if type(s.off)~="table" then s.off={} end
    -- R4-181: choices of the former profiles; the switches they set stay as they are
    if s.profile~=nil or s.levels~=nil then s.profile,s.levels=nil,nil end
    -- R4-171 step 32.2: the state queries left state.raw for one type per topic. Who had switched them off keeps
    -- them off.
    if not s.topics then
        s.topics=1
        if s.off["state.raw"] then
            for kind in pairs(K.types) do if kind:find("^query%.") then s.off[kind]=true end end
        end
    end
    -- step 32.3: the same for the game events
    if not s.eventTopics then
        s.eventTopics=1
        if s.off["event.raw"] and s.off["event.block"] then
            for kind in pairs(K.types) do if kind:find("^event%.") then s.off[kind]=true end end
        end
    end
    -- step 32.4: the crafting lines of other players left craft.seen
    if not s.craftOthers then
        s.craftOthers=1
        if s.off["craft.seen"] then s.off["craft.others"]=true end
    end
    return s
end
R.settings=settings

local base={}
local function kindOf(key)
    local b=base[key]
    if not b then b=K.kind(key) or key; base[key]=b end
    return b
end

-- Own switch of a type (true = on), without prerequisites.
function R.own(kind)
    local t=K.types[kind]
    if t and t.essential then return true end
    local s=settings()
    return s.all~=false and not s.off[kind]
end

-- Effective state: own switch and every prerequisite on. Returns on, reason ("essential", "off",
-- "global-off", "requires:<kind>").
local function state(kind,s,seen)
    local t=K.types[kind]
    -- R3-21: at the hard limit nothing is written, necessary types included
    if R.guard==-1 then return false,"storage-halt" end
    if t and t.essential then return true,"essential" end
    -- P6.3 storage guard: near the file limit only the basics (level 1) or nothing optional (0)
    local g=R.guard
    if g and t and (g==0 or (t.level or 3)>g) then return false,"storage-guard" end
    if s.all==false then return false,"global-off" end
    if s.off[kind] then return false,"off" end
    seen=seen or {}
    if seen[kind] then return true end
    seen[kind]=true
    for _,need in ipairs(K.requires[kind] or {}) do
        if not state(need,s,seen) then return false,"requires:"..need end
    end
    return true
end

function R.state(kind) return state(kind,settings()) end

-- Hot path for Runtime:Emit; unknown types (tests, future) are recorded.
function R.enabled(key)
    if R.guard==-1 then return false end
    local s=settings()
    if s.all~=false and next(s.off)==nil and not R.guard then return true end
    local kind=kindOf(key)
    if not K.types[kind] then return true end
    return (R.state(kind))
end
function R.filtering()
    local s=settings()
    return R.guard~=nil or s.all==false or next(s.off)~=nil
end

-- All types below a category (recursively).
function R.typesOf(category,out)
    out=out or {}
    local c=K.categories[category]
    if not c then return out end
    for _,kind in ipairs(c.types) do out[#out+1]=kind end
    for _,child in ipairs(c.children) do R.typesOf(child,out) end
    return out
end

-- "on", "some" or "off" for a category, by effective state of its switchable types; "locked" if it
-- holds only technically necessary types.
function R.categoryState(category)
    local on,total=0,0
    for _,kind in ipairs(R.typesOf(category)) do
        if not K.types[kind].essential then
            total=total+1
            if R.state(kind) then on=on+1 end
        end
    end
    if total==0 then return "locked" end
    if on==total then return "on" end
    if on==0 then return "off" end
    return "some"
end

local function journal(reason)
    if not J.active or J.loggingOut then return end
    local s=settings()
    local off={}
    for kind in pairs(s.off) do off[#off+1]=kind end
    -- R4-55: chat channels switched off appear as "chat.message:<channel>", so an export tells them apart
    for key in pairs(type(s.chatOff)=="table" and s.chatOff or {}) do off[#off+1]="chat.message:"..key end
    table.sort(off)
    -- R4-185: a coarser setting explains gaps just like a switch, so every row names it
    local precision=R.precision and R.precision()
    if precision then reason=reason.." "..precision end
    J:Emit("journal.recording@1",{all=s.all~=false,off=off,reason=reason},time())
end
-- Written at once, so an export shows the switch before the first row it affects (ingame test
-- 11.12.2026: a delayed line came after a kill that was recorded under the new setting).
local function changed()
    journal("changed")
    if ns.Diag then
        local s=R.settings()
        local off=0
        for _ in pairs(s.off or {}) do off=off+1 end
        ns.Diag.info("recording","changed: all=%s, %d type(s) off",tostring(s.all~=false),off)
    end
end

-- Switch types on or off. Returns the types that are now off only because of this change
-- (dependents), for the confirmation shown in the tree.
function R.set(kinds,on)
    local s=settings()
    local before={}
    for kind in pairs(K.types) do before[kind]=(R.state(kind)) end
    for _,kind in ipairs(kinds) do
        local t=K.types[kind]
        if t and not t.essential then s.off[kind]=(not on) or nil end
    end
    if on and s.all==false then s.all=true end
    local dependents={}
    local direct={}
    for _,kind in ipairs(kinds) do direct[kind]=true end
    for kind in pairs(K.types) do
        if before[kind] and not R.state(kind) and not direct[kind] then dependents[#dependents+1]=kind end
    end
    table.sort(dependents)
    changed()
    return dependents
end
function R.setCategory(category,on) return R.set(R.typesOf(category),on) end
function R.setAll(on)
    local s=settings()
    s.all=on and true or false
    if on then s.off={} end
    changed()
end
-- R4-55 (owner 13.12.2026): chat is recorded per channel group; every group and every public channel
-- (by name, e.g. "trade") can be switched off on its own. New channels are on until switched off.
R.CHAT_GROUPS={"say","yell","emote","whisper","party","raid","instance","battleground","guild","officer","system"}
R.CHAT_GROUP_OF={say="say",yell="yell",emote="emote",text_emote="emote",whisper="whisper",whisper_out="whisper",
    party="party",party_leader="party",raid="raid",raid_leader="raid",raid_warning="raid",instance="instance",
    instance_leader="instance",battleground="battleground",battleground_leader="battleground",guild="guild",
    officer="officer",afk="system",dnd="system",ignored="system",channel_notice="system",guild_system="system"}
-- "2. Trade - City" and "Trade" both become "trade"
function R.channelKey(name)
    if type(name)~="string" or name=="" then return nil end
    local base=name:gsub("^%d+%.%s*",""):gsub("%s+%-%s+.*$","")
    base=base:lower():gsub("^%s+",""):gsub("%s+$","")
    return base~="" and "ch:"..base or nil
end
local function chatOff() local s=settings(); s.chatOff=type(s.chatOff)=="table" and s.chatOff or {}; return s.chatOff end
function R.chatOn(key) return key==nil or not chatOff()[key] end
function R.setChat(key,on)
    if type(key)~="string" or key=="" then return false end
    chatOff()[key]=(not on) or nil
    changed()
    return true
end
-- Should this chat line be written? channel = chat.message channel id, name = channel name (numbered channels).
function R.chatWanted(channel,name)
    if not R.chatOn(R.CHAT_GROUP_OF[channel] or channel) then return false end
    if channel=="channel" or channel=="channel_notice" then return R.chatOn(R.channelKey(name)) end
    return true
end

-- R3-07 (13.12.2026): how often the own movement is sampled, in ms (0 = every frame, at most the frame rate).
-- Default 100 ms (10 per second). A change starts a new time anchor that names the interval, so every
-- movement block says at which rate it was taken.
R.MOVE_RATES={10000,1000,200,100,0}
R.MOVE_DEFAULT=100
function R.movementInterval()
    local v=settings().moveInterval
    for _,r in ipairs(R.MOVE_RATES) do if v==r then return v end end
    return R.MOVE_DEFAULT
end
function R.setMovementInterval(ms)
    local ok
    for _,r in ipairs(R.MOVE_RATES) do if ms==r then ok=true end end
    if not ok then return false end
    local s=settings()
    if R.movementInterval()==ms then return true end
    s.moveInterval=ms~=R.MOVE_DEFAULT and ms or nil
    local M=ns.MovementJournal
    if M and M.retime then M.retime() end
    journal("changed")
    return true
end
-- R4-181 (owner 19.12.2026): no profiles and no levels any more. Everything is on; the user switches off single
-- kinds of data by hand.
-- measured at the default rate; "every frame" counted as twice the default
local function kindRate(kind)
    local rate=K.rate and K.rate(kind)
    if rate and kind=="movement.block" then
        local ms=R.movementInterval()
        rate=rate*(ms==0 and 2 or R.MOVE_DEFAULT/ms)
    end
    return rate
end
-- Measured bytes per hour of play with the present switches.
function R.estimate()
    local sum,seen=0,false
    for kind in pairs(K.types) do
        local rate=R.state(kind) and kindRate(kind)
        if rate then sum=sum+rate; seen=true end
    end
    return seen and sum or nil
end
function R.movementRate()
    if not R.state("movement.block") then return 0 end
    return kindRate("movement.block")
end
-- How many kinds of data and chat channels the user has switched off.
function R.offCount()
    local s,n=settings(),0
    for kind,t in pairs(K.types) do if not t.essential and (s.all==false or s.off[kind]) then n=n+1 end end
    for _,off in pairs(chatOff()) do if off then n=n+1 end end
    return n
end
function R.everythingOn()
    settings().chatOff=nil
    R.setAll(true)
end

-- R4-121 (owner 14.12.2026), default changed with R4-182 (owner 19.12.2026): capital cities are recorded in full
-- like everywhere else; nobody is asked. On the Recording page a lighter mode can be chosen. Light leaves out what the crowd costs:
-- sightings and details of other players and creatures by nameplate, and generic events about nameplate units. Own
-- character, target, mouseover, chat, economy and everything else stay. Entering and leaving is journaled
-- (journal.recording, reason city-light-on/off), so an export tells "not recorded" from "not there".
R.CITY_MAPS={[1453]=true,[1454]=true,[1455]=true,[1456]=true,[1457]=true,[1458]=true}
R.CITY_DEFAULT="full"
-- QA-054/065: the queries that cost time in a crowd, each with its own switch, once for capital cities and once
-- for everywhere else (raids, battlegrounds, open world). Off saves the query itself.
--   players    other players by nameplate (combat.presence, combat.player)
--   creatures  creatures by nameplate (combat.unit)
--   mouseover  players and creatures under the mouse or as soft target
--   events     raw client events about nameplate units (event.raw, event.block)
--   deaths     deaths of creatures seen on nameplates; inside dungeons and raids the only sign of a kill that
--              was not the own target
R.PARTS={"players","creatures","mouseover","events","deaths"}
local LIGHT={players=true,creatures=true,events=true}
function R.cityMode()
    local v=settings().city
    return (v=="full" or v=="light" or v=="own") and v or R.CITY_DEFAULT
end
local function partsOff(city)
    local s=settings()
    if city then
        local mode=R.cityMode()
        if mode=="light" then return LIGHT end
        return mode=="own" and type(s.cityOff)=="table" and s.cityOff or {}
    end
    return type(s.fieldOff)=="table" and s.fieldOff or {}
end
function R.partSetting(id,city) return not partsOff(city)[id] end
function R.setPart(id,city,on)
    local s=settings()
    local off={}
    for _,p in ipairs(R.PARTS) do if partsOff(city)[p] then off[p]=true end end
    off[id]=not on or nil
    if city then
        s.cityOff=nil
        local light=true
        for _,p in ipairs(R.PARTS) do if (off[p] or false)~=(LIGHT[p] or false) then light=false end end
        if light then s.city="light" elseif next(off)==nil then s.city=nil else s.city,s.cityOff="own",off end
    else
        s.fieldOff=next(off)~=nil and off or nil
    end
    R.cityAt=nil
    R.light()
end
function R.setCityMode(v)
    if v~="full" and v~="light" then return false end
    settings().city=v~=R.CITY_DEFAULT and v or nil
    settings().cityOff=nil
    R.cityAt=nil
    R.light()
    return true
end
local inCity,activeOff,activeLabel=false,{},""
local function label(off)
    local list={}
    for _,p in ipairs(R.PARTS) do if off[p] then list[#list+1]=p end end
    return table.concat(list,",")
end
-- R4-185 (owner 19.12.2026): settings per topic on the storage page that save space and lose some detail.
-- Measured on a copy of real data: sightings joined over 60 s save 19 % of their rows, over 300 s 34 %; asking
-- at most every 300 s saves 22 % of the single answers, every 1800 s 28 %.
R.SIGHTING_GAPS={10,60,300}
R.QUERY_RATES={0,300,1800}
local function oneOf(list,v) for _,x in ipairs(list) do if x==v then return v end end end
function R.topOf(kind)
    local entry=K.types[kind]
    return entry and K.path(entry.category)[2] or "system"
end
function R.precision()
    local s,out=settings(),{}
    if R.movementInterval()~=R.MOVE_DEFAULT then out[#out+1]="movement="..R.movementInterval().."ms" end
    if R.sightingGap()~=R.SIGHTING_GAPS[1] then out[#out+1]="sightings="..R.sightingGap().."s" end
    local list={}
    for top in pairs(type(s.queryEvery)=="table" and s.queryEvery or {}) do
        if R.queryRate(top)>0 then list[#list+1]="query."..top.."="..R.queryRate(top).."s" end
    end
    table.sort(list)
    for _,x in ipairs(list) do out[#out+1]=x end
    return #out>0 and "precision:"..table.concat(out,",") or nil
end
-- How long a player may be out of sight before the next sighting counts as a new encounter.
function R.sightingGap() return oneOf(R.SIGHTING_GAPS,settings().sightingGap) or R.SIGHTING_GAPS[1] end
function R.setSightingGap(seconds)
    if not oneOf(R.SIGHTING_GAPS,seconds) then return false end
    settings().sightingGap=seconds~=R.SIGHTING_GAPS[1] and seconds or nil
    journal("changed")
    return true
end
-- How often at most the queries of a topic are asked, in seconds (0 = as often as OmniView likes).
function R.queryRate(top)
    local list=settings().queryEvery
    return oneOf(R.QUERY_RATES,type(list)=="table" and list[top]) or 0
end
function R.setQueryRate(top,seconds)
    if type(top)~="string" or not oneOf(R.QUERY_RATES,seconds) then return false end
    local s=settings()
    s.queryEvery=type(s.queryEvery)=="table" and s.queryEvery or {}
    s.queryEvery[top]=seconds>0 and seconds or nil
    if next(s.queryEvery)==nil then s.queryEvery=nil end
    journal("changed")
    return true
end
local topics={}
function R.queryInterval(rowType)
    local top=topics[rowType]
    if top==nil then
        local kind=type(rowType)=="string" and rowType:match("^(query%.%w+)@")
        top=kind and K.types[kind] and R.topOf(kind) or false
        topics[rowType]=top
    end
    return top and R.queryRate(top) or 0
end
-- Checked at most every two seconds (resting in a capital city map). Every change of what is asked is
-- journaled: city-light-on/off, or queries-off:<parts> / queries-on.
function R.light()
    local now=type(GetTime)=="function" and GetTime() or 0
    if R.cityAt and now-R.cityAt<2 and now>=R.cityAt then return activeOff.players==true end
    R.cityAt=now
    inCity=false
    if type(IsResting)=="function" and IsResting() then
        local M=C_Map
        local map=M and type(M.GetBestMapForUnit)=="function" and M.GetBestMapForUnit("player")
        inCity=R.CITY_MAPS[map]==true
    end
    activeOff=partsOff(inCity)
    local text=inCity and R.cityMode()=="light" and "city" or label(activeOff)
    if text~=activeLabel then
        local before=activeLabel
        activeLabel=text
        journal(text=="city" and "city-light-on" or text~="" and "queries-off:"..text
            or before=="city" and "city-light-off" or "queries-on")
        if activeOff.players and ns.CombatJournal and ns.CombatJournal.closePresence then ns.CombatJournal.closePresence(nil,true) end
        if ns.Diag then ns.Diag.info("recording","queries left out: %s",text=="" and "none" or text) end
    end
    return activeOff.players==true
end
-- Is this query asked right now, here?
function R.part(id)
    R.light()
    return not activeOff[id]
end
-- Types that would switch off with `kind` (prerequisite chains), for tooltips.
function R.dependentsOf(kind)
    local out={}
    for other,needs in pairs(K.requires) do
        for _,n in ipairs(needs) do if n==kind then out[#out+1]=other end end
    end
    table.sort(out)
    return out
end

-- P6.3 Storage guard level (nil, 1 compact only, 0 essential only), set by ns.StorageGuard; each
-- change is journaled with its stage as reason, so exports name the gap.
function R.setGuard(level,stage)
    if R.guard==level then return end
    -- the halt itself is still journaled (one row), then nothing more; leaving it is journaled after
    if level==-1 then R.guard=0; journal("storage-guard:"..tostring(stage)); R.guard=-1; return end
    R.guard=level
    journal(level and "storage-guard:"..tostring(stage) or "storage-guard:off")
end

-- State at each session start, so every session states its coverage.
if ns.Economy and ns.Economy.on then
    ns.Economy.on("OMNIVIEW_SESSION_STARTED",function() journal("session") end)
end
R.journal=journal
