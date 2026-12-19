local _,ns=...
-- R4-171 step 32.3 (owner 19.12.2026, "Technik verkleinern, atomar und einsortiert"): every game event belongs to
-- exactly one topic and is stored under that topic instead of "technical". This file is the only place that says
-- which one; the Companion reads it too (tools/event_topics.py), to bring older archives into this form.
-- rules: looked at in this order, the first match counts. The patterns use only ^ $ . and .* , which mean the same in
-- Lua and in Python. An event without a topic stays in event.raw / event.block; tools/test_event_topics.py wants none
-- of the known ones there.
-- types: the journal type of each topic. The first five exist since 0.2.66 (Block 30).
ns.EventTopics={
    types={
        aura="combat.auraevent@1",vitals="combat.vitals@1",spell="combat.spellevent@1",meter="meter.event@1",chat="notice.chatevent@1",
        fight="event.fight@1",unit="event.unit@1",pet="event.pet@1",character="event.character@1",movement="event.movement@1",
        item="event.item@1",look="event.look@1",trade="event.trade@1",quest="event.quest@1",progress="event.progress@1",
        map="event.map@1",pvp="event.pvp@1",group="event.group@1",input="event.input@1",addon="event.addon@1",client="event.client@1",
    },
    rules={
        -- the five sources of Block 30
        {"^CHAT_MSG_ADDON","addon"},{"^CHAT_MSG_","chat"},
        {"^UNIT_AURA","aura"},{"^DAMAGE_METER_","meter"},
        {"^UNIT_POWER_","vitals"},{"^UNIT_HEALTH","vitals"},{"^UNIT_MAXHEALTH$","vitals"},{"^UNIT_MAX_HEALTH_","vitals"},{"^UNIT_MAXPOWER$","vitals"},
        {"^UNIT_MANA$","vitals"},{"^UNIT_HAPPINESS$","vitals"},{"^UNIT_COMBAT$","vitals"},{"^UNIT_DISPLAYPOWER$","vitals"},
        {"^UNIT_ABSORB_AMOUNT_CHANGED$","vitals"},{"^UNIT_HEAL_ABSORB_AMOUNT_CHANGED$","vitals"},{"^UNIT_HEAL_PREDICTION$","vitals"},
        {"^UNIT_SPELL_DIMINISH","pvp"},{"^UNIT_SPELLCAST_","spell"},{"^UNIT_SPELL_HASTE$","spell"},
        -- names with a word that would fit another rule below
        {"SUBTITLE$","client"},{"^PHOTO_","client"},{"^URL_","client"},{"AUCTION","trade"},{"^CRAFTING_HOUSE","progress"},{"^TRADE_REQUEST","trade"},{"CEMETERY","map"},{"^UNIT_FACTION$","unit"},{"^ADVENTURE_MAP_QUEST","quest"},{"^ARENA_REGISTRAR","pvp"},{"^ADDON","addon"},{"^AURA_DATA_PROVIDER","client"},{"BARBER","look"},
        {"^SCENARIO_SPELL","quest"},{"^TUTORIAL_","client"},{"^WORLD_QUEST","quest"},{"^PLAYER_INSIDE_QUEST","quest"},{"^QUEST_BOSS_EMOTE$","chat"},
        {"^PLAYER_TRADE_","trade"},{"^TRADE_SKILL","progress"},{"TRADESKILL","progress"},{"^TRADE_CURRENCY","trade"},{"^TRADE_POTENTIAL","trade"},
        {"^SECURE_TRANSFER_CONFIRM_.*MAIL","trade"},{"^SECURE_TRANSFER_CONFIRM_TRADE","trade"},{"^TRIAL_CAP_REACHED_MONEY$","trade"},
        {"^UPDATE_PENDING_MAIL$","trade"},{"^PET_BATTLE_PVP","pet"},{"^PET_BATTLE","pet"},{"^BATTLE_PET","pet"},{"^BATTLEPET","pet"},
        {"^COMPANION_","pet"},{"^UPDATE_SUMMONPETS","pet"},{"^UNIT_PET","pet"},{"^LOCALPLAYER_PET","pet"},{"^PET_","pet"},{"^CONFIRM_PET_","pet"},
        {"^PREVIEW_PET_","pet"},{"^NEW_PET_","look"},{"^INSTANCE_ENCOUNTER_","fight"},{"^ENCOUNTER_LOOT","item"},{"^ENCOUNTER_","fight"},{"^BOSS_KILL$","fight"},
        {"^INSPECT_ACHIEVEMENT","progress"},{"^INSPECT_HONOR","pvp"},{"^UPDATE_INSTANCE","map"},{"^RAID_INSTANCE","map"},{"^DAILY_RESET_INSTANCE","map"},
        {"^GUILDBANK","trade"},{"^GUILD_RECIPE","progress"},{"^UNIT_GUILD","group"},{"^PLAYER_GUILD","group"},
        {"^ENCHANT_SPELL_","item"},{"^CHARACTER_ITEM","item"},{"^CHARACTER_UPGRADE","character"},{"^GAMEPAD_","input"},{"^GAME_PAD_","input"},
        {"^PLAYER_LEARN_PVP","pvp"},{"^PLAYER_PVP_TALENT","pvp"},{"^PLAYER_PVP","pvp"},{"^SHOW_PVP","pvp"},{"^SHOW_RATED_PVP","pvp"},{"^AJ_PVP","pvp"},
        {"^AJ_.*LFG","group"},{"^AJ_","map"},{"^EJ_","map"},{"^LOSS_OF_CONTROL_COMMENTATOR","pvp"},{"^COMMENTATOR_","pvp"},
        {"^UI_MODEL_SCENE","client"},{"^WARBAND_SCENE","look"},{"WARBAND_SCENE","look"},{"^CLIENT_SCENE","client"},
        {"^GARRISON_","progress"},{"HOUS","progress"},{"NEIGHBORHOOD","progress"},{"^INITIATIVE_","progress"},{"CHARTER","progress"},{"PLOT_CORNERSTONE","progress"},
        {"^PURCHASE_PLOT","progress"},{"BULLETIN_BOARD","progress"},{"^MOVE_OUT_RESERVATION","progress"},{"^SHOW_PLAYER_EVICTED","progress"},
        {"^AZERITE","progress"},{"AZERITE_","progress"},{"^ARTIFACT_","progress"},{"REMIX_","progress"},{"^COVENANT_","progress"},{"^SOULBIND_","progress"},{"RUNEFORGE","progress"},
        {"^JAILERS_TOWER","progress"},{"^ISLAND","pvp"},{"^WARFRONT","pvp"},{"DELVE","map"},{"^ANIMA_","progress"},{"^CONTRIBUTION_","progress"},
        {"^OBLITERUM","item"},{"^SCRAPPING_","item"},{"^SHIPMENT_","progress"},{"^PERKS_ACTIVIT","progress"},{"^PERKS_PROGRAM","trade"},{"^WEEKLY_REWARDS","progress"},
        -- mouse, keys, what the pointer shows
        {"MOUSE_DOWN$","input"},{"MOUSE_UP$","input"},{"^MODIFIER_STATE","input"},{"^CURSOR_","input"},{"_CURSOR_CLEAR$","input"},{"^WORLD_CURSOR","input"},
        {"^TOOLTIP_","input"},{"HYPERLINK_TOOLTIP$","input"},{"BINDINGS","input"},{"^UPDATE_MOUSEOVER_UNIT$","input"},{"^INPUT_DEVICE","input"},
        {"^WOW_MOUSE","input"},{"^PLAYER_SOFT_","input"},{"^PING_","input"},{"_LOOKING$","movement"},{"_TURNING$","movement"},{"_MOVING$","movement"},
        {"^NOTIFY_TURN","movement"},{"^PLAYER_IMPULSE","movement"},{"^AUTOFOLLOW","movement"},{"GLID","movement"},{"^SHOW_STAIR","input"},{"^IMMERSIVE","input"},
        -- player against player
        {"ARENA","pvp"},{"BATTLEFIELD","pvp"},{"BATTLEGROUND","pvp"},{"^PVP","pvp"},{"PVP_","pvp"},{"^DUEL_","pvp"},{"^WARGAME","pvp"},{"^WAR_MODE","pvp"},
        {"^HONOR_","pvp"},{"^AREA_SPIRIT_HEALER","pvp"},{"^POST_MATCH","pvp"},{"END_OF_MATCH","pvp"},{"^TRAINING_GROUNDS","pvp"},
        -- fights
        {"THREAT","fight"},{"^PLAYER_SWING","fight"},{"^PLAYER_REGEN_","fight"},{"^PLAYER_ENTER_COMBAT$","fight"},{"^PLAYER_LEAVE_COMBAT$","fight"},
        {"^PLAYER_IN_COMBAT","fight"},{"^PLAYER_DAMAGE_DONE","character"},{"^UNIT_DIED$","fight"},{"^PARTY_KILL$","fight"},{"^COMBAT_TEXT_","fight"},{"^PLAYER_TARGET_DIED$","fight"},
        {"^PLAYER_TARGET_SET_ATTACKING$","fight"},{"^ACTIVE_COMBAT_CONFIG","fight"},{"^HARDCORE_DEATHS$","fight"},{"^COMBO_TARGET","character"},
        {"BOSS_EMOTE","chat"},{"BOSS_WHISPER$","chat"},
        -- spells, action bars, cooldowns
        {"^LOSS_OF_CONTROL","spell"},{"^LOC_RESULT$","spell"},{"ACTIONBAR","spell"},{"^ACTION_WILL_BIND","item"},{"^ACTION_","spell"},{"^UPDATE_POSSESS_BAR$","spell"},
        {"SHAPESHIFT","character"},{"AUTOREPEAT_SPELL$","spell"},{"^COOLDOWN_VIEWER","spell"},{"^ASSISTED_COMBAT","spell"},{"^UPDATE_SPELL_TARGET","spell"},
        {"^SELF_RES_SPELL","spell"},{"^LEARNED_SPELL","character"},{"^MAX_SPELL","spell"},{"^CURRENT_SPELL","spell"},{"^SPELL","spell"},{"^GROUP_BUFF","aura"},{"^HIDDEN_GROUP_BUFFS","aura"},
        -- other players: group, finder, guild, friends, chat channels
        {"^LFG_","group"},{"LFG","group"},{"^PARTY_","group"},{"PARTY_","group"},{"^RAID_","group"},{"_RAID$","group"},{"RAID_","group"},{"^GROUP_","group"},{"^READY_CHECK","group"},
        {"^ROLE_","group"},{"^PLAYER_ROLES","group"},{"^INSTANCE_GROUP","group"},{"^INSTANCE_ABANDON","group"},{"^INSTANCE_BOOT","group"},{"^INSTANCE_LEAVER","group"},
        {"^VOTE_KICK","group"},{"^LOBBY_","group"},{"_COUNTDOWN$","group"},{"SUMMON","group"},{"^INCOMING_RESURRECT","group"},{"^RESURRECT_REQUEST$","group"},
        {"GUILD","group"},{"^PETITION_","group"},{"TABARD","group"},{"^FRIENDLIST","group"},{"^IGNORELIST","group"},{"^MUTELIST","group"},{"^WHO_LIST","group"},{"RECENT_ALL","group"},
        {"INVITE","group"},{"FRIEND","group"},{"^CHANNEL_","group"},{"^MENTORSHIP","group"},{"^PLAYER_REPORT","group"},{"^RAF_","group"},{"^DISCORD_","group"},
        {"^SOCIAL_UI","group"},{"^REPORT_PLAYER","group"},{"LANGUAGE","group"},{"^CAUTIONARY","group"},{"^INITIAL_CLUBS","group"},{"^WALK_IN","group"},{"WHISPER","group"},
        {"CHAT","group"},{"^CALENDAR_","map"},
        -- quests and talks
        {"^QUEST","quest"},{"_QUEST","quest"},{"GOSSIP","quest"},{"^TASK_PROGRESS","quest"},{"^SCENARIO_","quest"},{"^TALKINGHEAD","quest"},{"^PLAYER_CHOICE","quest"},{"^CONTENT_TRACKING","quest"},
        {"^SUPER_TRACK","quest"},{"^TRACKABLE","quest"},{"^TRACKING_TARGET","quest"},{"^LORE_TEXT","quest"},{"^ITEM_TEXT_","quest"},{"^SURVEY_","client"},
        -- windows with a price
        {"^COMMODITY_","trade"},{"^BIDS_","trade"},{"^BID_","trade"},{"^BLACK_MARKET","trade"},{"^REPLICATE_ITEM","trade"},{"^EXTRA_BROWSE","trade"},{"^ITEM_SEARCH_RESULTS","trade"},{"^ITEM_KEY_","trade"},
        {"^ITEM_PURCHASED$","trade"},{"MAIL","trade"},{"INBOX","trade"},{"^MERCHANT","trade"},{"^TRAINER","trade"},{"^TRADE_","trade"},{"BANK","trade"},{"MONEY$","trade"},{"^CATALOG_SHOP","client"},{"^ACCOUNT_STORE","client"},
        {"^BULK_","trade"},{"^SECURE_TRANSFER_CANCEL$","trade"},{"^CRAFTINGORDERS","trade"},{"^PLAYER_INTERACTION_MANAGER","trade"},
        -- looks and collections
        {"TRANSMOG","look"},{"MOUNT","look"},{"^HEIRLOOM","look"},{"TOY","look"},{"^DYE_","look"},{"PORTRAIT","unit"},
        -- items
        {"^ENGRAVING","item"},{"^RUNE_UPDATED$","item"},{"^BAG_","item"},{"BAGS_CHANGED$","item"},{"BAG_BAR","item"},{"LOOT","item"},{"^ITEM_","item"},{"_ITEM_INFO","item"},{"^EQUIP","item"},{"INVENTORY","item"},{"_EQUIPMENT_CHANGED$","item"},{"^PLAYER_AVG_ITEM","item"},
        {"ENCHANT","item"},{"^SOCKET_","item"},{"^FORGE_MASTER","item"},{"^BONUS_ROLL","item"},{"^MAIN_SPEC_NEED","item"},{"ITEM_CONFIRM$","item"},{"^CONVERT_TO_BIND","item"},{"^USE_.*CONFIRM$","item"},{"^CONFIRM_BEFORE_USE$","item"},
        {"^END_BOUND","item"},{"^WEAPON_","item"},{"^NEW_RECIPE","progress"},{"^TREASURE_PICKER","item"},{"^CHEST_REWARDS","item"},
        -- achievements, reputation, professions, currency, level
        {"ACHIEVEMENT","progress"},{"^CRITERIA_","progress"},{"FACTION","progress"},{"CURRENCY","progress"},{"^SKILL_LINE","progress"},{"^PROFESSION","progress"},{"^CRAFT","progress"},{"RECIPE","progress"},
        {"ARCHAEOLOGY","progress"},{"^RESEARCH_","progress"},{"TITLE","progress"},{"_XP_","progress"},{"_LEVEL_UP$","progress"},{"^PLAYER_LEVEL","progress"},{"^PLAYER_MAX_LEVEL","progress"},{"EXPANSION_LEVEL","progress"},{"^UPDATE_EXHAUSTION$","progress"},
        {"^TIME_PLAYED","progress"},{"^SHOW_JOURNEYS","progress"},{"^MYTHIC_PLUS","progress"},{"^CHALLENGE_MODE","progress"},{"^PROVING_GROUNDS","progress"},
        -- own character: talents, values, life
        {"TALENT","character"},{"^TRAIT_","character"},{"SPECIALIZATION","character"},{"^SPEC_","character"},{"GLYPH","character"},{"LOADOUT","character"},{"^STARTER_BUILD","character"},{"^TRY_PURCHASE_TO_NODE","character"},{"^CHARACTER_POINTS","character"},
        {"^COMBAT_RATING","character"},{"^MASTERY","character"},{"^AVOIDANCE","character"},{"^LIFESTEAL","character"},{"^STURDINESS","character"},{"^SPEED_UPDATE$","character"},{"^CLASS_TRIAL","character"},{"^ALLIED_RACE","character"},
        {"^UPDATE_MACROS$","character"},{"^UPDATE_STEALTH$","character"},{"^PLAYER_TOTEM","character"},{"^RUNE_","character"},{"^ECLIPSE","character"},{"^RAISED_AS_GHOUL$","character"},{"^MIRROR_TIMER","character"},{"^CONFIRM_BINDER$","map"},
        {"^PLAYER_DEAD$","character"},{"^PLAYER_ALIVE$","character"},{"^PLAYER_UNGHOST$","character"},{"^PLAYER_SKINNED$","character"},{"^CORPSE_","character"},{"^PLAYER_CONTROL","character"},{"^PLAYER_UPDATE_RESTING$","character"},{"^PLAYER_FLAGS","character"},{"VEHICLE","character"},
        {"^UNIT_ATTACK","character"},{"^UNIT_DAMAGE$","character"},{"^UNIT_DEFENSE$","character"},{"^UNIT_RANGED","character"},{"^UNIT_RESISTANCES$","character"},{"^UNIT_STATS$","character"},{"^PLAYER_FARSIGHT","character"},{"^PLAYER_CAMPING$","client"},
        -- places, instances, time, weather
        {"ZONE","map"},{"^MAP_","map"},{"MAP","map"},{"^AREA_POIS","map"},{"VIGNETTE","map"},{"^FOG_OF_WAR","map"},{"^NAVIGATION","map"},{"WAYPOINT","map"},{"TAXI","map"},{"^HEARTHSTONE","map"},{"INSTANCE","map"},{"DIFFICULTY","map"},{"SHARD_TRANSFER","map"},
        {"^WEATHER","map"},{"^DIEL_","map"},{"^EVENT_SCHEDULER","map"},{"^OBJECT_.*_AOI$","map"},{"^NEW_WMO","map"},{"^LOADING_SCREEN","map"},{"WORLD$","map"},{"^WORLD_STATE_TIMER","map"},{"TIMER","map"},{"UI_WIDGET","map"},{"^LEAVING_TUTORIAL","map"},
        -- any unit
        {"NAME_PLATE_","unit"},{"^UNIT_","unit"},{"^INSPECT_READY$","unit"},{"^PLAYER_TARGET_CHANGED$","unit"},{"^PLAYER_FOCUS_CHANGED$","unit"},
        -- the client itself: start and end, settings, screen, sound, films, shop and web windows
        {"^CONSOLE_","client"},{"CONSOLE$","client"},{"CVAR","client"},{"^VARIABLES_LOADED$","client"},{"SAVED_VARIABLES","client"},{"^PLAYER_LOG","client"},{"^PLAYER_QUITING$","client"},{"^LOGOUT_","client"},{"^SETTINGS_","client"},{"^EDIT_MODE","client"},{"SCREENSHOT","client"},{"^CAPTUREFRAMES","client"},
        {"DISPLAY_SIZE","client"},{"^UI_","client"},{"^GX_","client"},{"^ADAPTER_","client"},{"^NOTCHED_","client"},{"^SOUND","client"},{"CINEMATIC","client"},{"MOVIE$","client"},{"^STREAM","client"},{"^MACRO_ACTION_","client"},{"^LUA_WARNING$","client"},
        {"^COLOR_OVERRIDE","client"},{"^FRAME_MANAGER","client"},{"^COMPACT_UNIT","client"},{"^GAME_","client"},{"GAME_MODES","client"},{"^ACTIVE_GAME","client"},{"^INITIAL_HOTFIXES","client"},{"^SIMPLE_","client"},{"BROWSER","client"},{"^EXTERNAL_EVENT","client"},{"TICKET","client"},{"^GM_","client"},
        {"^SHOW_NEW_PRODUCT","client"},{"^SHOW_SUBSCRIPTION","client"},{"^SET_SEEN","client"},{"^BC_26","client"},{"^BEHAVIORAL","client"},{"^ALERT_","client"},{"EVENT_TOAST","client"},{"^GENERIC_","client"},{"^SCRIPTED_","client"},{"^SEARCH_DB","client"},{"^SYS","client"},
        {"^CONFIG_","client"},{"^FIRST_FRAME","client"},{"^OPEN_SPLASH","client"},{"^NPE_","client"},{"^NEWCOMER","client"},{"^HANDLE_UI","client"},{"^EVENT_REALM","client"},{"^PLAYER_CHARACTER_LIST","client"},{"^AVATAR_","client"},{"^GDF_","client"},
    },
}
local T=ns.EventTopics
T.FIELDS={"event:text","args:texts?","n:int?","skipped:int?","anchor:ref?","start:int?","epoch:int?","count:int?",
    "dict:texts?","data:text?","reason:text?"}
T.kinds={}
for topic,kind in pairs(T.types) do T.kinds[kind]=topic end
local cache={}
-- topic of an event, or nil
function T.of(event)
    local topic=cache[event]
    if topic==nil then
        topic=false
        for _,r in ipairs(T.rules) do if event:find(r[1]) then topic=r[2]; break end end
        cache[event]=topic
    end
    return topic or nil
end
-- the journal type it is written as, or nil (event.raw / event.block)
function T.kindOf(event)
    return T.types[T.of(event) or false]
end
