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

E.on("DOSSIER_SESSION_STARTED",function() count=0; J.eventCounts={} end)
E.on("PLAYER_LOGOUT",function()
    local names,counts={},{}
    for name in pairs(J.eventCounts or {}) do names[#names+1]=name end
    table.sort(names)
    while #names>512 do table.remove(names) end
    for i,name in ipairs(names) do counts[i]=J.eventCounts[name] end
    if #names>0 and J.active then J:Emit("diag.events@1",{names=names,counts=counts},int(read(time))) end
end)
