local _, ns = ...

local U = ns.utils
local C = ns.constants

local Bank = {}

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return false
    end

    return pcall(fn, ...)
end

local function SafeTime()
    if type(time) ~= "function" then
        return nil
    end

    local success, value =
        SafeCall(time)

    if not success then
        return nil
    end

    return U.ToSafeNumber(value)
end

local function GetContainerNumSlots(bagID)
    if not C_Container
        or type(
            C_Container.GetContainerNumSlots
        ) ~= "function"
    then
        return 0
    end

    local success, numSlots =
        SafeCall(
            C_Container.GetContainerNumSlots,
            bagID
        )

    if not success then return nil end
    return U.ToSafeNumber(numSlots)
end

local function GetBagName(
    bagID,
    fallback
)
    if C_Container
        and type(
            C_Container.GetBagName
        ) == "function"
    then
        local success, name =
            SafeCall(
                C_Container.GetBagName,
                bagID
            )

        if success
            and U.IsNonEmptyString(name)
        then
            return name
        end
    end

    return fallback
end

local function CollectBagItems(
    bagID,
    fallbackLabel
)
    local section =
        U.MakeSection(
            GetBagName(
                bagID,
                fallbackLabel
            )
        )

    local numSlots =
        GetContainerNumSlots(
            bagID
        )

    if not numSlots then return nil end
    section.bagID = bagID
    section.numSlots = numSlots
    section.usedSlots = 0

    for slot = 1, numSlots do
        local entry, uncertain = ns.ItemDetails.CollectContainerSlot(bagID, slot, true)
        if uncertain then return nil end
        if entry then
            section.items[#section.items + 1] = entry
            section.usedSlots = section.usedSlots + 1
        end
    end

    return section
end

local function VisibleSections(kind, label)
    if kind == nil or not C_Bank then return end
    local ok, visible = SafeCall(C_Bank.CanViewBank, kind)
    if not ok or not U.CanRead(visible) or visible ~= true then return end
    local available, ids = SafeCall(C_Bank.FetchPurchasedBankTabIDs, kind)
    if not available or not U.CanRead(ids) or type(ids) ~= "table" or #ids == 0 then return end
    local sections, seen = {}, {}
    for _, id in ipairs(ids) do
        if not U.CanRead(id) or type(id) ~= "number" or seen[id] then return end
        local section = CollectBagItems(id, label .. " " .. (#sections+1))
        if not section or section.numSlots <= 0 then return end
        sections[#sections+1], seen[id] = section, true
    end
    return sections
end

local function GetPlayerIdentity()
    local characterName =
        "UnknownCharacter"

    local realmName =
        "UnknownRealm"

    if type(UnitName) == "function" then
        local success, name =
            SafeCall(
                UnitName,
                "player"
            )

        if success
            and U.IsNonEmptyString(name)
        then
            characterName = name
        end
    end

    if type(GetRealmName) == "function" then
        local success, realm =
            SafeCall(GetRealmName)

        if success
            and U.IsNonEmptyString(realm)
        then
            realmName = realm
        end
    end

    return realmName, characterName
end

local function GetBankSnapshotStore(
    createIfMissing
)
    if not ns.state
        or type(ns.state.db) ~= "table"
    then
        return nil
    end

    local db =
        ns.state.db

    if createIfMissing
        and type(db.bankCache) ~= "table"
    then
        db.bankCache = {}
    end

    if type(db.bankCache) ~= "table" then
        return nil
    end

    local realmName,
        characterName =
        GetPlayerIdentity()
    if realmName == "UnknownRealm" or characterName == "UnknownCharacter" then return nil end

    if createIfMissing
        and type(
            db.bankCache[realmName]
        ) ~= "table"
    then
        db.bankCache[realmName] = {}
    end

    local realmStore =
        db.bankCache[realmName]

    if type(realmStore) ~= "table" then
        return nil
    end

    if createIfMissing
        and type(
            realmStore[characterName]
        ) ~= "table"
    then
        realmStore[characterName] = {}
    end

    local characterStore =
        realmStore[characterName]

    if type(characterStore) ~= "table" then
        return nil
    end

    return characterStore
end

function Bank:UpdateCacheFromLive()
    if not ns:IsBankOpen() then
        return nil
    end

    local snapshotStore =
        GetBankSnapshotStore(true)

    if not snapshotStore then
        return nil
    end

    local kinds = Enum and Enum.BankType or {}
    local sections = VisibleSections(kinds.Character, "Bank Tab")
    if not sections then return nil end

    local accountSections = VisibleSections(kinds.Account, "Account Bank Tab")
    local previous = snapshotStore.snapshot
    local timestamp = SafeTime()
    local snapshot = {
        sections = sections,
        lastUpdated = timestamp,
        layoutVersion = 2,
        accountSections = accountSections or (previous and previous.accountSections),
        accountLastUpdated = accountSections and timestamp or (previous and previous.accountLastUpdated),
    }

    snapshotStore.snapshot =
        snapshot

    return snapshot, accountSections ~= nil
end

function Bank:GetCachedSnapshot()
    local snapshotStore =
        GetBankSnapshotStore(false)

    if not snapshotStore
        or type(
            snapshotStore.snapshot
        ) ~= "table"
    then
        return nil
    end

    return snapshotStore.snapshot
end

function Bank:Collect()
    local available = false
    local cached = false
    local sections = {}
    local lastUpdated = nil
    local unavailableMessage = nil

    local liveSnapshot, accountLive
    if ns:IsBankOpen() then liveSnapshot, accountLive = self:UpdateCacheFromLive() end
    local snapshot = liveSnapshot or self:GetCachedSnapshot()
    if snapshot then
        available = true
        cached = not liveSnapshot
        sections = snapshot.sections or {}
        lastUpdated = snapshot.lastUpdated
    else
        unavailableMessage = C.TEXT.BANK_UNAVAILABLE_NO_CACHE
    end

    local fallback = nil

    if not available and ns.Companions then
        local data = ns.Companions:Read("syndicator", "ReadBank")

        if type(data) == "table" and #(data.sections or {}) > 0 then
            fallback = {
                source = "Syndicator",
                note = C.TEXT.SYNDICATOR_BANK_FALLBACK_NOTE,
                sections = data.sections,
            }
        end
    end

    return {
        layoutVersion = snapshot and snapshot.layoutVersion,
        accountSections = snapshot and snapshot.accountSections,
        accountLastUpdated = snapshot and snapshot.accountLastUpdated,
        accountLive = accountLive,
        fallback =
            fallback,

        key =
            C.SECTIONS.BANK,

        title =
            C.SECTION_LABELS[
                C.SECTIONS.BANK
            ],

        available =
            available,

        cached =
            cached,

        lastUpdated =
            lastUpdated,

        unavailableMessage =
            unavailableMessage,

        sections =
            sections,
    }
end

ns:RegisterModule(
    "Data.Bank",
    Bank
)

ns.Data = ns.Data or {}
ns.Data.Bank = Bank
