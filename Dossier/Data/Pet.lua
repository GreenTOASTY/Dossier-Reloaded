local _, ns = ...

local C = ns.constants
local U = ns.utils

local Pet = {}

local HAPPINESS = {
    [1] = "Unhappy",
    [2] = "Content",
    [3] = "Happy",
}

local function IsSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value) == true
end

local function ReadValues(fn, ...)
    if type(fn) ~= "function" then
        return nil, nil, "API unavailable"
    end

    local ok, value, second = pcall(fn, ...)

    if not ok then
        return nil, nil, "API call failed"
    end

    local status
    if not U.CanRead(value) then
        value, status = nil, "client restricted"
    end
    if not U.CanRead(second) then
        second, status = nil, "client restricted"
    end
    return value, second, status
end

local function Read(fn, ...)
    local value = ReadValues(fn, ...)
    return value
end

local function Text(value)
    if not U.CanRead(value) or type(value) ~= "string" then
        return nil
    end

    value = U.Trim(value)

    if value == "" or value == "Unknown" then
        return nil
    end

    return value
end

local function Number(value)
    if IsSecret(value) then
        return nil
    end

    value = U.ToSafeNumber(value)

    if not value or value <= 0 then
        return nil
    end

    return value
end

local function Store()
    local db = ns.state and ns.state.db

    if type(db) ~= "table" then
        return nil
    end

    if type(db.combatPet) ~= "table" then
        db.combatPet = {}
    end

    return db.combatPet
end

local function PetIsOut()
    local exists = Read(UnitExists, "pet")
    if type(exists) == "boolean" then return exists end
    if Text(Read(UnitName, "pet")) then return true end
end

local function PetSpells()
    local spellBook = C_SpellBook
    local petBank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet
    local modern = petBank ~= nil and spellBook and type(spellBook.HasPetSpells) == "function"
        and type(spellBook.GetSpellBookItemInfo) == "function"
    local count, _, status = ReadValues(modern and spellBook.HasPetSpells or HasPetSpells)
    if type(count) ~= "number" then return nil, status or "pet spellbook not loaded" end
    if not modern and type(GetSpellBookItemName) ~= "function" then return nil, "API unavailable" end

    local abilities = {}
    local seen = {}
    for index = 1, count do
        local spellID, name, rank, passive, lowRank, slotStatus
        if modern then
            local info, _, infoStatus = ReadValues(spellBook.GetSpellBookItemInfo, index, petBank)
            if type(info) ~= "table" then
                status = status or infoStatus or "spellbook entry not loaded"
            elseif not U.CanRead(info.spellID) then
                status = "client restricted"
            elseif Number(info.spellID) then
                -- Real spells have a spell ID. Pet commands and stances do not.
                spellID = Number(info.spellID)
                name, rank = Text(info.name), Text(info.subName)
                if U.CanRead(info.isPassive) and type(info.isPassive) == "boolean" then
                    passive = info.isPassive
                end
                if not name or not rank then
                    local bookName, bookRank, readStatus = ReadValues(spellBook.GetSpellBookItemName, index, petBank)
                    name, rank = name or Text(bookName), rank or Text(bookRank)
                    slotStatus = readStatus
                end
                if C_Spell then
                    name = name or Text(Read(C_Spell.GetSpellName, spellID))
                    rank = rank or Text(Read(C_Spell.GetSpellSubtext, spellID))
                end
                if not name then status = status or "spellbook entry not loaded" end
                lowRank = Read(spellBook.IsSpellBookItemLowRank, index, petBank)
            end
        else
            name, rank, slotStatus = ReadValues(GetSpellBookItemName, index, BOOKTYPE_PET or "pet")
            name, rank = Text(name), Text(rank)
            if not name then status = status or slotStatus or "spellbook entry not loaded" end
        end
        if slotStatus == "client restricted" then status = slotStatus end
        if name or spellID then
            local key = spellID or (name .. "\0" .. (rank or ""))
            if not seen[key] then
                seen[key] = true
                abilities[#abilities + 1] = {
                    name = name, rank = rank, spellID = spellID, passive = passive, lowRank = lowRank == true,
                }
            end
        end
    end
    return abilities, status
end

local function PetTrainingPoints()
    local _, class = ReadValues(UnitClass, "player")
    if type(class) == "string" and class ~= "HUNTER" then return nil, "only applies to hunter pets" end

    local readPoints = C_PetInfo and C_PetInfo.GetPetTrainingPoints
    if type(readPoints) ~= "function" then readPoints = GetPetTrainingPoints end
    local total, used, status = ReadValues(readPoints)
    total, used = U.ToSafeNumber(total), U.ToSafeNumber(used)
    if total == nil and used == nil then return nil, status or "training points not loaded" end
    local balance = total ~= nil and used ~= nil and total - used or nil
    return {
        total = total, used = used, balance = balance,
        available = balance and math.max(0, balance) or nil,
    }, status or (balance == nil and "incomplete training points" or nil)
end

local function PetDiet()
    if type(GetPetFoodTypes) ~= "function" then
        return nil
    end

    local ok, foods = pcall(function()
        return { GetPetFoodTypes() }
    end)

    if not ok or type(foods) ~= "table" then
        return nil
    end

    local names = {}

    for _, food in ipairs(foods) do
        food = Text(food)

        if food then
            table.insert(names, food)
        end
    end

    if #names == 0 then
        return nil
    end

    return table.concat(names, ", ")
end

local function PetHappiness()
    if type(GetPetHappiness) ~= "function" then
        return nil
    end

    local ok, happiness = pcall(GetPetHappiness)

    if not ok or IsSecret(happiness) then
        return nil
    end

    return HAPPINESS[tonumber(happiness)]
end

local function ReadSummoned()
    local name = Text(Read(UnitName, "pet"))

    if not name then
        return nil
    end

    local health = Number(Read(UnitHealth, "pet"))
    local healthMax = Number(Read(UnitHealthMax, "pet"))
    local abilities, abilityStatus = PetSpells()
    local training, trainingStatus = PetTrainingPoints()
    local timestamp = U.ToSafeNumber(Read(time))
    local spells = {}
    for _, ability in ipairs(abilities or {}) do
        if ability.name then
            spells[#spells + 1] = ability.name .. (ability.rank and " (" .. ability.rank .. ")" or "")
        end
    end

    return {
        name = name,
        family = Text(Read(UnitCreatureFamily, "pet")),
        creatureType = Text(Read(UnitCreatureType, "pet")),
        level = Number(Read(UnitLevel, "pet")),
        health = health,
        healthMax = healthMax,
        diet = PetDiet(),
        happiness = PetHappiness(),
        spells = spells,
        abilities = abilities,
        abilityStatus = abilityStatus,
        abilitiesScannedAt = abilities and timestamp or nil,
        training = training,
        trainingStatus = trainingStatus,
        trainingScannedAt = training and training.available ~= nil and timestamp or nil,
    }
end

local function AddStable(pets, name, family, level)
    name = Text(name)

    if not name then
        return
    end

    table.insert(pets, {
        name = name,
        family = Text(family),
        level = Number(level),
    })
end

local function ReadStable()
    local pets = {}

    if C_StableInfo and type(C_StableInfo.GetNumStablePets) == "function" and type(C_StableInfo.GetStablePetInfo) == "function" then
        local ok, count = pcall(C_StableInfo.GetNumStablePets)

        if ok and type(count) == "number" and count > 0 then
            for index = 1, count do
                local okInfo, info = pcall(C_StableInfo.GetStablePetInfo, index)

                if okInfo and type(info) == "table" then
                    AddStable(pets, info.name or info.petName, info.family or info.petType or info.type, info.level)
                end
            end

            if #pets > 0 then
                return pets
            end
        end
    end

    if type(GetStablePetInfo) ~= "function" then
        return pets
    end

    local slots = 4

    if type(GetNumStableSlots) == "function" then
        local ok, num = pcall(GetNumStableSlots)

        if ok and type(num) == "number" and num > 0 then
            slots = num
        end
    elseif type(NUM_PET_STABLE_SLOTS) == "number" and NUM_PET_STABLE_SLOTS > 0 then
        slots = NUM_PET_STABLE_SLOTS
    end

    for index = 1, slots do
        local ok, _, name, level, family = pcall(GetStablePetInfo, index)

        if ok then
            AddStable(pets, name, family, level)
        end
    end

    return pets
end

local previousGUID, previousSnapshot

local function Snapshot()
    local store = Store()
    local out = PetIsOut()
    local active = out and ReadSummoned()

    if active then
        if store then
            local guid = Text(Read(UnitGUID, "pet"))
            local saved = U.ShallowCopy(active)
            if guid and previousGUID == guid and previousSnapshot == store.active then
                if (not active.abilities or active.abilityStatus) and previousSnapshot.abilities
                    and not previousSnapshot.abilityStatus
                then
                    saved.abilities, saved.spells = previousSnapshot.abilities, previousSnapshot.spells
                    saved.abilityStatus, saved.abilitiesScannedAt = nil, previousSnapshot.abilitiesScannedAt
                end
                if not active.trainingScannedAt and previousSnapshot.trainingScannedAt then
                    saved.training, saved.trainingStatus = previousSnapshot.training, previousSnapshot.trainingStatus
                    saved.trainingScannedAt = previousSnapshot.trainingScannedAt
                end
            end
            store.active, store.status = saved, "out"
            previousGUID, previousSnapshot = guid, saved
        end
        return active, "out"
    end

    if out ~= false then return nil, "unavailable" end
    if store and type(store.active) == "table" and Text(store.active.name) then
        store.status = "dismissed"
        return store.active, "dismissed"
    end

    if store then store.status = "none" end
    return nil, "none"
end

function Pet:Collect()
    local active, status = Snapshot()
    local stable = ReadStable()

    return {
        key = C.SECTIONS.PET,
        title = C.SECTION_LABELS[C.SECTIONS.PET],
        status = status,
        active = active,
        stable = stable,
    }
end

local eventFrame = CreateFrame("Frame")
local registeredEvents = {}

local function Register(event)
    local ok, result = pcall(eventFrame.RegisterEvent, eventFrame, event)
    ok = ok and result ~= false

    if ok then
        table.insert(registeredEvents, event)
    end
end

function Pet:SetFeatureActive(on)
    ns.Features.SetEvents(eventFrame, registeredEvents, on)

    if on then
        Snapshot()
    end
end

eventFrame:SetScript("OnEvent", function(_, event, unit)
    if not ns:IsFeatureOn("pet") then
        return
    end

    if event == "UNIT_PET" and unit ~= "player" then
        return
    end

    Snapshot()
end)

Register("PLAYER_LOGIN")
Register("UNIT_PET")
Register("UNIT_PET_TRAINING_POINTS")
Register("PET_INFO_UPDATE")

ns:RegisterModule("Data.Pet", Pet)

ns.Data = ns.Data or {}
ns.Data.Pet = Pet
