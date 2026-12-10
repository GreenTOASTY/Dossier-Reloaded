local _,ns=...
-- P5.13 - Character build as a change journal: talents, equipment, spellbook and computed stats,
-- each emitted at session start and whenever its content changes (duplicates suppressed). Plus
-- optional read-only price sources of other add-ons (Auctionator, TradeSkillMaster) and which
-- known add-ons are loaded. A missing add-on or API leaves fields empty; nothing fails.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read=E.int,E.text,E.read
local C={DELAY=0.5,PRICE_DELAY=2}
ns.CharacterJournal=C

local function define(kind,fields) assert(J:RegisterType(kind.."@1","dossier.character",fields)) end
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

-- Number, scaled and rounded; secret or non-numeric values stay nil.
local function num(v,scale)
    if E.restricted(v) or type(v)~="number" or v~=v then return end
    return math.floor(v*(scale or 1)+0.5)
end
local last={}
local function changed(kind,parts)
    local key=table.concat(parts,"\31")
    if last[kind]==key then return false end
    last[kind]=key
    return true
end

function C.talents(trigger)
    local tabs=num(read(GetNumTalentTabs))
    if not tabs then return end
    local keys,ranks,names={},{},{}
    for tab=1,math.min(tabs,8) do
        for i=1,math.min(num(read(GetNumTalents,tab)) or 0,64) do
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
    if changed("equipment",parts) then emit("character.equipment",{trigger=trigger,slots=slots,links=links}) end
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
        v=num(v,scale)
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
    local id=num(read(GetItemInfoInstant,link))
    local key=id or link
    if asked[key] then return end
    asked[key]=true
    local I=ns.IntegrationJournal
    if I and I.rate then I.rate(link,id) end
    local A=type(Auctionator)=="table" and type(Auctionator.API)=="table" and Auctionator.API.v1
    if type(A)=="table" and A.GetAuctionPriceByItemLink then
        local price=num(read(A.GetAuctionPriceByItemLink,"Dossier",link))
        local age=A.GetAuctionAgeByItemLink and num(read(A.GetAuctionAgeByItemLink,"Dossier",link)) or nil
        emit("price.external",{source="auctionator",item=link,itemID=id,price=price,age=age})
    end
    if type(TSM_API)=="table" and TSM_API.GetCustomPriceValue and TSM_API.ToItemString then
        local item=read(TSM_API.ToItemString,link)
        if text(item) then
            emit("price.external",{source="tsm-dbmarket",item=link,itemID=id,price=num(read(TSM_API.GetCustomPriceValue,"DBMarket",item))})
        end
    end
end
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

local pending={}
local function later(kind,fn,delay)
    if pending[kind] then return end
    pending[kind]=true
    local run=function() pending[kind]=nil; fn("change") end
    if C_Timer and C_Timer.After then C_Timer.After(delay or C.DELAY,run) else run() end
end
local function all(trigger)
    if not (J.active and J.inWorld) then return end
    C.talents(trigger); C.equipment(trigger); C.spells(trigger); C.stats(trigger); C.actions(trigger)
end
E.on("DOSSIER_SESSION_STARTED",function()
    for k in pairs(last) do last[k]=nil end
    for k in pairs(asked) do asked[k]=nil end
    listed=nil
    all("session-start"); integrations(); later("prices",C.prices,C.PRICE_DELAY)
end)
E.on("PLAYER_ENTERING_WORLD",function() all("enter-world"); integrations(); later("prices",C.prices,C.PRICE_DELAY) end)
for _,event in ipairs({"CHARACTER_POINTS_CHANGED","PLAYER_TALENT_UPDATE"}) do
    E.on(event,function() later("talents",C.talents) end)
end
E.on("PLAYER_EQUIPMENT_CHANGED",function() later("equipment",C.equipment); later("stats",C.stats) end)
for _,event in ipairs({"SPELLS_CHANGED","LEARNED_SPELL_IN_TAB"}) do E.on(event,function() later("spells",C.spells) end) end
for _,event in ipairs({"UNIT_STATS","UNIT_ATTACK_POWER","UNIT_RANGED_ATTACK_POWER","UNIT_RESISTANCES","UNIT_DAMAGE",
        "UNIT_ATTACK_SPEED","UNIT_RANGEDDAMAGE","UNIT_MAXHEALTH","UNIT_MAXPOWER"}) do
    E.on(event,function(unit) if unit==nil or text(unit)=="player" then later("stats",C.stats,1) end end)
end
E.on("PLAYER_LEVEL_UP",function() later("stats",C.stats,1); later("talents",C.talents); later("spells",C.spells) end)
E.on("ACTIONBAR_SLOT_CHANGED",function() later("actions",C.actions,1) end)
E.on("BAG_UPDATE_DELAYED",function() later("prices",C.prices,C.PRICE_DELAY) end)
