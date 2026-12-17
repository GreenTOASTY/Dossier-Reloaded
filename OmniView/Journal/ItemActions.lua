local _,ns=...
local I,E,J=ns.ItemJournal,ns.Economy,ns.ReloadedJournal
local int,read,text=E.int,E.read,E.text
I.define("action",{"kind:text","state:text","basis:ref?","context:ref?","variant:ref?","itemID:int?",
    "quantity:int?","spell:int?","recipe:int?","quest:int?","slot:int?","guid:text?","map:int?",
    "operation:int?","quality:int?","multicraft:int?","requiredSlots:int?","enchant:bool?"})
I.define("reagent",{"action:ref","slot:int","required:bool?","quantity:int?","options:ints"})
I.define("ammo",{"slot:int","variant:ref?","quantity:int?","state:text"})
-- Loot sources as the client reports them per slot (GetLootSourceInfo): non-player GUIDs only.
I.define("lootsource",{"slot:int","action:ref?","context:ref?","slotType:int?","guids:texts","counts:ints"})
I.define("lootposition",{"context:ref?","ms:int?","anchor:ref?","map:int?","mx:int?","my:int?","wx:int?","wy:int?","z:int?","instance:int?"})
-- 12.12.2026 (ANFORDERUNGSKATALOG A04): what kind of loot window this is, as the client reports it.
I.define("lootkind",{"context:ref?","fishing:bool"})
local craft, use, loot, ammoKey, ammoID
local spells={}
local function now() return int(read(time)) end
local function fresh(row,seconds)
    local at=now()
    return row and row.session==J.active and row.time and at and at>=row.time and at-row.time<=seconds
end
local function action(kind,state,f)
    if not J.inWorld then return end
    f=f or {}
    f.kind,f.state,f.map=kind,state,int(read(C_Map and C_Map.GetBestMapForUnit,"player"))
    return I.emit("action",f)
end
function I.observeSpell(ref,link)
    if spells[ref]~=nil then return end
    local _,id=read(C_Item and C_Item.GetItemSpell or GetItemSpell,link)
    spells[ref]=int(id) or (I.seen[ref] and false)
end
E.on("TRADE_SKILL_CRAFT_BEGIN",function(id)
    id=int(id)
    if not id then return end
    local scheme=E.table(read(C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic,id,false))
    local slots=scheme and E.table(scheme.reagentSlotSchematics)
    local ref=action("craft","begin",{recipe=id,itemID=scheme and int(scheme.outputItemID),
        requiredSlots=slots and #slots<=64 and #slots or nil})
    if not ref then return end
    craft={seq=ref,session=J.active,time=now(),id=id}
    if not slots or #slots>64 then return end
    for index,row in ipairs(slots) do
        row=E.table(row)
        local alternatives=row and E.table(row.reagents)
        if alternatives and #alternatives<=64 then
            local options={}
            for _,r in ipairs(alternatives) do
                r=E.table(r)
                if r and int(r.itemID) then options[#options+1]=r.itemID end
            end
            I.emit("reagent",{action=ref,slot=index,quantity=int(row.quantityRequired),
                required=E.bool(row.required),options=options})
        end
    end
end)
E.on("TRADE_SKILL_ITEM_CRAFTED_RESULT",function(data)
    local d=E.table(data)
    if not d then return end
    local ref=I.variant(d.hyperlink)
    local parent=fresh(craft,15) and craft.seq or nil
    action("craft","result",{basis=parent,variant=ref,itemID=int(d.itemID),quantity=int(d.quantity),
        guid=text(d.itemGUID),operation=int(d.operationID),quality=int(d.craftingQuality),
        enchant=E.bool(d.isEnchant),multicraft=int(d.multicraft)})
    craft=nil
end)
E.on("TRADE_SKILL_CLOSE",function() craft=nil end)
E.on("QUEST_LOOT_RECEIVED",function(id,link,qty)
    action("quest","received",{quest=int(id),variant=I.variant(link),quantity=int(qty)})
end)
-- Own loot receipts from the client's system message. Only the self-receipt formats are
-- parsed, so messages about other players never produce a row.
local selfLoot
local function lootPatterns()
    if selfLoot then return selfLoot end
    selfLoot={}
    for _,name in ipairs({"LOOT_ITEM_SELF_MULTIPLE","LOOT_ITEM_PUSHED_SELF_MULTIPLE","LOOT_ITEM_CREATED_SELF_MULTIPLE",
                          "LOOT_ITEM_SELF","LOOT_ITEM_PUSHED_SELF","LOOT_ITEM_CREATED_SELF"}) do
        local format=_G[name]
        if type(format)=="string" and not I.restricted(format) then
            local p=format:gsub("([%(%)%.%+%-%*%?%[%]%^%$])","%%%1")
            p=p:gsub("%%s","(.+)"):gsub("%%d","(%%d+)")
            table.insert(selfLoot,{pattern="^"..p.."$",kind=name:find("CREATED") and "created" or name:find("PUSHED") and "pushed" or "looted"})
        end
    end
    return selfLoot
end
E.on("CHAT_MSG_LOOT",function(message)
    if type(message)~="string" or I.restricted(message) then return end
    for _,p in ipairs(lootPatterns()) do
        local link,qty=message:match(p.pattern)
        if link then
            local ref=I.variant(link)
            if ref then action("loot","message-"..p.kind,{variant=ref,quantity=int(tonumber(qty)) or 1,context=E.contexts.loot}) end
            return
        end
    end
end)
local function sources(slot,seq,slotType)
    if type(GetLootSourceInfo)~="function" then return end
    local function collect(ok,...)
        if not ok then return end
        local guids,counts={},{}
        local function flush()
            if #guids>0 then
                I.emit("lootsource",{slot=slot,action=seq,context=E.contexts.loot,slotType=slotType,guids=guids,counts=counts})
                guids,counts={},{}
            end
        end
        local n=select("#",...)
        for i=1,n,2 do
            local raw=select(i,...)
            local guid=ns.CombatJournal and ns.CombatJournal.npcGUID(raw)
            if guid then
                guids[#guids+1]=guid
                counts[#counts+1]=int((select(i+1,...))) or 0
                if #guids==512 then flush() end
            end
        end
        flush()
    end
    collect(pcall(GetLootSourceInfo,slot))
end
local function lootWindow()
    if loot then return end
    local count=int(read(GetNumLootItems))
    if not count or count==0 then return end
    loot={}
    local movement=ns.MovementJournal
    if J.inWorld and movement and movement.position then
        local map,instance,v=movement.position()
        local ms,anchor=movement.now()
        I.emit("lootposition",{context=E.contexts.loot,ms=ms,anchor=anchor,map=map,instance=instance,
            mx=v[1],my=v[2],wx=v[3],wy=v[4],z=v[13]})
    end
    if J.inWorld and type(IsFishingLoot)=="function" then
        I.emit("lootkind",{context=E.contexts.loot,fishing=read(IsFishingLoot)==true})
    end
    for slot=1,count do
        local ref=I.variant(read(GetLootSlotLink,slot))
        local seq
        if ref then
            local _,_,qty=read(GetLootSlotInfo,slot)
            local f={variant=ref,quantity=int(qty),context=E.contexts.loot,slot=slot}
            seq=action("loot","visible",f)
            if seq then loot[slot]={basis=seq,context=f.context,slot=slot,variant=ref,quantity=f.quantity} end
        end
        if J.inWorld then sources(slot,seq,int(read(GetLootSlotType,slot))) end
    end
end
-- Fast looting empties the window during LOOT_READY, before LOOT_OPENED; read at the first signal.
E.on("LOOT_READY",lootWindow)
E.on("LOOT_OPENED",lootWindow)
E.on("LOOT_SLOT_CLEARED",function(slot)
    slot=int(slot)
    if slot and loot and loot[slot] then action("loot","cleared",loot[slot]); loot[slot]=nil end
end)
E.on("LOOT_CLOSED",function() loot=nil end)
local useHook
E.on("OMNIVIEW_SESSION_STARTED",function()
    if useHook or not C_Container or type(C_Container.UseContainerItem)~="function" or type(hooksecurefunc)~="function" then return end
    useHook=pcall(hooksecurefunc,C_Container,"UseContainerItem",function(bag,slot)
        if not J.active or not J.inWorld or J.loggingOut or next(E.contexts) then return end
        local item,parent=I.bagSlot(bag,slot)
        if item then
            local ref=action("use","requested",{basis=parent,variant=item[1],slot=int(slot),spell=int(spells[item[1]])})
            use={seq=ref,session=J.active,time=now(),variant=item[1],spell=int(spells[item[1]])}
        end
    end)
end)
local function ammo()
    if not J.inWorld then return end
    local slot=int(read(GetInventorySlotInfo,"AmmoSlot"))
    if not slot or type(GetInventoryItemLink)~="function" then return end
    local ok,link=pcall(GetInventoryItemLink,"player",slot)
    if not ok or I.restricted(link) then return end
    local ref=I.variant(link)
    if link and not ref then return end
    -- R4-82: the count is read even when the client gives no link for the ammo slot.
    local id=not ref and int(read(GetInventoryItemID,"player",slot))
    local count=(ref or (id and id>0)) and int(read(GetInventoryItemCount,"player",slot)) or nil
    local f={slot=slot,variant=ref,quantity=count,state=(ref or (id and id>0)) and "selected" or "unselected"}
    local key=E.key(f,{"slot","variant","quantity","state"})
    if ammoKey~=key and I.emit("ammo",f) then
        ammoKey=key
        -- Some clients expose only the item ID of the ammo slot. Keep that observation separately.
        if id and id>0 and ammoID~=id then
            ammoID=id
            action("ammo","slot-item-id",{slot=slot,itemID=id,quantity=int(read(GetInventoryItemCount,"player",slot))})
        end
    end
end
for _,event in ipairs({"PLAYER_ENTERING_WORLD","BAG_UPDATE_DELAYED","PLAYER_EQUIPMENT_CHANGED","OMNIVIEW_SESSION_STARTED"}) do E.on(event,ammo) end
E.on("UNIT_INVENTORY_CHANGED",function(unit) if text(unit)=="player" then ammo() end end)
-- R4-83: free bag space as a directly queryable state. General bags (family 0) and special bags
-- (quiver, ammo pouch, soul bag, ...) are counted apart, like the default bag bar does.
I.define("bagspace",{"free:int","total:int","specialFree:int","specialTotal:int","bags:int"})
local bagKey
local function bagspace()
    if not J.inWorld then return end
    local C=C_Container
    local freeFn=C and C.GetContainerNumFreeSlots or GetContainerNumFreeSlots
    local sizeFn=C and C.GetContainerNumSlots or GetContainerNumSlots
    if type(freeFn)~="function" or type(sizeFn)~="function" then return end
    local last=int(NUM_BAG_SLOTS) or 4
    if last>8 then return end
    local f={free=0,total=0,specialFree=0,specialTotal=0,bags=0}
    for bag=0,last do
        local size=int(read(sizeFn,bag))
        if size and size>0 then
            local free,family=read(freeFn,bag)
            free,family=int(free),int(family)
            if free then
                f.bags=f.bags+1
                if family and family~=0 then f.specialFree,f.specialTotal=f.specialFree+free,f.specialTotal+size
                else f.free,f.total=f.free+free,f.total+size end
            end
        end
    end
    if f.bags==0 then return end
    local key=E.key(f,{"free","total","specialFree","specialTotal","bags"})
    if key~=bagKey and I.emit("bagspace",f) then bagKey=key end
end
I.bagspace=bagspace
for _,event in ipairs({"BAG_UPDATE_DELAYED","PLAYER_ENTERING_WORLD","OMNIVIEW_SESSION_STARTED"}) do E.on(event,bagspace) end
E.on("UNIT_SPELLCAST_SUCCEEDED",function(unit,_,spell)
    if text(unit)~="player" then return end
    spell=int(spell)
    if spell==13262 then action("disenchant","cast-succeeded",{spell=spell})
    elseif spell and fresh(use,5) and use.spell==spell then
        action("use","cast-succeeded",{spell=spell,basis=use.seq,variant=use.variant});use=nil
    elseif spell==75 then
        local slot=int(read(GetInventorySlotInfo,"AmmoSlot"))
        -- Record every observed shot. The ammunition reference is optional because the
        -- ammo slot may not expose a link; the offline model matches the measured loss.
        local ref=slot and I.variant(read(GetInventoryItemLink,"player",slot))
        local id=slot and not ref and int(read(GetInventoryItemID,"player",slot)) or nil
        action("ammo","auto-shot",{spell=spell,variant=ref,itemID=id and id>0 and id or nil,slot=slot})
    end
end)
E.on("DELETE_ITEM_CONFIRM",function(name,quality,bonding,questWarn)
    local kind,id,link=read(GetCursorInfo)
    if text(kind)=="item" then action("destroy","confirmation-shown",{itemID=int(id),variant=I.variant(link)}) end
end)
E.on("PLAYER_LEAVING_WORLD",function() craft,use,loot,ammoKey,ammoID,bagKey=nil,nil,nil,nil,nil,nil end)
