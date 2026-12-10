local _,ns=...
-- P5.3 - The player's own casts, error and info lines, experience and runtime diagnostics.
-- Only events about the player unit are kept. A cast target is not stored, because the client
-- reports it as a name that may belong to another player.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read=E.int,E.text,E.read
local P={DIAG_SECONDS=60,MEMORY_SECONDS=300}
ns.PlayerJournal=P

local function define(kind,fields) assert(J:RegisterType(kind.."@1","dossier.player",fields)) end
local function emit(kind,f)
    if J.active and not J.loggingOut then return J:Emit(kind.."@1",f,int(read(time))) end
end
define("player.cast",{"state:text","spell:int?","cast:text?","ms:int?","anchor:ref?"})
define("player.message",{"kind:text","code:int?","message:text?","ms:int?"})
define("player.xp",{"trigger:text","level:int?","xp:int?","max:int?","rested:int?"})
define("diag.frame",{"fps:int?","home:int?","world:int?","inKBs:int?","outKBs:int?","luaKB:int?","addonKB:int?",
    "memoryUs:int?","samplerCalls:int?","samplerUs:int?","samplerMaxUs:int?","ms:int?"})

local function stamp()
    local M=ns.MovementJournal
    if M then return M.now() end
end

local CASTS={UNIT_SPELLCAST_START="start",UNIT_SPELLCAST_STOP="stop",UNIT_SPELLCAST_SUCCEEDED="succeeded",
    UNIT_SPELLCAST_FAILED="failed",UNIT_SPELLCAST_FAILED_QUIET="failed-quiet",UNIT_SPELLCAST_INTERRUPTED="interrupted",
    UNIT_SPELLCAST_DELAYED="delayed",UNIT_SPELLCAST_CHANNEL_START="channel-start",
    UNIT_SPELLCAST_CHANNEL_STOP="channel-stop",UNIT_SPELLCAST_CHANNEL_UPDATE="channel-update"}
for event,state in pairs(CASTS) do
    E.on(event,function(unit,cast,spell)
        if text(unit)~="player" then return end
        local ms,anchor=stamp()
        emit("player.cast",{state=state,spell=int(spell),cast=text(cast),ms=ms,anchor=anchor})
    end)
end
E.on("UNIT_SPELLCAST_SENT",function(unit,_,cast,spell)
    if text(unit)~="player" then return end
    local ms,anchor=stamp()
    emit("player.cast",{state="sent",spell=int(spell),cast=text(cast),ms=ms,anchor=anchor})
end)

-- Error and info lines are the client's own short notices to the player (no chat).
E.on("UI_ERROR_MESSAGE",function(code,message)
    emit("player.message",{kind="error",code=int(code),message=text(message),ms=(stamp())})
end)
E.on("UI_INFO_MESSAGE",function(code,message)
    emit("player.message",{kind="info",code=int(code),message=text(message),ms=(stamp())})
end)

local function xp(trigger)
    emit("player.xp",{trigger=trigger,level=int(read(UnitLevel,"player")),xp=int(read(UnitXP,"player")),
        max=int(read(UnitXPMax,"player")),rested=int(read(GetXPExhaustion))})
end
E.on("PLAYER_XP_UPDATE",function() xp("xp-update") end)
E.on("PLAYER_LEVEL_UP",function() xp("level-up") end)
E.on("UPDATE_EXHAUSTION",function() xp("exhaustion") end)

-- Diagnostics: frame rate, latency, bandwidth and memory, read only; no CVar is changed.
local lastMemory
function P.diagnose(now)
    local M=ns.MovementJournal
    local inKB,outKB,home,world=read(GetNetStats)
    local f={fps=E.int(math.floor((tonumber(read(GetFramerate)) or -1)*100+0.5)),home=int(home),world=int(world),
        inKBs=E.int(math.floor((tonumber(inKB) or -1)*1000+0.5)),outKBs=E.int(math.floor((tonumber(outKB) or -1)*1000+0.5)),
        luaKB=E.int(math.floor(tonumber(read(collectgarbage,"count")) or -1)),ms=(stamp())}
    -- The memory scan walks all add-ons; it runs rarely and never in combat.
    if now and (not lastMemory or now-lastMemory>=P.MEMORY_SECONDS) and type(UpdateAddOnMemoryUsage)=="function"
            and read(InCombatLockdown)~=true and read(UnitAffectingCombat,"player")~=true then
        lastMemory=now
        local a=read(debugprofilestop)
        read(UpdateAddOnMemoryUsage)
        local b=read(debugprofilestop)
        f.addonKB=E.int(math.floor(tonumber(read(GetAddOnMemoryUsage,"Dossier")) or -1))
        if type(a)=="number" and type(b)=="number" then f.memoryUs=E.int(math.floor((b-a)*1000)) end
    end
    if M then f.samplerCalls,f.samplerUs,f.samplerMaxUs=M.cost.calls,M.cost.totalUs,M.cost.maxUs end
    return emit("diag.frame",f)
end
local timer
E.on("DOSSIER_SESSION_STARTED",function()
    xp("session-start")
    lastMemory=nil
    if not timer and C_Timer and type(C_Timer.NewTicker)=="function" then
        timer=C_Timer.NewTicker(P.DIAG_SECONDS,function()
            if J.active and J.inWorld and not J.loggingOut then P.diagnose(read(GetTime)) end
        end)
    end
end)
