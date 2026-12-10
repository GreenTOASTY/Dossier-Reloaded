local _, ns = ...

local C = ns.constants
local U = ns.utils

local Kills = {}

Kills.source = nil
Kills.refusedEvents = {}

-- Existing kill records remain available to the export and history views.
local MIN_RATE_SECONDS = 60
local listeners = {}

local session = {
    start = nil,
    kills = 0,
    gold = 0,
    byMob = {},
    recent = {},
    recentMobs = {},
}

local function Now()
    local ok, value = pcall(time)
    return ok and value or 0
end

local function GetStore()
    local db = ns.state and ns.state.db

    if type(db) ~= "table" then
        return nil
    end

    if type(db.kills) ~= "table" then
        db.kills = {}
    end

    if type(db.kills.mobs) ~= "table" then
        db.kills.mobs = {}
    end

    return db.kills
end

local function Notify()
    for _, callback in ipairs(listeners) do
        pcall(callback)
    end
end

function Kills:OnChanged(callback)
    if type(callback) == "function" then
        table.insert(listeners, callback)
    end
end

function Kills:GetMobs()
    local store = GetStore()
    return store and store.mobs or {}
end

function Kills:GetMob(mobID)
    return self:GetMobs()[mobID]
end

function Kills:GetKillCount(mobID)
    local mob = self:GetMob(mobID)
    return mob and mob.kills or 0
end

function Kills:HasData()
    return next(self:GetMobs()) ~= nil
end

function Kills:GetImportInfo()
    local store = GetStore()

    if store and store.importedFrom then
        return { source = store.importedFrom, kills = store.importedKills, at = store.importedAt }
    end

    return nil
end

function Kills:GetTotals()
    local totals = { kills = 0, creatures = 0, gold = 0, byType = {} }
    local byType = {}

    for _, mob in pairs(self:GetMobs()) do
        local kills = mob.kills or 0
        local kind = mob.creatureType or "Unknown"

        totals.kills = totals.kills + kills
        totals.creatures = totals.creatures + 1
        totals.gold = totals.gold + (mob.gold or 0)
        byType[kind] = (byType[kind] or 0) + kills
    end

    for kind, kills in pairs(byType) do
        table.insert(totals.byType, { name = kind, kills = kills })
    end

    table.sort(totals.byType, function(a, b)
        if a.kills ~= b.kills then
            return a.kills > b.kills
        end

        return a.name < b.name
    end)

    return totals
end

function Kills:GetSession()
    local seconds = math.max(0, Now() - (session.start or Now()))
    local creatures = {}
    local mobs = self:GetMobs()

    for _, mobID in ipairs(session.recentMobs) do
        local mob = mobs[mobID]
        table.insert(creatures, {
            mobID = mobID,
            name = mob and mob.name or "Unknown",
            count = session.byMob[mobID] or 0,
            classification = mob and mob.classification or nil,
        })
    end

    return {
        kills = session.kills,
        gold = session.gold,
        seconds = seconds,
        killsPerHour = session.kills * 3600 / math.max(seconds, MIN_RATE_SECONDS),
        byMob = session.byMob,
        recent = session.recent,
        creatures = creatures,
    }
end

function Kills:ResetSession()
    session.start = Now()
    session.kills = 0
    session.gold = 0
    session.byMob = {}
    session.recent = {}
    session.recentMobs = {}
    Notify()
end

-- Sorted list of { id, mob } for the Kills tab and the export.
function Kills:GetSortedMobs(sortKey, filter)
    local list = {}
    local needle = U.IsNonEmptyString(filter) and string.lower(filter) or nil

    for id, mob in pairs(self:GetMobs()) do
        if not needle or string.find(string.lower(mob.name or ""), needle, 1, true) then
            table.insert(list, { id = id, mob = mob })
        end
    end

    table.sort(list, function(a, b)
        if sortKey == "name" then
            if (a.mob.name or "") ~= (b.mob.name or "") then
                return (a.mob.name or "") < (b.mob.name or "")
            end
        elseif sortKey == "recent" then
            if (a.mob.lastKill or 0) ~= (b.mob.lastKill or 0) then
                return (a.mob.lastKill or 0) > (b.mob.lastKill or 0)
            end
        elseif (a.mob.kills or 0) ~= (b.mob.kills or 0) then
            return (a.mob.kills or 0) > (b.mob.kills or 0)
        end

        return a.id < b.id
    end)

    return list
end

function Kills:IsTooltipEnabled()
    local db = ns.state and ns.state.db
    return not (type(db) == "table" and db.killTooltip == false)
end

function Kills:SetTooltipEnabled(enabled)
    local db = ns.state and ns.state.db

    if type(db) == "table" then
        db.killTooltip = enabled ~= false
    end
end

function Kills:Collect()
    local totals = self:GetTotals()
    local top = {}

    for index, entry in ipairs(self:GetSortedMobs("kills")) do
        if index > C.KILLS_EXPORT_TOP then
            break
        end

        table.insert(top, entry.mob)
    end

    local drops = {}
    local seen = {}

    for _, mob in pairs(self:GetMobs()) do
        for _, entry in pairs(mob.loot or {}) do
            if U.IsNonEmptyString(entry.name) and not seen[entry.name] then
                seen[entry.name] = true
                table.insert(drops, entry.name)
            end
        end
    end

    table.sort(drops)

    return {
        key = C.SECTIONS.KILLS,
        title = C.SECTION_LABELS[C.SECTIONS.KILLS],
        totals = totals,
        top = top,
        drops = drops,
        session = self:GetSession(),
        imported = self:GetImportInfo(),
    }
end

session.start = Now()

ns:RegisterModule("Data.Kills", Kills)

ns.Data = ns.Data or {}
ns.Data.Kills = Kills


