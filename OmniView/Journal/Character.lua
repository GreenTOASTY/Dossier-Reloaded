local _,ns=...
-- P5.13 - Character build as a change journal: talents, equipment, spellbook and computed stats,
-- each emitted at session start and whenever its content changes (duplicates suppressed). Plus
-- optional read-only price sources of other add-ons (Auctionator, TradeSkillMaster) and which
-- known add-ons are loaded. A missing add-on or API leaves fields empty; nothing fails.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read=E.int,E.text,E.read
local C={DELAY=0.5,PRICE_DELAY=2}
ns.CharacterJournal=C

local function define(kind,fields) assert(J:RegisterType(kind.."@1","omniview.character",fields)) end
local function emit(kind,f)
    if J.active and J.inWorld and not J.loggingOut then return J:Emit(kind.."@1",f,int(read(time))) end
end
define("character.talents",{"trigger:text","unspent:int?","keys:texts","ranks:ints","names:texts"})
define("character.equipment",{"trigger:text","slots:ints","links:texts"})
define("character.spells",{"trigger:text","ids:ints"})
define("character.stats",{"trigger:text","keys:texts","values:ints"})
define("price.external",{"source:text","item:text","itemID:int?","price:int?","age:int?"})
define("addon.integration",{"name:text","loaded:bool","version:text?"})
define("character.actions",{"trigger:text","slots:ints","kinds:texts","ids:ints"})
define("character.traits",{"trigger:text","config:int?","spec:int?","specName:text?","nodes:ints","entries:ints",
    "ranks:ints","spells:ints","names:texts"})
define("character.collection",{"trigger:text","kind:text","part:int","ids:ints","total:int?"})
-- P5.35 (L17) Item level of each equipped item as the client computes it, plus the client's averages (x100).
define("character.itemlevels",{"equipment:ref","slots:ints","levels:ints","average:int?","equipped:int?"})

-- Number, scaled and rounded; secret or non-numeric values stay nil.
local function scaled(v,scale)
    if E.restricted(v) or type(v)~="number" or v~=v then return nil end
    return math.floor(v*(scale or 1)+0.5)
end
-- One value only: a second return value of read(...) must never become the scale (P5.29:
-- GetCategoryNumAchievements returned count and completed, the product was used as count).
local function num(v) return scaled(v) end
local last={}
local function changed(kind,parts)
    local key=table.concat(parts,"\31")
    if last[kind]==key then return false end
    last[kind]=key
    return true
end

-- Forever 1.60 has no GetNumTalentTabs (real session 10.12.2026); without it, tabs and talents are
-- walked until GetTalentTabInfo / GetTalentInfo return nothing.
function C.talents(trigger)
    if type(GetTalentInfo)~="function" then return end
    local tabs=num(read(GetNumTalentTabs))
    if not tabs then
        tabs=0
        while tabs<8 and read(GetTalentTabInfo,tabs+1)~=nil do tabs=tabs+1 end
        if tabs==0 then return end
    end
    local keys,ranks,names={},{},{}
    for tab=1,math.min(tabs,8) do
        local count=num(read(GetNumTalents,tab))
        if not count then
            count=0
            while count<64 and read(GetTalentInfo,tab,count+1)~=nil do count=count+1 end
        end
        for i=1,math.min(count,64) do
            local name,_,tier,column,rank=read(GetTalentInfo,tab,i)
            rank=num(rank)
            if rank and rank>0 and #keys<512 then
                keys[#keys+1]=tab..":"..i..":"..(num(tier) or 0)..":"..(num(column) or 0)
                ranks[#ranks+1]=rank; names[#names+1]=text(name) or ""
            end
        end
    end
    local unspent=num(read(UnitCharacterPoints,"player"))
    local parts={tostring(unspent)}
    for i,k in ipairs(keys) do parts[#parts+1]=k.."="..ranks[i] end
    if changed("talents",parts) then
        emit("character.talents",{trigger=trigger,unspent=unspent,keys=keys,ranks=ranks,names=names})
    end
end

function C.equipment(trigger)
    local slots,links={},{}
    for slot=0,19 do
        local link=text(read(GetInventoryItemLink,"player",slot))
        if link then slots[#slots+1]=slot; links[#links+1]=link end
    end
    local parts={}
    for i,s in ipairs(slots) do parts[i]=s.."="..links[i] end
    if changed("equipment",parts) then
        local seq=emit("character.equipment",{trigger=trigger,slots=slots,links=links})
        if seq and #slots>0 then
            local levels={}
            local detailed=(C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
            for i,link in ipairs(links) do levels[i]=detailed and scaled((read(detailed,link))) or 0 end
            local average,equipped=read(GetAverageItemLevel)
            emit("character.itemlevels",{equipment=seq,slots=slots,levels=levels,average=scaled(average,100),
                equipped=scaled(equipped,100)})
        end
    end
end

local function spellAt(i)
    if C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
        local bank=Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
        local info=read(C_SpellBook.GetSpellBookItemInfo,i,bank)
        if type(info)=="table" then return num(info.spellID or info.actionID) end
    end
    local kind,id=read(GetSpellBookItemInfo,i,"spell")
    if kind=="SPELL" or kind=="FUTURESPELL" then return num(id) end
end
function C.spells(trigger)
    local total=0
    local tabs=num(read(GetNumSpellTabs))
    if tabs then
        for t=1,math.min(tabs,16) do
            local _,_,offset,count=read(GetSpellTabInfo,t)
            total=math.max(total,(num(offset) or 0)+(num(count) or 0))
        end
    elseif C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
        for t=1,math.min(num(read(C_SpellBook.GetNumSpellBookSkillLines)) or 0,16) do
            local info=read(C_SpellBook.GetSpellBookSkillLineInfo,t)
            if type(info)=="table" then total=math.max(total,(num(info.itemIndexOffset) or 0)+(num(info.numSpellBookItems) or 0)) end
        end
    end
    local ids,seen={},{}
    for i=1,math.min(total,1024) do
        local id=spellAt(i)
        if id and not seen[id] and #ids<512 then seen[id]=true; ids[#ids+1]=id end
    end
    if #ids==0 then return end
    table.sort(ids)
    local parts={}
    for i,id in ipairs(ids) do parts[i]=tostring(id) end
    if changed("spells",parts) then emit("character.spells",{trigger=trigger,ids=ids}) end
end

-- Percentages and speeds as hundredths; flat values as they are.
function C.stats(trigger)
    local keys,values={},{}
    local function put(key,v,scale)
        v=scaled(v,scale)
        if v and #keys<512 then keys[#keys+1]=key; values[#values+1]=v end
    end
    for i,name in ipairs({"strength","agility","stamina","intellect","spirit"}) do
        local _,effective=read(UnitStat,"player",i); put(name,effective)
    end
    local _,armor=read(UnitArmor,"player"); put("armor",armor)
    local base,pos,neg=read(UnitAttackPower,"player")
    if num(base) then put("attackPower",base+(num(pos) or 0)+(num(neg) or 0)) end
    base,pos,neg=read(UnitRangedAttackPower,"player")
    if num(base) then put("rangedAttackPower",base+(num(pos) or 0)+(num(neg) or 0)) end
    put("critPct",read(GetCritChance),100); put("rangedCritPct",read(GetRangedCritChance),100)
    put("spellCritPct",read(GetSpellCritChance,2),100); put("dodgePct",read(GetDodgeChance),100)
    put("parryPct",read(GetParryChance),100); put("blockPct",read(GetBlockChance),100)
    local main,off=read(UnitAttackSpeed,"player"); put("mainSpeed",main,100); put("offSpeed",off,100)
    local speed,low,high=read(UnitRangedDamage,"player"); put("rangedSpeed",speed,100); put("rangedMin",low); put("rangedMax",high)
    low,high=read(UnitDamage,"player"); put("meleeMin",low); put("meleeMax",high)
    for i,name in ipairs({"physical","holy","fire","nature","frost","shadow","arcane"}) do
        local _,total=read(UnitResistance,"player",i-1); put("resist."..name,total)
    end
    put("maxHealth",read(UnitHealthMax,"player")); put("maxPower",read(UnitPowerMax,"player"))
    local regen,casting=read(GetManaRegen); put("manaRegen",regen,100); put("manaRegenCasting",casting,100)
    put("moveSpeed",read(GetUnitSpeed,"player"),100)
    local parts={}
    for i,k in ipairs(keys) do if k~="moveSpeed" then parts[#parts+1]=k.."="..values[i] end end
    if #keys>0 and changed("stats",parts) then emit("character.stats",{trigger=trigger,keys=keys,values=values}) end
end

-- Optional price sources. Each item is asked once per session; every call is protected.
local asked={}
local function priceOf(link)
    -- Forever has no global GetItemInfoInstant: until 0.2.61 every price was recorded without its item number
    local id=type(link)=="string" and tonumber(link:match("|Hitem:(%d+)") or link:match("^item:(%d+)")) or nil
    local key=id or link
    if asked[key] then return end
    asked[key]=true
    local I=ns.IntegrationJournal
    if I and I.rate then I.rate(link,id) end
    local A=type(Auctionator)=="table" and type(Auctionator.API)=="table" and Auctionator.API.v1
    if type(A)=="table" and A.GetAuctionPriceByItemLink then
        local price=num(read(A.GetAuctionPriceByItemLink,"OmniView",link))
        local age=A.GetAuctionAgeByItemLink and num(read(A.GetAuctionAgeByItemLink,"OmniView",link)) or nil
        emit("price.external",{source="auctionator",item=link,itemID=id,price=price,age=age})
    end
    if type(TSM_API)=="table" and TSM_API.GetCustomPriceValue and TSM_API.ToItemString then
        local item=read(TSM_API.ToItemString,link)
        if text(item) then
            emit("price.external",{source="tsm-dbmarket",item=link,itemID=id,price=num(read(TSM_API.GetCustomPriceValue,"DBMarket",item))})
        end
    end
end
C.priceOf=priceOf
function C.prices()
    local A=type(Auctionator)=="table" or type(TSM_API)=="table" or type(PawnGetItemData)=="function"
    if not A or not C_Container then return end
    for bag=0,4 do
        for slot=1,math.min(num(read(C_Container.GetContainerNumSlots,bag)) or 0,64) do
            local link=text(read(C_Container.GetContainerItemLink,bag,slot))
            if link then priceOf(link) end
        end
    end
end

-- Every installed add-on with its load state and version (names only; their data is read
-- offline from SavedVariables copies or through their public read APIs).
local listed
local function integrations()
    if listed or not (J.active and J.inWorld) then return end
    listed=true
    local A=C_AddOns or {}
    local count=num(read(A.GetNumAddOns or GetNumAddOns))
    local info=A.GetAddOnInfo or GetAddOnInfo
    local loaded=A.IsAddOnLoaded or IsAddOnLoaded
    local meta=A.GetAddOnMetadata or GetAddOnMetadata
    for i=1,math.min(count or 0,500) do
        local name=text(read(info,i))
        if name then
            local on=read(loaded,name)
            emit("addon.integration",{name=name,loaded=on==true or on==1,version=text(read(meta,name,"Version"))})
        end
    end
end

-- Action bar layout (slots 1..180, as used by the default UI and bar add-ons alike).
function C.actions(trigger)
    local slots,kinds,ids={},{},{}
    for slot=1,180 do
        local kind,id=read(GetActionInfo,slot)
        kind=text(kind)
        if kind and #slots<512 then slots[#slots+1]=slot; kinds[#kinds+1]=kind; ids[#ids+1]=num(id) or 0 end
    end
    local parts={}
    for i,s in ipairs(slots) do parts[i]=s..kinds[i]..ids[i] end
    if changed("actions",parts) then emit("character.actions",{trigger=trigger,slots=slots,kinds=kinds,ids=ids}) end
end

-- Talents of the modern trait system (Forever 1.60: C_ClassTalents/C_Traits, no GetTalentInfo):
-- active config, specialization and every purchased node with its chosen entry and spell.
function C.traits(trigger)
    local CT,T=C_ClassTalents,C_Traits
    if not (CT and CT.GetActiveConfigID and T and T.GetConfigInfo and T.GetTreeNodes and T.GetNodeInfo) then return end
    local config=num(read(CT.GetActiveConfigID))
    local f={trigger=trigger,config=config,nodes={},entries={},ranks={},spells={},names={}}
    local S=C_SpecializationInfo
    local index=S and S.GetSpecialization and num(read(S.GetSpecialization)) or num(read(GetSpecialization))
    if index then
        local id,name=read(S and S.GetSpecializationInfo or GetSpecializationInfo,index)
        f.spec=num(id); f.specName=text(name)
    end
    local info=config and E.table(read(T.GetConfigInfo,config))
    for _,tree in ipairs(info and E.table(info.treeIDs) or {}) do
        for _,node in ipairs(E.table(read(T.GetTreeNodes,tree)) or {}) do
            local n=E.table(read(T.GetNodeInfo,config,node))
            local rank=n and num(n.activeRank)
            local active=n and E.table(n.activeEntry)
            if rank and rank>0 and active and #f.nodes<512 then
                local entry=num(active.entryID)
                local e=entry and T.GetEntryInfo and E.table(read(T.GetEntryInfo,config,entry))
                local d=e and T.GetDefinitionInfo and E.table(read(T.GetDefinitionInfo,e.definitionID))
                local spell=d and num(d.spellID)
                local name=d and text(d.overrideName)
                if not name and spell and C_Spell and C_Spell.GetSpellName then name=text(read(C_Spell.GetSpellName,spell)) end
                f.nodes[#f.nodes+1]=num(node) or 0; f.entries[#f.entries+1]=entry or 0; f.ranks[#f.ranks+1]=rank
                f.spells[#f.spells+1]=spell or 0; f.names[#f.names+1]=name or ""
            end
        end
    end
    local parts={tostring(config),tostring(f.spec)}
    for i,n in ipairs(f.nodes) do parts[#parts+1]=n..":"..f.entries[i]..":"..f.ranks[i] end
    if changed("traits",parts) then emit("character.traits",f) end
end

-- Collection state from the client's own journals (replaces depending on ALL THE THINGS): collected
-- mount IDs, owned pet species, owned toys, known titles. Pet and toy lists follow the journal's
-- current filter where the client offers no unfiltered list, so they are a lower bound ("total" is
-- the client's own count when it has one). Chunks of 512 IDs per row.
local function collected(kind)
    local ids,total={},nil
    if kind=="mount" and C_MountJournal and C_MountJournal.GetMountIDs then
        for _,id in ipairs(read(C_MountJournal.GetMountIDs) or {}) do
            local collectedFlag=select(11,read(C_MountJournal.GetMountInfoByID,id))
            if collectedFlag==true and num(id) then ids[#ids+1]=num(id) end
        end
    elseif kind=="pet" and C_PetJournal and C_PetJournal.GetNumPets then
        local n,owned=read(C_PetJournal.GetNumPets)
        total=num(owned)
        local seen={}
        for i=1,math.min(num(n) or 0,5000) do
            local _,species,isOwned=read(C_PetJournal.GetPetInfoByIndex,i)
            species=num(species)
            if isOwned==true and species and not seen[species] then seen[species]=true; ids[#ids+1]=species end
        end
    elseif kind=="toy" and C_ToyBox and C_ToyBox.GetNumToys and C_ToyBox.GetToyFromIndex then
        total=num(read(C_ToyBox.GetNumLearnedDisplayedToys))
        for i=1,math.min(num(read(C_ToyBox.GetNumToys)) or 0,5000) do
            local id=num(read(C_ToyBox.GetToyFromIndex,i))
            if id and id>0 and PlayerHasToy and read(PlayerHasToy,id)==true then ids[#ids+1]=id end
        end
    elseif kind=="heirloom" and C_Heirloom and C_Heirloom.GetHeirloomItemIDs and C_Heirloom.PlayerHasHeirloom then
        for _,id in ipairs(read(C_Heirloom.GetHeirloomItemIDs) or {}) do
            if num(id) and read(C_Heirloom.PlayerHasHeirloom,id)==true then ids[#ids+1]=num(id) end
        end
    elseif kind=="appearance" and C_TransmogCollection and C_TransmogCollection.GetCategoryAppearances then
        -- Collected transmog appearances (visual IDs) over all collection categories.
        local seen={}
        for category=1,40 do
            for _,a in ipairs(E.table(read(C_TransmogCollection.GetCategoryAppearances,category)) or {}) do
                local id=type(a)=="table" and a.isCollected==true and num(a.visualID)
                if id and not seen[id] then seen[id]=true; ids[#ids+1]=id end
            end
        end
    elseif kind=="quest" then
        -- Every quest the character has ever completed (account history the client keeps).
        local list=C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs and E.table(read(C_QuestLog.GetAllCompletedQuestIDs))
        if list then
            for _,id in ipairs(list) do if num(id) then ids[#ids+1]=num(id) end end
        elseif type(GetQuestsCompleted)=="function" then
            for id,done in pairs(E.table(read(GetQuestsCompleted)) or {}) do if done and num(id) then ids[#ids+1]=num(id) end end
        else
            return
        end
    elseif kind=="title" and GetNumTitles and IsTitleKnown then
        for i=1,math.min(num(read(GetNumTitles)) or 0,5000) do
            if read(IsTitleKnown,i)==true then ids[#ids+1]=i end
        end
    else
        return
    end
    table.sort(ids)
    return ids,total
end
C.COLLECTIONS={"mount","pet","toy","title","heirloom","appearance","quest"}
function C.collections(trigger)
    for _,kind in ipairs(C.COLLECTIONS) do
        local ids,total=collected(kind)
        if ids and changed("collection-"..kind,{table.concat(ids,","),tostring(total)}) then
            local part=1
            repeat
                local chunk={}
                for i=(part-1)*512+1,math.min(#ids,part*512) do chunk[#chunk+1]=ids[i] end
                emit("character.collection",{trigger=trigger,kind=kind,part=part,ids=chunk,total=total})
                part=part+1
            until (part-1)*512>=#ids
        end
    end
end

local pending={}
local function later(kind,fn,delay)
    if pending[kind] then return end
    pending[kind]=true
    local run=function() pending[kind]=nil; fn("change") end
    if C_Timer and C_Timer.After then C_Timer.After(delay or C.DELAY,run) else run() end
end
local function all(trigger)
    if not (J.active and J.inWorld) then return end
    C.talents(trigger); C.traits(trigger); C.equipment(trigger); C.spells(trigger); C.stats(trigger); C.actions(trigger)
    later("collections",C.collections,C.PRICE_DELAY)
end
E.on("OMNIVIEW_SESSION_STARTED",function()
    for k in pairs(last) do last[k]=nil end
    for k in pairs(asked) do asked[k]=nil end
    listed=nil
    all("session-start"); integrations(); later("prices",C.prices,C.PRICE_DELAY)
end)
E.on("PLAYER_ENTERING_WORLD",function() all("enter-world"); integrations(); later("prices",C.prices,C.PRICE_DELAY) end)
for _,event in ipairs({"CHARACTER_POINTS_CHANGED","PLAYER_TALENT_UPDATE"}) do
    E.on(event,function() later("talents",C.talents) end)
end
for _,event in ipairs({"TRAIT_CONFIG_UPDATED","TRAIT_CONFIG_LIST_UPDATED","TRAIT_TREE_CHANGED","PLAYER_TALENT_UPDATE",
        "PLAYER_SPECIALIZATION_CHANGED","ACTIVE_TALENT_GROUP_CHANGED"}) do
    E.on(event,function() later("traits",C.traits) end)
end
E.on("PLAYER_EQUIPMENT_CHANGED",function() later("equipment",C.equipment); later("stats",C.stats) end)
for _,event in ipairs({"SPELLS_CHANGED","LEARNED_SPELL_IN_TAB","LEARNED_SPELL_IN_SKILL_LINE"}) do E.on(event,function() later("spells",C.spells) end) end
for _,event in ipairs({"UNIT_STATS","UNIT_ATTACK_POWER","UNIT_RANGED_ATTACK_POWER","UNIT_RESISTANCES","UNIT_DAMAGE",
        "UNIT_ATTACK_SPEED","UNIT_RANGEDDAMAGE","UNIT_MAXHEALTH","UNIT_MAXPOWER"}) do
    E.on(event,function(unit) if unit==nil or text(unit)=="player" then later("stats",C.stats,1) end end)
end
E.on("PLAYER_LEVEL_UP",function() later("stats",C.stats,1); later("talents",C.talents); later("spells",C.spells) end)
E.on("ACTIONBAR_SLOT_CHANGED",function() later("actions",C.actions,1) end)
E.on("BAG_UPDATE_DELAYED",function() later("prices",C.prices,C.PRICE_DELAY) end)
-- After the auction house closed a price add-on may hold a newer scan: ask again (P5.35, L4).
E.on("AUCTION_HOUSE_CLOSED",function() for k in pairs(asked) do asked[k]=nil end; later("prices",C.prices,C.PRICE_DELAY) end)
for _,event in ipairs({"NEW_MOUNT_ADDED","NEW_PET_ADDED","NEW_TOY_ADDED","TOYS_UPDATED","KNOWN_TITLES_UPDATE",
        "COMPANION_LEARNED","PET_JOURNAL_LIST_UPDATE","HEIRLOOMS_UPDATED",
        "TRANSMOG_COLLECTION_UPDATED","QUEST_TURNED_IN"}) do
    E.on(event,function() later("collections",C.collections,C.PRICE_DELAY) end)
end
