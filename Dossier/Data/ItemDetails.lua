local _, ns = ...
local U = ns.utils
local Details = {}
ns.ItemDetails = Details
local liveSlots = setmetatable({}, {__mode = "k"})

local function Read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if ok and U.CanRead(value) then return value end
end

function Details.ItemString(link)
    if U.CanRead(link) and type(link) == "string" then
        return link:match("|H(item:[^|]+)|h") or link:match("^(item:[^%s|]+)$")
    end
end

local function Text(value)
    return type(value) == "string" and U.IsNonEmptyString(value) and value or nil
end

local function Number(text)
    local value = text and text:match("(%d+[.,]?%d*)")
    return value and tonumber((value:gsub(",", ".")))
end

function Details.ReadTooltip(item, bagID, slot)
    if not C_TooltipInfo then return nil end
    local data
    if bagID ~= nil then
        data = Read(C_TooltipInfo.GetBagItem, bagID, slot)
    elseif slot ~= nil then
        data = Read(C_TooltipInfo.GetInventoryItem, "player", slot)
    elseif item.link then
        data = Read(C_TooltipInfo.GetHyperlink, item.link)
    end
    if type(data) == "table" and U.CanRead(data.lines) and type(data.lines) == "table" then
        return data.lines
    end
end

function Details.Capture(item, itemLocation, lines)
    local itemString = Details.ItemString(item.link)
    local result = item.details or {}
    item.details = result
    result.itemString = itemString
    if itemString then
        local enchant = itemString:match("^item:%d+:(%d*)")
        result.enchantID = enchant and tonumber(enchant) or result.enchantID
        local fields = {}
        for field in (itemString .. ":"):gmatch("([^:]*):") do
            fields[#fields + 1] = field
        end
        result.suffixID = tonumber(fields[8])
    end
    local meta = item.link or item.itemID
    if meta then
        local info = U.GetItemMetadata(meta)
        result.bindType = info.bindType or result.bindType
        result.setID = info.setID or result.setID
    end
    for _, stat in ipairs(item.stats or {}) do
        if stat.key:find("HIT_RATING", 1, true) or stat.key:find("CRIT_RATING", 1, true) then
            result.ratings = result.ratings or {}
            result.ratings[stat.key] = stat.value
        elseif stat.key == "ITEM_MOD_ARMOR_SHORT" or stat.key == "RESISTANCE0_NAME" then
            result.armor = stat.value
        end
    end
    if itemLocation and C_Item then
        local bound = Read(C_Item.IsBound, itemLocation)
        if type(bound) == "boolean" then result.bound = bound end
    end
    if not lines or #lines == 0 then return end

    local types = Enum and Enum.TooltipDataLineType or {}
    local enchantType = types.ItemEnchantmentPermanent or 15
    local armor, damageMin, damageMax, speed, dps
    local tooltip, effects, setLines = {}, {}, {}
    for _, line in ipairs(lines) do
        if U.CanRead(line) and type(line) == "table" then
            local left, right = Text(line.leftText), Text(line.rightText)
            local kind = U.ToSafeNumber(line.type)
            if left or right then
                local full = left and right and (left .. " | " .. right) or left or right
                tooltip[#tooltip + 1] = full
                local lower = (left or ""):gsub("[A-Z]", string.lower)
                local rightLower = (right or ""):gsub("[A-Z]", string.lower)
                if kind ~= nil and kind == types.ItemBinding and left then
                    result.bindingText = left
                end
                if kind == enchantType and left then
                    result.enchantText = left
                elseif kind ~= nil and (
                    kind == types.ItemSetName or kind == types.ItemSetPiece
                    or kind == types.ItemSetBonus or kind == types.ItemSetBonusInactive
                ) then
                    setLines[#setLines + 1] = full
                elseif lower:match("^%(%d+%)%s*set")
                    or (result.setID and result.setID > 0 and left and left:match("%(%d+/%d+%)$"))
                then
                    setLines[#setLines + 1] = full
                end
                if (kind ~= nil and (kind == types.ItemSpellTriggerOnEquip
                    or kind == types.ItemSpellTriggerOnUse or kind == types.ItemSpellTriggerOnProc))
                    or lower:match("^equip:")
                    or lower:match("^use:") or lower:match("^chance on hit:")
                    or lower:match("^ausrüsten:") or lower:match("^anlegen:")
                    or lower:match("^benutzen:") or lower:match("^trefferchance:")
                then
                    effects[#effects + 1] = full
                end
                if lower:match("^%d+%s+armor$") or lower:match("^%d+%s+rüstung$") then
                    armor = Number(left)
                end
                if lower:find("damage", 1, true) or lower:find("schaden", 1, true) then
                    local normalized = (left or ""):gsub("–", "-")
                    local low, high = normalized:match("(%d+)%s*%-%s*(%d+)")
                    damageMin, damageMax = tonumber(low) or damageMin, tonumber(high) or damageMax
                end
                if rightLower:match("^speed%s") or rightLower:match("^tempo%s")
                    or rightLower:match("^geschwindigkeit%s")
                then
                    speed = Number(right)
                end
                if lower:find("damage per second", 1, true) or lower:find("schaden pro sekunde", 1, true) then
                    dps = Number(left)
                end
            end
        end
    end
    if #tooltip > 0 then
        result.tooltip = tooltip
        result.effects = effects
        result.setLines = setLines
        result.armor = armor or result.armor
        result.damageMin = damageMin or result.damageMin
        result.damageMax = damageMax or result.damageMax
        result.speed = speed or result.speed
        result.dps = dps or (damageMin and damageMax and speed and speed > 0
            and (damageMin + damageMax) / (2 * speed)) or result.dps
    end
end

function Details.CollectContainerSlot(bagID, slot, inBank)
    local container = C_Container
    if not container or type(container.GetContainerItemInfo) ~= "function" then return nil, true end
    local ok, info = pcall(container.GetContainerItemInfo, bagID, slot)
    if not ok or not U.CanRead(info) then return nil, true end
    if info == nil then return nil, false end
    if type(info) ~= "table" or not U.CanRead(info.hyperlink) or not U.CanRead(info.itemID)
        or not U.CanRead(info.stackCount) then return nil, true end
    local link, id = Text(info.hyperlink), U.ToSafeNumber(info.itemID)
    if not link and not id then return nil, true end
    local location = ItemLocation and Read(ItemLocation.CreateFromBagAndSlot, ItemLocation, bagID, slot)
    local count = U.ToSafeNumber(info.stackCount)
    local item = U.MakeItemEntry(link, count, id, location)
    if item then
        item.slot = slot
        item.observedCount = count
        if not item.link and location and C_Item then
            local guid = Text(Read(C_Item.GetItemGUID, location))
            if guid then
                liveSlots[item] = {bagID = bagID, slot = slot, location = location, guid = guid, inBank = inBank}
                item.dataPending = true
            end
        end
        if item.equipLoc or item.dataPending then
            Details.Capture(item, location, Details.ReadTooltip(item, bagID, slot))
        end
    end
    return item, item == nil
end

function Details.RefreshLiveSlot(item)
    local slot = liveSlots[item]
    liveSlots[item] = nil
    if not slot or not C_Item or (slot.inBank and not ns:IsBankOpen())
        or Text(Read(C_Item.GetItemGUID, slot.location)) ~= slot.guid
    then
        return false
    end
    local updated = Details.CollectContainerSlot(slot.bagID, slot.slot, slot.inBank)
    if not updated or not updated.link then return false end
    for key, value in pairs(updated) do item[key] = value end
    return true
end
