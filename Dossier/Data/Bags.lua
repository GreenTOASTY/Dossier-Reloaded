local _, ns = ...

local U = ns.utils
local C = ns.constants

local Bags = {}

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return false
    end

    return pcall(fn, ...)
end

local function GetContainerNumSlots(bagID)
    if not C_Container
        or type(C_Container.GetContainerNumSlots) ~= "function"
    then
        return 0
    end

    local success, numSlots =
        SafeCall(
            C_Container.GetContainerNumSlots,
            bagID
        )

    if not success then
        return 0
    end

    return U.SafeNumber(numSlots, 0)
end

local function GetBagName(bagID, fallback)
    if C_Container
        and type(C_Container.GetBagName) == "function"
    then
        local success, bagName =
            SafeCall(
                C_Container.GetBagName,
                bagID
            )

        if success
            and U.IsNonEmptyString(bagName)
        then
            return bagName
        end
    end

    return fallback
end

local function CollectBagItems(bagID, fallbackLabel)
    local label =
        GetBagName(
            bagID,
            fallbackLabel
        )

    local section =
        U.MakeSection(label)

    local numSlots =
        GetContainerNumSlots(bagID)

    section.bagID = bagID
    section.numSlots = numSlots
    section.usedSlots = 0

    for slot = 1, numSlots do
        local entry, uncertain = ns.ItemDetails.CollectContainerSlot(bagID, slot)
        if uncertain then entry = {slot = slot, name = "Unknown Item"} end
        if entry then
            section.items[#section.items + 1] = entry
            section.usedSlots = section.usedSlots + 1
        end
    end

    return section
end

local function GetNormalBagCount()
    local count =
        U.ToSafeNumber(NUM_BAG_SLOTS)

    if count ~= nil
        and count >= 0
    then
        return count
    end

    return 4
end

local function GetReagentBagID()
    if not Enum
        or not Enum.BagIndex
    then
        return nil
    end

    return U.ToSafeNumber(
        Enum.BagIndex.ReagentBag
    )
end

function Bags:Collect()
    local sections = {}
    local collectedBagIDs = {}

    U.SafeInsert(
        sections,
        CollectBagItems(
            0,
            "Backpack"
        )
    )

    collectedBagIDs[0] = true

    local normalBagCount =
        GetNormalBagCount()

    for bagID = 1, normalBagCount do
        U.SafeInsert(
            sections,
            CollectBagItems(
                bagID,
                string.format(
                    "Bag %d",
                    bagID
                )
            )
        )

        collectedBagIDs[bagID] = true
    end

    local reagentBagID =
        GetReagentBagID()

    if reagentBagID ~= nil
        and reagentBagID >= 0
        and not collectedBagIDs[reagentBagID]
    then
        U.SafeInsert(
            sections,
            CollectBagItems(
                reagentBagID,
                "Reagent Bag"
            )
        )

        collectedBagIDs[reagentBagID] = true
    end

    local keyring = Enum and Enum.BagIndex and U.ToSafeNumber(Enum.BagIndex.Keyring)
    if keyring and not collectedBagIDs[keyring] and GetContainerNumSlots(keyring) > 0 then
        U.SafeInsert(sections, CollectBagItems(keyring, "Keyring"))
    end

    return {
        key =
            C.SECTIONS.BAGS,

        title =
            C.SECTION_LABELS[
                C.SECTIONS.BAGS
            ],

        sections =
            sections,
    }
end

ns:RegisterModule(
    "Data.Bags",
    Bags
)

ns.Data = ns.Data or {}
ns.Data.Bags = Bags
