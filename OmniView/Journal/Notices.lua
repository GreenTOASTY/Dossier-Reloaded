local _,ns=...
-- P5.12 - Game notices and event inventory. The client's own system lines (invitations, level-up,
-- discoveries, skill and reputation lines, honor, profession lines, NPC speech) are kept as
-- game.notice. Lines written by players (say, yell, whisper, party, guild, channels, emotes) are
-- never registered. diag.events counts every journal event delivered in the session (P5A
-- inventory: which events the Forever client actually fires, and how often).
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read=E.int,E.text,E.read
local N={}
ns.NoticeJournal=N

local function define(kind,fields) assert(J:RegisterType(kind.."@1","omniview.notice",fields)) end
local function emit(kind,f)
    if J.active and not J.loggingOut then return J:Emit(kind.."@1",f,int(read(time))) end
end
define("game.notice",{"channel:text","message:text?","sender:text?","secret:bool?","ms:int?","anchor:ref?"})
define("diag.events",{"names:texts","counts:ints"})
define("diag.eventshape",{"event:text","types:texts"})
-- @2 adds the client format the line was built from and its values (atomic: roll results, duels,
-- group changes, skill-ups ...). @1 stays registered for existing rows.
assert(J:RegisterType("game.notice@2","omniview.notice",{"channel:text","message:text?","sender:text?","secret:bool?",
    "ms:int?","anchor:ref?","format:text?","values:texts?"}))
define("craft.seen",{"self:bool","player:text?","item:text","ms:int?","anchor:ref?"})
-- Older journals contain 30-second repeat counts under @2. Full writes each observation under @1.
assert(J:RegisterType("craft.seen@2","omniview.notice",{"self:bool","player:text?","item:text","count:int",
    "ms:int?","anchor:ref?"}))
-- @3 (16.12.2026) also keeps who crafted it as GUID, so the line is complete and not repeated in event.block.
assert(J:RegisterType("craft.seen@3","omniview.notice",{"self:bool","player:text?","item:text","ms:int?","anchor:ref?","guid:text?"}))
-- R4-171 step 32.4: lines of other players were a quarter of all rows in a city, each with the full name, GUID and item
-- again. One row per stretch instead: players and GUIDs (same position, "" = none) and items once, data = one entry per
-- line "<ms since the line before>.<player>.<item>", behind it +n or -n when the client's clock second differs from
-- the row time + ms. Everything of the single lines comes back exactly (N.craftLines, tools/craft_block.py).
define("craft.others",{"anchor:ref?","start:int","count:int","players:texts","guids:texts","items:texts","data:text","reason:text"})
N.CRAFT_SECONDS,N.CRAFT_MAX=300,400
local others
function N.flushCrafts(reason)
    local b=others
    others=nil
    if not b then return end
    if J.active then
        J:Emit("craft.others@1",{anchor=b.anchor,start=b.start,count=#b.data,players=b.players,guids=b.guids,
            items=b.items,data=table.concat(b.data,";"),reason=reason},b.epoch)
    end
end
local function other(player,guid,item,ms,anchor,at)
    local b=others
    if b and (b.anchor~=anchor or ms<b.last or ms-b.start>=N.CRAFT_SECONDS*1000) then N.flushCrafts("time"); b=nil
    elseif b and #b.data>=N.CRAFT_MAX then N.flushCrafts("full"); b=nil end
    if not b then
        b={anchor=anchor,start=ms,last=ms,epoch=at,players={},guids={},items={},data={},who={},what={}}
        others=b
        if C_Timer and C_Timer.After then
            C_Timer.After(N.CRAFT_SECONDS,function() if others==b then N.flushCrafts("time") end end)
        end
    end
    local key=player.."\31"..(guid or "")
    local p=b.who[key]
    if not p then p=#b.players+1; b.who[key]=p; b.players[p]=player; b.guids[p]=guid or "" end
    local i=b.what[item]
    if not i then i=#b.items+1; b.what[item]=i; b.items[i]=item end
    local off=at-(b.epoch+math.floor((ms-b.start)/1000))
    b.data[#b.data+1]=(ms-b.last).."."..p.."."..i..(off==0 and "" or string.format("%+d",off))
    b.last=ms
end
-- every line of such a row: fn(second, {player,guid,item,ms})
function N.craftLines(f,at,fn)
    local ms=f.start
    for dt,p,i,off in f.data:gmatch("(%d+)%.(%d+)%.(%d+)([+-]?%d*)") do
        ms=ms+tonumber(dt); p,i=tonumber(p),tonumber(i)
        local guid=f.guids[p]
        fn(at+math.floor((ms-f.start)/1000)+(tonumber(off) or 0),
            {player=f.players[p],guid=guid~="" and guid or nil,item=f.items[i],ms=ms})
    end
end
for _,e in ipairs({"PLAYER_LEAVING_WORLD","PLAYER_LOGOUT"}) do
    E.on(e,function() N.flushCrafts(e=="PLAYER_LOGOUT" and "logout" or "leaving-world") end)
end
define("diag.api",{"names:texts","kinds:texts"})
define("diag.probe",{"what:text","keys:texts","values:texts"})

-- channel -> keep sender (NPC name) or not
N.CHANNELS={CHAT_MSG_SYSTEM=false,CHAT_MSG_SKILL=false,CHAT_MSG_COMBAT_FACTION_CHANGE=false,
    CHAT_MSG_COMBAT_HONOR_GAIN=false,CHAT_MSG_COMBAT_MISC_INFO=false,CHAT_MSG_OPENING=false,
    CHAT_MSG_TRADESKILLS=false,CHAT_MSG_PET_INFO=false,CHAT_MSG_BG_SYSTEM_NEUTRAL=false,
    CHAT_MSG_BG_SYSTEM_ALLIANCE=false,CHAT_MSG_BG_SYSTEM_HORDE=false,
    CHAT_MSG_MONSTER_SAY=true,CHAT_MSG_MONSTER_YELL=true,CHAT_MSG_MONSTER_EMOTE=true,
    CHAT_MSG_MONSTER_WHISPER=true,CHAT_MSG_MONSTER_PARTY=true,CHAT_MSG_RAID_BOSS_EMOTE=true,
    CHAT_MSG_RAID_BOSS_WHISPER=true}
local crafts
local function craftPatterns()
    if crafts then return crafts end
    crafts={}
    for name,self in pairs({TRADESKILL_LOG_FIRSTPERSON=true,TRADESKILL_LOG_THIRDPERSON=false}) do
        local format=_G[name]
        if type(format)=="string" and not E.restricted(format) then
            local p=format:gsub("([%(%)%.%+%-%*%?%[%]%^%$])","%%%1")
            p=p:gsub("%%%d%%%$s","(.+)"):gsub("%%s","(.+)")
            table.insert(crafts,{self=self,pattern="^"..p.."$"})
        end
    end
    return crafts
end
N.craftPatterns=function() crafts=nil; return craftPatterns() end
local function craft(value,ms,anchor,guid)
    for _,p in ipairs(craftPatterns()) do
        local first,second=value:match(p.pattern)
        if first then
            local item=p.self and first or second
            if item then
                local f={self=p.self,item=item,ms=ms,anchor=anchor}
                if not p.self then f.player=first end
                f.guid=guid
                if J.active and not J.loggingOut then
                    local at=int(read(time))
                    if not p.self and int(ms) and at and #item<=1000 then other(first,guid,item,ms,anchor,at)
                    else J:Emit("craft.seen@3",f,at) end
                end
                return true
            end
        end
    end
end
-- System lines are matched against the client's own format strings (global constants such as
-- RANDOM_ROLL_RESULT "%s rolls %d (%d-%d)"). Built once per session on first use; formats with few
-- literal characters are skipped as too ambiguous; the match with most literal text wins.
N.PARSED={system=true,skill=true,combat_faction_change=true,combat_honor_gain=true,combat_misc_info=true,
    opening=true,pet_info=true,bg_system_neutral=true,bg_system_alliance=true,bg_system_horde=true}
N.MIN_LITERAL=6
local formats
local function toPattern(format)
    local out,literal,i={},0,1
    while i<=#format do
        local c=format:sub(i,i)
        if c=="%" then
            local _,e,conv=format:find("^%%%d*%$?[%.%d]*(.)",i)
            if not e then return end
            if conv=="%" then out[#out+1]="%%"; literal=literal+1
            elseif conv=="s" then out[#out+1]="(.-)"
            elseif conv=="d" then out[#out+1]="(%-?%d+)"
            elseif conv=="f" then out[#out+1]="([%-%d%.,]+)"
            else return end
            i=e+1
        else
            out[#out+1]=c:find("[%^%$%(%)%%%.%[%]%*%+%-%?]") and "%"..c or c
            literal=literal+1
            i=i+1
        end
    end
    return "^"..table.concat(out).."$",literal
end
N.toPattern=toPattern
-- Fixed client messages without placeholders (ERR_GROUP_DISBANDED, READY_CHECK ...): exact text ->
-- constant name. ERR_* names win over other constants with the same text, then the alphabetical first.
local exact
local function better(name,old)
    if old==nil then return true end
    local e1,e2=name:find("^ERR_")~=nil,old:find("^ERR_")~=nil
    if e1~=e2 then return e1 end
    return name<old
end
local function buildFormats()
    formats,exact={},{}
    for name,value in pairs(_G) do
        if type(name)=="string" and type(value)=="string" and name:find("^[%u_][%u%d_]+$") and value:find("%%[%d%.]*%$?[sdf]")
                and not E.restricted(value) then
            local pattern,literal=toPattern(value)
            if pattern and literal>=N.MIN_LITERAL then formats[#formats+1]={name=name,pattern=pattern,literal=literal} end
        elseif type(name)=="string" and type(value)=="string" and name:find("^[%u_][%u%d_]+$") and #value>=N.MIN_LITERAL
                and not value:find("%%") and not E.restricted(value) and better(name,exact[value]) then
            exact[value]=name
        end
    end
    table.sort(formats,function(a,b) return a.literal>b.literal or (a.literal==b.literal and a.name<b.name) end)
    return formats
end
N.resetFormats=function() formats=nil; exact=nil end
local function parse(value)
    if not formats then buildFormats() end
    if exact[value] then return exact[value],{} end
    for _,f in ipairs(formats) do
        local caps={value:match(f.pattern)}
        if #caps>0 then
            for i=#caps,17,-1 do caps[i]=nil end
            return f.name,caps
        end
    end
end
N.parse=function(v) return parse(v) end
-- QA-054: the first parsed message walked all client texts in the middle of play (measured: up to 96 ms at
-- once, CHAT_MSG_PET_INFO). The list is now built while the login loading screen is still up.
if type(CreateFrame)=="function" then
    local warm=CreateFrame("Frame")
    if warm and warm.RegisterEvent and warm.SetScript then
        pcall(warm.RegisterEvent,warm,"PLAYER_LOGIN")
        warm:SetScript("OnEvent",function() if not formats then buildFormats() end end)
    end
end
for event,withSender in pairs(N.CHANNELS) do
    local channel=event:gsub("^CHAT_MSG_",""):lower()
    E.on(event,function(message,sender,...)
        local value=text(message)
        local M=ns.MovementJournal
        local ms,anchor
        if M then ms,anchor=M.now() end
        if value and channel=="tradeskills" and craft(value,ms,anchor,text((select(10,...)))) then return end
        local f={channel=channel,ms=ms,anchor=anchor}
        if value then f.message=value:sub(1,1024) elseif message~=nil then f.secret=true end
        if withSender then f.sender=text(sender) end
        if value and N.PARSED[channel] then f.format,f.values=parse(value) end
        if J.active and not J.loggingOut then J:Emit("game.notice@2",f,int(read(time))) end
    end)
end

-- Which client APIs exist in this build: the map of available data, once per session.
N.APIS={"GetNumTalentTabs","GetTalentTabInfo","GetTalentInfo","C_ClassTalents","C_Traits","C_SpecializationInfo",
    "GetBindLocation","GetNumSavedInstances","GetSavedInstanceInfo","GetTotalAchievementPoints","GetAchievementInfo",
    "C_FriendList","GetGuildRosterInfo","C_GuildInfo","C_MountJournal","C_PetJournal","C_ToyBox","GetNumTitles",
    "GetTradeSkillLine","C_TradeSkillUI","GetCraftDisplaySkillLine","GetMerchantNumItems","NumTaxiNodes","C_TaxiMap",
    "UnitDetailedThreatSituation","C_LootHistory","GetLootRollItemInfo","C_Calendar","C_MapExplorationInfo",
    "GetPVPLifetimeStats","GetGameTime","C_DateAndTime","GetCurrencyListSize","C_CurrencyInfo","GetNumSkillLines",
    "GetNumFactions","C_Reputation","C_QuestLog","GetQuestLogTitle","C_Map","C_Container","C_Item",
    "C_PlayerInteractionManager","C_EquipmentSet","GetNumEquipmentSets","C_TransmogCollection","C_Heirloom",
    "GetInventoryItemDurability","GetCombatRating","GetSpellBonusDamage","C_Spell","C_SpellBook","GetRestState",
    "C_PvP","GetHonorCurrency","C_Seasons","C_GameRules","C_Engraving","C_LFGList","GetNumBattlefieldScores",
    "C_ChatInfo","C_AddOns","C_UnitAuras","C_Timer","LoggingCombat","C_CVar","C_AccountInfo","C_BattleNet",
    "GetProfessions","GetProfessionInfo","C_MerchantFrame","GetMerchantItemInfo","C_ClassTalents.GetActiveConfigID",
    "C_Traits.GetNodeInfo","C_TradeSkillUI.GetAllRecipeIDs","C_TradeSkillUI.GetBaseProfessionInfo","C_CurrencyInfo.GetCurrencyListInfo",
    "C_LootHistory.GetItem","C_Calendar.GetNumDayEvents","C_MapExplorationInfo.GetExploredAreaIDsAtPosition","GetSpecialization",
    "GetStatisticsCategoryList","GetCategoryList","GetCategoryNumAchievements","GetNextAchievement","GetPreviousAchievement",
    "GetNumTradeSkills","GetTradeSkillInfo","C_TradeSkillUI.GetTradeSkillLine","C_TradeSkillUI.GetRecipeInfo",
    "C_TradeSkillUI.GetFilteredRecipeIDs","GetNumTrainerServices","GetTrainerServiceInfo","C_AuctionHouse","GetNumAuctionItems",
    "C_AreaPoiInfo.GetAreaPOIForMap","C_VignetteInfo.GetVignettes","C_Transmog.GetSlotVisualInfo","TransmogUtil",
    "C_TooltipInfo.GetInventoryItem","C_StableInfo","GetStablePetInfo","C_LFGList.GetSearchResults","GetCurrentTitle"}
local function apiKind(path)
    local v=_G
    for part in path:gmatch("[^%.]+") do
        if type(v)~="table" then return "missing" end
        v=rawget(v,part)
    end
    return v==nil and "missing" or type(v)
end
-- Records what a reader saw when it produced nothing, so the next real session explains gaps.
local probed={}
function N.note(what,pairs_)
    local keys,values,parts={}, {}, {what}
    for _,kv in ipairs(pairs_) do keys[#keys+1]=kv[1]; values[#values+1]=tostring(kv[2]); parts[#parts+1]=kv[1].."="..tostring(kv[2]) end
    local key=table.concat(parts,"\31")
    if probed[key] or not (J.active and J.inWorld and not J.loggingOut) then return end
    probed[key]=true
    J:Emit("diag.probe@1",{what=what,keys=keys,values=values},int(read(time)))
end
-- 13.12.2026: namespaces whose functions are not known in advance. Only the function names the
-- client offers are listed (no call, no values), so a later version can record them deliberately.
N.NAMESPACES={"C_GameRules","C_PvP","C_GuildInfo"}
N.NAMESPACE_MAX=120
local function members(space)
    local t=rawget(_G,space)
    if type(t)~="table" then return {} end
    local out={}
    for k,v in pairs(t) do
        if type(k)=="string" and type(v)=="function" then out[#out+1]=k end
    end
    table.sort(out)
    while #out>N.NAMESPACE_MAX do table.remove(out) end
    return out
end
N.members=members
N.probe=function()
    local names,kinds={},{}
    for i,name in ipairs(N.APIS) do names[i]=name; kinds[i]=apiKind(name) end
    for _,space in ipairs(N.NAMESPACES) do
        for _,fn in ipairs(members(space)) do names[#names+1]=space.."."..fn; kinds[#kinds+1]="function" end
    end
    emit("diag.api",{names=names,kinds=kinds})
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
    "PLAYER_CONTROL_GAINED","CHAT_MSG_ACHIEVEMENT","QUEST_POI_UPDATE","WORLD_MAP_OPEN","WORLD_MAP_CLOSE",
    -- 12.12.2026 add-on comparison: spirit healer, pet combat and enchant binding were not yet observed
    "CONFIRM_XP_LOSS","AREA_SPIRIT_HEALER_IN_RANGE","AREA_SPIRIT_HEALER_OUT_OF_RANGE","PET_ATTACK_START","PET_ATTACK_STOP",
    "BIND_ENCHANT"}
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

E.on("OMNIVIEW_SESSION_STARTED",function()
    J.eventCounts={}; for k in pairs(shaped) do shaped[k]=nil end
    for k in pairs(probed) do probed[k]=nil end
    N.probe()
    -- Build the format table during the login phase, not on the first notice in play.
    formats=nil; buildFormats()
end)
E.on("PLAYER_LOGOUT",function()
    local names,counts={},{}
    for name in pairs(J.eventCounts or {}) do names[#names+1]=name end
    table.sort(names)
    while #names>512 do table.remove(names) end
    for i,name in ipairs(names) do counts[i]=J.eventCounts[name] end
    if #names>0 and J.active then J:Emit("diag.events@1",{names=names,counts=counts},int(read(time))) end
end)
