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
        s={version=R.VERSION,all=true,off={},profile="complete"}
        OmniViewDB.recording=s
    end
    if type(s.off)~="table" then s.off={} end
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
    -- P6.3 storage guard: near the file limit only the compact profile (1) or nothing optional (0)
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
    s.profile=nil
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
    s.profile=nil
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
    settings().profile=nil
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
    s.profile=nil
    local M=ns.MovementJournal
    if M and M.retime then M.retime() end
    return true
end
-- QA-024: presets set all journal source switches, including raw data and diagnostics.
-- Saved recording settings keep their switches until a preset is explicitly applied.
R.LEVELS={3,2,1,0}
R.PROFILES={complete={move=100},detailed={move=200},compact={move=1000},minimal={move=10000}}
R.PROFILE_ORDER={"complete","detailed","compact","minimal"}
local detailedTechnical={["client.moment"]=true,["client.setting"]=true}
local compactExtra={
    ["movement.block"]=true,["player.cast"]=true,["quest.objective"]=true,["economy.item"]=true,
    ["economy.stock"]=true,["item.lootposition"]=true,["item.lootkind"]=true,["combat.killer"]=true,
    ["pvp.objective"]=true,["duel.state"]=true,["world.loading"]=true,["spell.learned"]=true,
}
local function profileOn(id,kind,t)
    if t.essential or id=="complete" then return true end
    if id=="detailed" then
        if t.category=="system.diagnostics" then return detailedTechnical[kind] end
        return kind~="craft.seen"
    end
    return id=="compact" and ((t.level or 3)<=1 or compactExtra[kind])
end
local function profileSettings(id)
    local off={}
    for kind,t in pairs(K.types) do
        if not profileOn(id,kind,t) then off[kind]=true end
    end
    return {all=true,off=off}
end

function R.setCategoryLevel(category,level)
    local off={}
    local on={}
    for _,kind in ipairs(R.typesOf(category)) do
        local t=K.types[kind]
        if t and not t.essential then
            if (t.level or 3)<=level then on[#on+1]=kind else off[#off+1]=kind end
        end
    end
    local s=settings()
    if s.all==false and #on>0 then s.all=true end
    for _,kind in ipairs(on) do s.off[kind]=nil end
    for _,kind in ipairs(off) do s.off[kind]=true end
    s.levels=type(s.levels)=="table" and s.levels or {}
    s.levels[category]=level
    return #on,#off
end
local function matches(s,category,level)
    for _,kind in ipairs(R.typesOf(category)) do
        local t=K.types[kind]
        if t and not t.essential then
            local on=s.all~=false and not s.off[kind]
            if on~=((t.level or 3)<=level) then return false end
        end
    end
    return true
end
-- The level the category is set to, or nil when its switches were set by hand. Several levels can fit
-- (a category without detail types); the one chosen last wins.
function R.categoryLevel(category)
    local s=settings()
    local chosen=type(s.levels)=="table" and s.levels[category]
    if chosen and matches(s,category,chosen) then return chosen end
    for _,level in ipairs(R.LEVELS) do
        if matches(s,category,level) then return level end
    end
    return nil
end
-- measured at the default rate; "every frame" counted as twice the default
local function kindRate(kind,ms)
    local rate=K.rate and K.rate(kind)
    if rate and kind=="movement.block" then ms=ms or R.movementInterval(); rate=rate*(ms==0 and 2 or R.MOVE_DEFAULT/ms) end
    return rate
end
-- Forecast and application use the same switches, including dependencies and recording limits.
function R.estimate(id)
    local p=R.PROFILES[id]
    local s=p and profileSettings(id) or settings()
    local sum,seen=0,false
    for kind in pairs(K.types) do
        local rate=state(kind,s) and kindRate(kind,p and p.move)
        if rate then sum=sum+rate; seen=true end
    end
    return seen and sum or nil
end

-- measured need of a category when it is set to this level
function R.levelRate(category,level)
    local sum,seen=0,false
    for _,kind in ipairs(R.typesOf(category)) do
        local t=K.types[kind]
        local rate=t and (t.essential or (t.level or 3)<=level) and kindRate(kind)
        if rate then sum=sum+rate; seen=true end
    end
    return seen and sum or nil
end
-- The levels that differ: without types of level 2, "detailed" and "essentials" would be the same choice.
function R.levelsOf(category)
    local has={}
    for _,kind in ipairs(R.typesOf(category)) do
        local t=K.types[kind]
        if t and not t.essential then has[t.level or 3]=true end
    end
    local out,first={},true
    for level=3,1,-1 do
        if has[level] then out[#out+1]=first and 3 or level; first=false end
    end
    out[#out+1]=0
    return out
end

function R.categoryRate(category)
    local sum,seen=0,false
    for _,kind in ipairs(R.typesOf(category)) do
        local rate=R.state(kind) and kindRate(kind)
        if rate then sum=sum+rate; seen=true end
    end
    return seen and sum or nil
end

function R.movementRate()
    if not R.state("movement.block") then return 0 end
    return kindRate("movement.block")
end

function R.applyProfile(id)
    local p=R.PROFILES[id]
    if not p then return false end
    local s=settings()
    s.all=true
    s.off=profileSettings(id).off
    s.levels=nil
    R.setMovementInterval(p.move)
    s.profile=id
    changed()
    return true
end
function R.profile()
    local s=settings()
    local id=s.profile
    local p=R.PROFILES[id]
    if not p or s.all==false or R.movementInterval()~=p.move then return nil end
    for kind,t in pairs(K.types) do
        if not t.essential and (not s.off[kind])~=(profileOn(id,kind,t) and true or false) then return nil end
    end
    return id
end
-- R4-140 (owner 16.12.2026): the kind of player chosen at the very start. It sets a recording that surely
-- covers the matching page (checked in tests/items.lua); everything stays adjustable afterwards. The base is
-- "the essentials" of every area, so nothing basic is missing; "mixed" records everything.
R.PLAYER_TYPES={
    {id="mixed",profile="complete"},
    {id="farmer",move=200,levels={economy=3,items=2,combat=2,world=2,character=3}},
    {id="trader",move=1000,levels={economy=3,items=3}},
    {id="pve",move=200,levels={combat=3,character=3,quests=2,items=2,world=2,social=2}},
    {id="traveller",move=100,levels={world=3,quests=2,combat=2,character=2,items=2,economy=2}},
    {id="collector",move=200,levels={items=3,world=3,quests=2,character=3,social=3,economy=2}},
    {id="pvp",move=200,levels={combat=3,character=2,social=3,world=2,notices=3}},
}
local function typeOf(id)
    for _,t in ipairs(R.PLAYER_TYPES) do if t.id==id then return t end end
end
local function typeOn(t,kind,def)
    if t.profile then return profileOn(t.profile,kind,def) and true or false end
    if profileOn("compact",kind,def) then return true end
    local top=def.category:match("^[^.]+")
    return (t.levels[top] or 0)>=(def.level or 3)
end
function R.applyPlayerType(id)
    local t=typeOf(id)
    if not t then return false end
    local s=settings()
    if t.profile then R.applyProfile(t.profile)
    else
        s.all=true; s.off={}; s.levels=nil; s.profile=nil
        for kind,def in pairs(K.types) do if not def.essential and not typeOn(t,kind,def) then s.off[kind]=true end end
        R.setMovementInterval(t.move)
    end
    s.playerType=id
    changed()
    return true
end
-- the chosen kind of player, and whether the recording still is the one that goes with it
function R.playerType()
    local id=settings().playerType
    local t=typeOf(id)
    if not t then return nil,false end
    if t.profile then return id,R.profile()==t.profile end
    local s=settings()
    if s.all==false or R.movementInterval()~=t.move then return id,false end
    for kind,def in pairs(K.types) do
        if not def.essential and (not s.off[kind])~=typeOn(t,kind,def) then return id,false end
    end
    return id,true
end
R.TYPE_PROFILES={"complete","detailed","compact"}
local function setupType(t,tier)
    local off={}
    for kind,def in pairs(K.types) do
        local level=def.level or 3
        local inTier=tier=="complete" or profileOn("compact",kind,def) or (tier=="detailed" and level<=2)
        if not def.essential and not (typeOn(t,kind,def) and inTier) then off[kind]=true end
    end
    return {all=true,off=off}
end

-- The data types a level leaves out, before it is chosen.
function R.typeProfileOff(id,tier)
    local t=typeOf(id or "mixed")
    return t and setupType(t,tier).off or {}
end

function R.applyTypeProfile(id,tier)
    local t=typeOf(id or "mixed")
    if not t or (tier~="complete" and tier~="detailed" and tier~="compact") then return false end
    local current=settings()
    local preset=setupType(t,tier)
    current.all,current.off,current.levels,current.profile=true,preset.off,nil,nil
    current.playerType=t.id
    changed()
    return true
end

function R.typeProfile(id)
    local t=typeOf(id or "mixed")
    local current=settings()
    if not t or current.all==false then return nil end
    for _,tier in ipairs(R.TYPE_PROFILES) do
        local off=setupType(t,tier).off
        local matches=true
        for kind,def in pairs(K.types) do
            if not def.essential and (off[kind]==true)~=(current.off[kind]==true) then matches=false; break end
        end
        if matches then return tier end
    end
end

function R.typeEstimate(id,tier)
    local t=typeOf(id)
    if not t then return nil end
    local s=setupType(t,tier or "complete")
    local move=tier and R.movementInterval() or t.move or (t.profile and R.PROFILES[t.profile].move)
    local sum,seen=0,false
    for kind in pairs(K.types) do
        local rate=state(kind,s) and kindRate(kind,move)
        if rate then sum=sum+rate; seen=true end
    end
    return seen and sum or nil
end
function R.applyCategoryLevel(category,level)
    R.setCategoryLevel(category,level)
    settings().profile=nil
    changed()
end

-- R4-121 (owner 14.12.2026): in capital cities with a crowd, the player chooses between full recording and a
-- lighter one (recommended unless the system is strong). Light leaves out what the crowd costs: sightings
-- and details of other players and creatures by nameplate, and generic events about nameplate units. Own
-- character, target, mouseover, chat, economy and everything else stay. Entering and leaving is journaled
-- (journal.recording, reason city-light-on/off), so an export tells "not recorded" from "not there".
R.CITY_MAPS={[1453]=true,[1454]=true,[1455]=true,[1456]=true,[1457]=true,[1458]=true}
R.CITY_DEFAULT="light"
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
        if light then s.city=nil elseif next(off)==nil then s.city="full" else s.city,s.cityOff="own",off end
        R.markCityAsked()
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
function R.cityChosen() return settings().city~=nil or settings().cityAsked==true end
function R.markCityAsked() settings().cityAsked=true end
local inCity,activeOff,activeLabel=false,{},""
local function label(off)
    local list={}
    for _,p in ipairs(R.PARTS) do if off[p] then list[#list+1]=p end end
    return table.concat(list,",")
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
    if inCity and R.cityMode()=="light" and not R.cityChosen() and R.askCity then R.markCityAsked(); pcall(R.askCity) end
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
