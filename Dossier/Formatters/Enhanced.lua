local _, ns = ...
local U = ns.utils
local Formatter = {}
ns.EnhancedFormatter = Formatter

local unavailable = "Not available"
local formatVersion = 2

local function Value(value)
    if type(value) == "boolean" then return value and "Yes" or "No" end
    local text = U.ToSafeString(value)
    if not text or text == "" or text == "Unknown Item" then return unavailable end
    return (text:gsub("[\r\n]", " "))
end

local function Field(lines, label, value, status)
    lines[#lines + 1] = "- " .. label .. ": " .. Value(value)
        .. (status and " (" .. status .. ")" or "")
end

local function Stamp(value)
    -- Store and export the original Unix timestamp, independent of client locale.
    return U.ToSafeNumber(value)
end

local function Subsection(lines, name)
    lines[#lines + 1] = ""
    lines[#lines + 1] = "== " .. name .. " =="
end

local function Entries(lines, label, entries)
    if not entries or #entries == 0 then
        Field(lines, label, nil)
        return
    end
    for _, entry in ipairs(entries) do Field(lines, label, entry) end
end

local function FlightPaths(lines, data)
    Subsection(lines, "Unlocked flight points")
    if not data or #data.points == 0 then
        Field(lines, "Flight points", nil, "open a flight master's map to record them")
        return
    end
    Field(lines, "Flight points confirmed by flight masters", data.confirmedCount)
    Field(lines, "Flight points from OpenMap cache", #data.points - data.confirmedCount)
    Field(lines, "Last flight master scan (Unix)", Stamp(data.lastScannedAt))
    for _, point in ipairs(data.points) do
        Field(lines, "Flight point", Value(point.name) .. " | Node ID " .. Value(point.nodeID)
            .. " | Map ID " .. Value(point.mapID) .. " | Source " .. Value(point.source)
            .. " | Last seen (Unix) " .. Value(point.observedAt))
    end
end

local function Item(lines, item, source, bagID, slot, knownCount)
    local details = item.details
    if not details then
        -- Historical snapshots carry the exact link but predate slot tooltip capture.
        local copy = U.ShallowCopy(item)
        ns.ItemDetails.Capture(copy)
        details = copy.details
    end
    local enchant = item.enhancements and item.enhancements.enchant or {}
    local enchantID = details.enchantID or enchant.id
    local bound = details.bound
    if bound == nil and item.enhancements and item.enhancements.binding then
        bound = item.enhancements.binding.isBound
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = Value(U.GetItemNameFromLink(item.link) or item.name)
    Field(lines, "Location", source)
    Field(lines, "Bag ID", bagID)
    Field(lines, "Slot", slot)
    Field(lines, "Count", knownCount)
    Field(lines, "Item ID", item.itemID)
    Field(lines, "Item link", item.link)
    Field(lines, "Item string", details.itemString)
    Field(lines, "Random suffix ID", details.suffixID)
    Field(lines, "Item level", item.itemLevel)
    Field(lines, "Quality", item.quality or item.rarity)
    Field(lines, "Bound", bound)
    Field(lines, "Binding type", details.bindType)
    Field(lines, "Binding text", details.bindingText)
    Field(lines, "Armor", details.armor)
    Field(lines, "Weapon speed", details.speed or item.weaponSpeed)
    Field(lines, "Weapon DPS", details.dps and string.format("%.2f", details.dps))
    Field(lines, "Weapon damage min", details.damageMin or item.weaponDamageMin)
    Field(lines, "Weapon damage max", details.damageMax or item.weaponDamageMax)
    Field(lines, "Enchant ID", enchantID)
    Field(lines, "Enchant name and effect", details.enchantText or enchant.text)
    Field(lines, "Set ID", details.setID)
    local stats = item.stats or {}
    if #stats == 0 then Field(lines, "Item stats", nil) end
    for _, stat in ipairs(stats) do
        Field(lines, "Item stat " .. stat.key, stat.value)
    end
    if details.ratings then
        local keys = {}
        for key in pairs(details.ratings) do keys[#keys + 1] = key end
        table.sort(keys)
        for _, key in ipairs(keys) do Field(lines, "Combat rating " .. key, details.ratings[key]) end
    else
        Field(lines, "Hit and critical ratings", nil)
    end
    Entries(lines, "Item effect", details.effects)
    Entries(lines, "Set name or bonus", details.setLines)
    Entries(lines, "Tooltip", details.tooltip)
end

local function Containers(lines, sections, scope)
    for _, section in ipairs(sections or {}) do
        for _, item in ipairs(section.items or {}) do
            if item.equipLoc or item.dataPending or not item.link
                or (item.details and (item.details.enchantText or (item.details.enchantID or 0) > 0))
            then
                local count = item.observedCount
                if count == nil and not item.details then count = item.count end
                Item(lines, item, scope .. " / " .. Value(section.name), section.bagID, item.slot, count)
            end
        end
    end
end

local function Inventory(lines, data)
    Subsection(lines, "Equipment item details")
    if data.equipment then
        for _, slot in ipairs(data.equipment.slots or {}) do
            if slot.item then Item(lines, slot.item, "Equipped / " .. Value(slot.slot), nil, slot.slotId, 1) end
        end
    end
    if data.bags then Containers(lines, data.bags.sections, "Inventory") end
    if data.bank then
        local bank = data.bank
        local source = bank.available and (bank.cached and "Cached; may be stale" or "Live")
            or bank.fallback and "Companion snapshot; may be stale" or unavailable
        Field(lines, "Bank data freshness", source)
        Field(lines, "Bank last successful scan (Unix)", Stamp(bank.lastUpdated))
        if bank.cached and not bank.layoutVersion then
            Field(lines, "Bank slot mapping", nil, "legacy snapshot; open the bank to rescan")
        end
        Containers(lines, bank.sections, bank.cached and "Bank (cached)" or "Bank")
        if bank.fallback then Containers(lines, bank.fallback.sections, "Bank (Syndicator)") end
        if bank.accountSections then
            Field(lines, "Account bank data freshness", bank.accountLive and "Live" or "Cached; may be stale")
            Field(lines, "Account bank last successful scan (Unix)", Stamp(bank.accountLastUpdated))
            Containers(lines, bank.accountSections, bank.accountLive and "Account Bank" or "Account Bank (cached)")
        end
    end
end

local function Auras(lines, label, auras, status)
    if not auras or #auras == 0 then
        Field(lines, label, not status and auras and "None" or nil, status)
        return
    end
    if status then Field(lines, label .. " scan", "Partial", status) end
    for _, aura in ipairs(auras) do
        Field(lines, label, Value(aura.name) .. " | Spell ID " .. Value(aura.spellID)
            .. " | Stacks " .. Value(aura.applications) .. " | Duration " .. Value(aura.duration)
            .. " | Expires at (client clock) " .. Value(aura.expiresAt))
    end
end

local function Character(lines, data)
    Subsection(lines, "Additional character stats")
    for _, field in ipairs(data.additionalStats or {}) do
        Field(lines, field.label, field.value, field.status)
    end
    local attackPower = data.attackPower or {}
    Field(lines, "Attack power (base)", attackPower.base)
    Field(lines, "Attack power (effective)", attackPower.effective)
    local armor = data.armor or {}
    Field(lines, "Armor (base)", armor.base)
    Field(lines, "Armor (effective)", armor.effective)
    local health = data.resources and data.resources.health or {}
    Field(lines, "Health (current)", health.current, health.currentStatus)
    Field(lines, "Health (maximum)", health.max, health.maxStatus)
    Field(lines, "Unbuffed primary stats", nil, "client provides no independently verified buff-free snapshot")
    Field(lines, "Active shapeshift form", data.form)
    Auras(lines, "Buff", data.buffs, data.buffsStatus)
    Auras(lines, "Debuff", data.debuffs, data.debuffsStatus)
end

local function Talents(lines, data)
    Subsection(lines, "Talent specializations")
    if #(data.specGroups or {}) == 0 then Field(lines, "Specialization groups", nil) end
    for _, group in ipairs(data.specGroups or {}) do
        lines[#lines + 1] = ""
        Field(lines, "Specialization group", group.index)
        Field(lines, "Active", group.active)
        Field(lines, "Talent config ID", group.configID)
        Field(lines, "Talent import string", group.importString, group.importStatus)
        if #(group.trees or {}) == 0 then Field(lines, "Talent trees", nil) end
        for _, tree in ipairs(group.trees or {}) do
            if tree.treeID then
                Field(lines, "Talent tree ID", tree.treeID)
                Field(lines, "Purchased ranks", tree.purchasedPoints)
                for _, currency in ipairs(tree.currencies or {}) do
                    Field(lines, "Talent points", Value(currency.id) .. " | Spent " .. Value(currency.spent)
                        .. " | Available " .. Value(currency.remaining))
                end
                Field(lines, "Talent nodes read / expected",
                    tree.expectedNodes and #(tree.nodes or {}) .. "/" .. tree.expectedNodes)
                for _, branch in ipairs(tree.groups or {}) do
                    Field(lines, "Talent branch", Value(branch.id) .. " | " .. Value(branch.name))
                end
                for _, node in ipairs(tree.nodes or {}) do
                    Field(lines, "Talent node", Value(node.id) .. " | Purchased " .. Value(node.purchased)
                        .. " | Active rank " .. Value(node.activeRank) .. " | Max " .. Value(node.maxRank)
                        .. " | Branch IDs " .. (#node.groups > 0 and table.concat(node.groups, ",") or unavailable))
                    for _, talent in ipairs(node.entries) do
                        Field(lines, "Talent entry", Value(talent.id) .. " | " .. Value(talent.name)
                            .. " | Selected " .. Value(talent.selected) .. " | Spell ID " .. Value(talent.spellID)
                            .. " | Max " .. Value(talent.maxRank))
                    end
                end
            end
        end
    end
end

local function Spellbook(lines, data)
    Subsection(lines, "Spell ranks")
    local count = 0
    for _, sectionKey in ipairs(data.sectionOrder or {}) do
        local section = (data.sections or {})[sectionKey.key]
        for _, spell in ipairs(section and section.spells or {}) do
            if spell.isKnown ~= false and spell.isOffSpec ~= true then
                count = count + 1
                Field(lines, "Spell", Value(spell.name) .. " | Spell ID " .. Value(spell.spellID)
                    .. " | Rank or subtext " .. Value(spell.subName) .. " | Known " .. Value(spell.isKnown))
            end
        end
    end
    if count == 0 then Field(lines, "Spell ranks", nil) end
end

local function PetTraining(lines, data)
    Subsection(lines, "Combat pet training")
    local pet = data.active
    if not pet then
        Field(lines, "Current pet", nil, data.status == "unavailable" and "pet status unavailable" or "no summoned pet")
        return
    end
    Field(lines, "Pet name", pet.name)
    Field(lines, "Pet data source", data.status == "out" and "Live" or "Last saved snapshot; may be stale")
    Field(lines, "Pet spellbook last scan (Unix)", Stamp(pet.abilitiesScannedAt))
    local abilities = pet.abilities or {}
    if pet.abilityStatus or #abilities == 0 then
        local empty = pet.abilities and not pet.abilityStatus and "None" or nil
        Field(lines, "Pet spellbook", #abilities > 0 and "Partial" or empty, pet.abilityStatus)
    end
    for _, ability in ipairs(abilities) do
        Field(lines, "Learned pet ability", Value(ability.name) .. " | Rank or subtext " .. Value(ability.rank)
            .. " | Spell ID " .. Value(ability.spellID) .. " | Passive " .. Value(ability.passive)
            .. (ability.lowRank and " | Lower spellbook rank" or ""))
    end

    local training = pet.training or {}
    Field(lines, "Training points available", training.available, pet.trainingStatus)
    Field(lines, "Training points total", training.total)
    Field(lines, "Training points used", training.used)
    if training.balance and training.balance < 0 then
        Field(lines, "Training point balance", training.balance)
    end
    Field(lines, "Pet training points last scan (Unix)", Stamp(pet.trainingScannedAt))
end

local function Professions(lines, details, skills)
    Subsection(lines, "Profession ownership and freshness")
    if skills then
        for _, group in ipairs(skills.groups or {}) do
            for _, skill in ipairs(group.entries or {}) do
                if skill.professionIndex then
                    Field(lines, "Current character profession skill", Value(skill.name) .. " | "
                        .. Value(skill.rank) .. "/" .. Value(skill.maxRank) .. " | Modifier " .. Value(skill.modifier))
                end
            end
        end
    end
    for _, profession in ipairs(details and details.professions or {}) do
        Field(lines, "Profession", profession.name)
        Field(lines, "Recipe scope", profession.scope or "Character-keyed legacy cache")
        Field(lines, "Recipe freshness",
            profession == details.liveProfession and "Live" or "Cached; may be stale")
        Field(lines, "Recipes last successful scan (Unix)", Stamp(profession.lastUpdated))
        Field(lines, "Profession skill at scan", Value(profession.rank) .. "/" .. Value(profession.maxRank))
        local count, unknown = 0, 0
        for _, recipe in ipairs(profession.recipes or {}) do
            if recipe.learned == true then
                count = count + 1
                Field(lines, "Learned recipe", Value(recipe.name) .. " | Recipe ID " .. Value(recipe.recipeID)
                    .. " | Link " .. Value(recipe.link))
            elseif recipe.learned == nil then
                unknown = unknown + 1
            end
        end
        Field(lines, "Learned recipes listed", count)
        Field(lines, "Recipes with unknown learned status", unknown)
    end
    for _, profession in ipairs(details and details.fallback and details.fallback.professions or {}) do
        Field(lines, "Companion profession", profession.name, "Profession Master; current ownership not verified")
    end
    Field(lines, "Account-wide learned recipes", nil)
end

function Formatter.Append(lines, data)
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Dossier Enhanced:"
    lines[#lines + 1] = "Export Format Version: " .. formatVersion
    if data.location then FlightPaths(lines, data.location.flightPaths) end
    if data.bags or data.bank or data.equipment then Inventory(lines, data) end
    if data.character_stats then Character(lines, data.character_stats) end
    if data.talents then Talents(lines, data.talents) end
    if data.spellbook then Spellbook(lines, data.spellbook) end
    if data.pet then PetTraining(lines, data.pet) end
    if data.profession_details or data.skills then Professions(lines, data.profession_details, data.skills) end
end
