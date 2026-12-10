local _,ns=...
-- P5.12 - Game notices and event inventory. The client's own system lines (invitations, level-up,
-- discoveries, skill and reputation lines, honor, profession lines, NPC speech) are kept as
-- game.notice. Lines written by players (say, yell, whisper, party, guild, channels, emotes) are
-- never registered. diag.events counts every journal event delivered in the session (P5A
-- inventory: which events the Forever client actually fires, and how often).
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read=E.int,E.text,E.read
local N={LIMIT=5000}
ns.NoticeJournal=N

local function define(kind,fields) assert(J:RegisterType(kind.."@1","dossier.notice",fields)) end
local function emit(kind,f)
    if J.active and not J.loggingOut then return J:Emit(kind.."@1",f,int(read(time))) end
end
define("game.notice",{"channel:text","message:text?","sender:text?","secret:bool?","ms:int?","anchor:ref?"})
define("diag.events",{"names:texts","counts:ints"})
define("diag.eventshape",{"event:text","types:texts"})

-- channel -> keep sender (NPC name) or not
N.CHANNELS={CHAT_MSG_SYSTEM=false,CHAT_MSG_SKILL=false,CHAT_MSG_COMBAT_FACTION_CHANGE=false,
    CHAT_MSG_COMBAT_HONOR_GAIN=false,CHAT_MSG_COMBAT_MISC_INFO=false,CHAT_MSG_OPENING=false,
    CHAT_MSG_TRADESKILLS=false,CHAT_MSG_PET_INFO=false,CHAT_MSG_BG_SYSTEM_NEUTRAL=false,
    CHAT_MSG_BG_SYSTEM_ALLIANCE=false,CHAT_MSG_BG_SYSTEM_HORDE=false,
    CHAT_MSG_MONSTER_SAY=true,CHAT_MSG_MONSTER_YELL=true,CHAT_MSG_MONSTER_EMOTE=true,
    CHAT_MSG_MONSTER_WHISPER=true,CHAT_MSG_MONSTER_PARTY=true,CHAT_MSG_RAID_BOSS_EMOTE=true,
    CHAT_MSG_RAID_BOSS_WHISPER=true}
local count=0
for event,withSender in pairs(N.CHANNELS) do
    E.on(event,function(message,sender)
        if count>=N.LIMIT then return end
        local value=text(message)
        local M=ns.MovementJournal
        local ms,anchor
        if M then ms,anchor=M.now() end
        local f={channel=event:gsub("^CHAT_MSG_",""):lower(),ms=ms,anchor=anchor}
        if value then f.message=value:sub(1,1024) elseif message~=nil then f.secret=true end
        if withSender then f.sender=text(sender) end
        if emit("game.notice",f) then count=count+1 end
    end)
end

-- P5A inventory: further client events, observed only for count and payload shape (argument types,
-- never values). Player-written chat, input and COMBAT_LOG_EVENT* are excluded by construction.
N.INVENTORY={"ACHIEVEMENT_EARNED","CRITERIA_UPDATE","AREA_POIS_UPDATED","AUTOFOLLOW_BEGIN","AUTOFOLLOW_END",
    "BARBER_SHOP_OPEN","BATTLEFIELDS_SHOW","CINEMATIC_START","CINEMATIC_STOP","CONFIRM_BINDER","CONFIRM_SUMMON",
    "CORPSE_IN_RANGE","CORPSE_OUT_OF_RANGE","CURRENCY_DISPLAY_UPDATE","DUEL_REQUESTED","DUEL_FINISHED",
    "EQUIP_BIND_CONFIRM","GOSSIP_SHOW","GOSSIP_CLOSED","GUILD_ROSTER_UPDATE","HEARTHSTONE_BOUND",
    "INSTANCE_BOOT_START","INSTANCE_LOCK_START","ITEM_LOCK_CHANGED","ITEM_PUSH","KNOWN_TITLES_UPDATE","LFG_UPDATE",
    "LOOT_BIND_CONFIRM","MINIMAP_UPDATE_TRACKING","MIRROR_TIMER_START","MIRROR_TIMER_STOP","NEW_MOUNT_ADDED",
    "NEW_PET_ADDED","NEW_TOY_ADDED","PARTY_INVITE_REQUEST","PET_BAR_UPDATE","PET_STABLE_SHOW","PET_STABLE_UPDATE",
    "PLAYER_ALIVE","PLAYER_DEAD","PLAYER_UNGHOST","PLAYER_CAMPING","PLAYER_FLAGS_CHANGED","PLAYER_GUILD_UPDATE",
    "PLAYER_PVP_KILLS_CHANGED","PLAYER_SKINNED","PLAYER_STARTED_MOVING","PLAYER_STOPPED_MOVING",
    "PLAYER_TRADE_MONEY","PLAYER_UPDATE_RESTING","PLAYER_MOUNT_DISPLAY_CHANGED","QUEST_COMPLETE","QUEST_DETAIL",
    "QUEST_GREETING","QUEST_PROGRESS","QUEST_REMOVED","QUEST_WATCH_UPDATE","RAID_INSTANCE_WELCOME","READY_CHECK",
    "REPLACE_ENCHANT","RESURRECT_REQUEST","SPELL_UPDATE_COOLDOWN","START_LOOT_ROLL","LOOT_ROLLS_COMPLETE",
    "CONFIRM_LOOT_ROLL","TAXIMAP_OPENED","TAXIMAP_CLOSED","TIME_PLAYED_MSG","TOYS_UPDATED","TRAINER_SHOW",
    "TRAINER_CLOSED","UNIT_COMBAT","UNIT_ENTERED_VEHICLE","UNIT_EXITED_VEHICLE","UNIT_FLAGS","UNIT_HEALTH",
    "UNIT_POWER_UPDATE","UNIT_INVENTORY_CHANGED","UNIT_THREAT_SITUATION_UPDATE","UPDATE_BATTLEFIELD_STATUS",
    "UPDATE_INSTANCE_INFO","UPDATE_SHAPESHIFT_FORM","UPDATE_STEALTH","USE_BIND_CONFIRM","ZONE_CHANGED",
    "ZONE_CHANGED_INDOORS","ZONE_CHANGED_NEW_AREA","BAG_NEW_ITEMS_UPDATED","COMBAT_TEXT_UPDATE",
    "PLAYER_INTERACTION_MANAGER_FRAME_SHOW","PLAYER_INTERACTION_MANAGER_FRAME_HIDE","CVAR_UPDATE",
    "SPELL_ACTIVATION_OVERLAY_SHOW","SPELL_ACTIVATION_OVERLAY_HIDE","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED",
    "PLAYER_SPECIALIZATION_CHANGED","ACTIVE_TALENT_GROUP_CHANGED","COMPANION_UPDATE","PLAYER_CONTROL_LOST",
    "PLAYER_CONTROL_GAINED","CHAT_MSG_ACHIEVEMENT","QUEST_POI_UPDATE","WORLD_MAP_OPEN","WORLD_MAP_CLOSE"}
local shaped={}
local function shape(event,...)
    if shaped[event] then return end
    shaped[event]=true
    local types={}
    for i=1,math.min(select("#",...),16) do
        local v=select(i,...)
        types[i]=E.restricted(v) and "secret" or type(v)
    end
    emit("diag.eventshape",{event=event,types=types})
end
for _,event in ipairs(N.INVENTORY) do
    assert(not event:find("^COMBAT_LOG_EVENT"))
    E.on(event,function(...) shape(event,...) end)
end
N.shape=shape

E.on("DOSSIER_SESSION_STARTED",function() count=0; J.eventCounts={}; for k in pairs(shaped) do shaped[k]=nil end end)
E.on("PLAYER_LOGOUT",function()
    local names,counts={},{}
    for name in pairs(J.eventCounts or {}) do names[#names+1]=name end
    table.sort(names)
    while #names>512 do table.remove(names) end
    for i,name in ipairs(names) do counts[i]=J.eventCounts[name] end
    if #names>0 and J.active then J:Emit("diag.events@1",{names=names,counts=counts},int(read(time))) end
end)
