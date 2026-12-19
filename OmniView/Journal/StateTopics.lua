local _,ns=...
-- R4-171 step 32.2 (owner 19.12.2026, "Technik verkleinern, atomar und einsortiert"): every state query belongs to
-- exactly one topic, and its answers are stored under that topic instead of "technical". This file is the only place
-- that says which one; the Companion reads it too (tools/state_topics.py), to bring older archives into this form.
-- spaces: name space of the query -> topic. rules: for the others and for the exceptions, in this order, the first
-- match counts; before="spaces" rules are looked at before the name spaces. The patterns use only ^ $ . and .* ,
-- which mean the same in Lua and in Python.
-- A query without a topic stays in state.raw / state.block; tests/items.lua wants none of the known ones there.
ns.StateTopics={
    before={
        {"^C_Item.IsDressableItem","look"},
    },
    spaces={
        spell="C_Spell C_SpellBook C_SpellActivationOverlay C_SpellDiminish C_ActionBar C_AssistedCombat C_CooldownViewer C_Flyout C_ZoneAbility C_LossOfControl C_SwingTimer",
        aura="C_UnitAuras",
        tooltip="C_TooltipInfo",
        item="C_Item C_Container C_NewItems C_ItemInteraction C_ItemSocketInfo C_ItemUpgrade C_EquipmentSet C_Engraving C_Reforge C_Loot C_LootHistory C_LootJournal C_WorldLootObject C_PaperDollInfo C_Cursor C_ArtifactUI C_RemixArtifactUI",
        look="C_Transmog C_TransmogCollection C_TransmogOutfitInfo C_TransmogSets C_MountJournal C_PetJournal C_ToyBoxInfo C_HeirloomInfo C_DyeColor C_WarbandScene",
        trade="C_AuctionHouse C_Bank C_MerchantFrame C_Mail C_TradeInfo C_Trainer C_GuildBank",
        quest="C_QuestLog C_QuestInfoSystem C_QuestLine C_QuestOffer C_QuestChoice C_QuestSession C_TaskQuest C_GossipInfo C_CampaignInfo C_SuperTrack C_ContentTracking C_PlayerChoice",
        progress="C_AchievementInfo C_Reputation C_MajorFactions C_CurrencyInfo C_TradeSkillUI C_ProfSpecs C_CraftingOrders C_LegendaryCrafting C_SkillInfo C_ResearchInfo",
        character="C_ClassTalents C_Traits C_SpecializationInfo C_PlayerInfo C_Macro C_KeyBindings C_ClickBindings C_StableInfo C_PetInfo C_LevelLink C_DeathInfo C_DeathRecap C_PlayerMentorship",
        map="C_Map C_AreaPoiInfo C_TaxiMap C_Minimap C_VignetteInfo C_FogOfWar C_Navigation C_AdventureMap C_AnimaDiversion C_ArdenwealdGardening C_InvasionInfo C_ContributionCollector C_Calendar C_DateAndTime C_EventScheduler C_Weather C_ScenarioInfo C_DelvesUI C_ChallengeMode C_EncounterJournal C_EncounterEvents C_EncounterWarnings C_InstanceEncounter C_InstanceLeaver C_ModifiedInstance C_RaidLocks C_IslandsQueue C_UIWidgetManager C_SeasonInfo C_Seasons",
        pvp="C_PvP C_EndOfMatchUI C_Commentator",
        group="C_PartyInfo C_PartyPose C_LFGInfo C_LFGList C_LFGListRoles C_LobbyMatchmakerInfo C_GuildInfo C_ChatInfo C_ChatBubbles C_RecentAllies C_IncomingSummon C_SummonInfo C_Ping C_Roleset",
        unit="C_NamePlate C_NamePlateManager C_CreatureInfo C_ModelInfo C_PlayerInteractionManager",
        meter="C_DamageMeter",
        performance="C_AddOnProfiler C_System",
        client="C_AddOns C_CVar C_CinematicList C_ClientScene C_ColorOverrides C_CombatAudioAlert C_CombatLog C_CombatText C_ConfigurationWarnings C_ConsoleScriptCollection C_EditMode C_EventToastManager C_ExternalEventURL C_GamePad C_GamepadUI C_GameRules C_Glue C_ImmersiveInteraction C_InputInterfaceStyle C_InterfaceFileManifest C_Intl C_MacOptions C_RestrictedActions C_Secrets C_SplashScreen C_StringUtil C_Texture C_Tutorial C_UI C_UIColor C_VideoOptions C_XMLUtil",
    },
    rules={
        -- how the computer keeps up
        {"CPUUsage$","performance"},{"MemoryUsage$","performance"},{"Bandwidth$","performance"},{"Callstack","performance"},{"CallstackHeight$","performance"},
        {"^GetEventTime$","performance"},{"^GetNetIpTypes$","performance"},{"^GetScriptBucket","performance"},
        {"Downloaded","performance"},{"FileStreaming","performance"},{"BackgroundLoading","performance"},{"^IsCpuBound$","performance"},
        -- names with a word that would fit another rule below
        {"^GetQuestLogSpecialItem","quest"},{"^GetSkillLineDisplayName","progress"},{"^GetTrainerTradeskill","trade"},
        {"^IsTradeskillTrainer$","trade"},{"^GetGuildBank","trade"},{"^GetNumGuildBank","trade"},{"^GetCurrentGuildBank","trade"},
        {"GuildBank","trade"},{"^GetCursor.*Position$","client"},{"^GetCursorDelta$","client"},{"^IsCursor","client"},
        {"^GetMacro.*Icons$","client"},{"^GetLooseMacro","client"},{"^UnitHasLFG","group"},{"^GetPetition","group"},{"^GetNumPetition","group"},
        {"^CanSignPetition$","group"},{"^GetGuildAchievement","progress"},{"^GetAchievementGuildRep$","progress"},
        {"^GetTotalAchievementPoints$","progress"},{"^GetGuildCharterCost$","group"},{"^GetJournalInfoForSpell","spell"},
        {"^GetPVPGearStat","pvp"},{"^GetItemLevelColor$","item"},{"^GetInspectHonor","pvp"},{"^GetInspectArena","pvp"},
        {"^GetWorldPVP","pvp"},{"^UnitHonor","pvp"},{"^UnitPvp","unit"},{"^GetPlayerInfoByGUID$","unit"},{"^GetPlayersOnServer$","client"},
        {"^IsQuestIDValidSpell","quest"},{"^GetCriteriaSpell$","progress"},{"^GetEquipmentNameFromSpell$","item"},
        {"^GetWorldMapAction","map"},{"^GetFollowerType","spell"},{"^IsPassiveSpell$","spell"},{"^IsInventoryItem","item"},{"^GetLootRoll","item"},
        {"^GetLootThreshold$","group"},{"^GetOptOutOfLoot$","group"},{"^GetActiveLootRoll","item"},{"^HasLootSpec","character"},
        {"^IsPartyWorldPVP$","pvp"},{"^GetRewardPack","quest"},{"^GetRewardText$","quest"},{"^GetReward","quest"},
        {"^GetUnitEmpower","spell"},{"^UnitSpellTarget","spell"},{"^IsXPUserDisabled$","character"},{"^HasAPEffects","character"},{"^HasSPEffects","character"},
        -- other players: group, finder, guild, chat
        {"LFG","group"},{"LFD","group"},{"^GetRFDungeon","group"},{"RFChoice$","group"},{"NumRFDungeons$","group"},{"RandomDungeon","group"},{"RandomScenario","group"},
        {"ForRandomSlot$","group"},{"^GetScenariosChoice","group"},{"Guild","group"},{"^CanEdit","group"},{"^GetNumMembersInRank$","group"},
        {"Channel","group"},{"^GetChat","group"},{"Language","group"},{"Invite","group"},{"^GetNumGroup","group"},{"^GetNumSubgroup","group"},
        {"^GetGroupMemberCounts$","group"},{"^GetRaid","group"},{"RaidMarker","group"},{"^GetNextAvailableRaidTarget","group"},{"RaidTarget","group"},{"ReadyCheck","group"},
        {"^GetParty","group"},{"^IsParty","group"},{"^IsInGroup$","group"},{"^IsInRaid$","group"},{"^IsEveryoneAssistant$","group"},{"MasterLoot","group"},
        {"SetRoleButton$","group"},{"^AreClassRoles","group"},{"^GetLegacyRaid","group"},{"AllowLowLevelRaid$","group"},{"^ResurrectGetOfferer$","group"},
        {"^UnitGroupRoles","group"},{"^UnitGetAvailableRoles$","group"},
        -- player against player
        {"PVP","pvp"},{"Pvp","pvp"},{"Battlefield","pvp"},{"Battleground","pvp"},{"Arena","pvp"},{"WarGame","pvp"},{"^GetPersonalRated","pvp"},{"^GetRatedBattle","pvp"},
        {"^GetDuelerInfo$","pvp"},{"^GetAreaSpiritHealer","pvp"},
        -- quests and talks
        {"Quest","quest"},{"^GetTask","quest"},{"^GetActiveTitle$","quest"},{"^GetAvailableTitle$","quest"},{"^IsActive$","quest"},{"^GetGreetingText$","quest"},
        {"^GetProgressText$","quest"},{"^GetTitleText$","quest"},
        -- achievements, skills, professions, levels
        {"Achievement","progress"},{"Statistic","progress"},{"Category","progress"},{"Archaeology","progress"},{"ArtifactsByRace$","progress"},{"ArtifactInfoByRace$","progress"},
        {"^GetArtifactProgress$","progress"},{"^GetSelectedArtifact","progress"},{"^IsArtifactCompletion","progress"},{"^CanSolveArtifact$","progress"},{"ResearchSite$","progress"},
        {"Profession","progress"},{"Faction","progress"},{"Title","progress"},{"^GetXPExhaustion$","progress"},{"^UnitXP","progress"},{"^GetRestState$","progress"},
        {"Expansion","client"},{"^GetExperience$","progress"},{"^GetMaxPlayerLevel$","progress"},
        -- windows with a price
        {"Merchant","trade"},{"Buyback","trade"},{"RepairAllCost$","trade"},{"Inbox","trade"},{"Mail","trade"},{"^GetLatestThreeSenders$","trade"},{"^GetTrade","trade"},{"Trainer","trade"},
        {"Bank","trade"},{"^GetMoney$","trade"},{"CursorMoney$","trade"},{"^CursorHasMoney$","trade"},{"LegacyAuction","trade"},{"^GetTabardCreation","trade"},
        -- items
        {"Inventory","item"},{"^GetLoot","item"},{"^GetNumLootItems$","item"},{"^IsFishingLoot$","item"},{"^GetAverageItemLevel$","item"},{"ArmorType$","item"},{"^IsRangedWeapon$","item"},
        {"^HasKey$","item"},{"^HasArtifactEquipped$","item"},{"^CursorHasItem$","item"},{"^CanAffordItem","item"},{"^CanLootUnit$","item"},{"^GetCursorInfo$","item"},
        -- own character: talents, forms, values, pet
        {"Talent","character"},{"Specialization","character"},{"SpecGroups$","character"},{"Glyph","character"},{"Shapeshift","character"},{"^GetPet","character"},{"^IsPet","character"},{"^HasPetUI$","character"},{"^GetCallPet","character"},
        {"Macro","character"},{"CritChance","character"},{"HitModifier$","character"},{"HitChance","character"},{"Haste","character"},{"Dodge","character"},{"Parry","character"},{"^GetBlockChance$","character"},{"^GetShieldBlock$","character"},
        {"^GetCombatRating","character"},{"Expertise","character"},{"Mastery","character"},{"^GetArmorPen","character"},{"Regen","character"},{"^GetSpellBonus","character"},{"^GetSpellPenetration$","character"},
        {"^GetOverride","character"},{"Lifesteal$","character"},{"Avoidance$","character"},{"Sturdiness$","character"},{"Versatility","character"},{"Resilience","character"},{"^GetNegativeCorruption","character"},
        {"DualWield","character"},{"^PlayerEffectiveAttack","character"},{"^IsStealthed$","character"},{"^GetSheathState$","character"},{"^GetRuneCount$","character"},{"Totem","character"},{"^GetComboPoints$","character"},
        {"^IsResting$","character"},{"^HasFullControl$","character"},{"^IsFalling$","character"},{"^IsFlying$","character"},{"^IsSwimming$","character"},{"^IsSubmerged$","character"},{"^PlayerIs","character"},
        {"Vehicle","character"},{"^CanEject","character"},{"^GetPossess","character"},{"^HasNoRelease","character"},{"CorpseRecovery","character"},{"ResSickness","character"},{"^ResurrectHas","character"},
        {"^IsThreatWarning","character"},{"^GetActionBarToggles$","character"},{"^GetMirrorTimer","character"},{"^GetNumClasses$","character"},
        -- spells
        {"Spell","spell"},{"^GetActionInfo$","spell"},
        -- places, instances, time
        {"Zone","map"},{"^GetAreaText$","map"},{"^GetBindLocation$","map"},{"Map","map"},{"Taxi","map"},{"^GetNumRoutes$","map"},{"Instance","map"},{"Instances$","map"},{"Difficulty","map"},{"WorldBoss","map"},
        {"^IsIndoors$","map"},{"^IsOutdoors$","map"},{"^IsOutOfBounds$","map"},{"Area$","map"},{"Graveyard$","map"},{"Cemetery","map"},{"^CanHearth","map"},{"^GetCurrentEventID$","map"},{"^GetGameTime$","map"},
        {"^GetLocalGameTime$","map"},{"^GetServerTime$","map"},{"^IsCollisionEnabled$","map"},{"Teleport$","map"},{"^IsAllowedToUser","map"},{"^GetSourceLocation$","map"},
        -- any unit
        {"^Unit","unit"},{"^GetUnit","unit"},{"^GetThreatStatusColor$","unit"},{"^IsUnit","unit"},{"^CanInspect$","unit"},{"^IsTargetLoose$","unit"},{"^ShouldKnowUnit","unit"},
        -- the client itself: version, screen, input, films
        {"^Is.*KeyDown$","client"},{"^IsMouse","client"},{"Mouse","client"},{"Screen","client"},{"Locale","client"},{"^Console","client"},{"Tutorial","client"},{"Cinematic","client"},{"Scene","client"},{"Movie","client"},
        {"Build","client"},{"Client$","client"},{"Realm","client"},{"GamePad","client"},{"Gamepad","client"},{"^GetFonts$","client"},{"UITexture","client"},{"^GetUICamera","client"},{"CameraFOV","client"},{"^GetCredits","client"},
        {"^GetDefaultScale$","client"},{"^GetGameMessageInfo$","client"},{"^GetKeysArray$","client"},{"^GetValuesArray$","client"},{"^GetProtocolTypes$","client"},{"ParentalControls","client"},{"^AreDangerous","client"},
        {"^CanCreateCharacter$","client"},{"^IsLoggedIn$","client"},{"^IsPlayerInWorld$","client"},{"^IsVAS","client"},{"^PlatformIs","client"},{"^IsColdSwap","client"},{"^IsUsing","client"},{"^IsDemonHunter","client"},
        {"^IsServerControlled","client"},{"^GetSecondsUntil","client"},
        -- OmniView's own notes about these queries
        {"^OmniView.","performance"},
    },
}
-- types and their place in the catalog; meter answers have had their own types since 0.2.66
local TOPICS={"spell","aura","item","tooltip","look","trade","quest","progress","character","map","pvp","group","unit","performance","client"}
local T=ns.StateTopics
T.order=TOPICS
local bySpace
local cache={}
-- topic of a query name without its argument, or nil
function T.of(name)
    local topic=cache[name]
    if topic~=nil then return topic or nil end
    if not bySpace then
        bySpace={}
        for key,list in pairs(T.spaces) do for space in list:gmatch("%S+") do bySpace[space]=key end end
    end
    topic=nil
    for _,r in ipairs(T.before) do if name:find(r[1]) then topic=r[2]; break end end
    if not topic then topic=bySpace[name:match("^([%w_]+)%.") or false] end
    if not topic then
        for _,r in ipairs(T.rules) do if name:find(r[1]) then topic=r[2]; break end end
    end
    cache[name]=topic or false
    return topic
end
-- R4-171 (as the event families of Block 30): one type per topic holds both forms. A row with data is a block (as
-- state.block), any other row one answer (as state.raw).
T.FIELDS={"name:text?","values:texts?","n:int?","reason:text?","epoch:int?","count:int?","names:texts?","dict:texts?","data:text?"}
T.kinds={}
for _,topic in ipairs(TOPICS) do T.kinds["query."..topic.."@1"]=topic end
function T.kindOf(name)
    local topic=T.of(name)
    return topic and T.kinds["query."..topic.."@1"] and "query."..topic.."@1" or nil
end
