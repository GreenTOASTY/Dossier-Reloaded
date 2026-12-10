local _, ns = ...
local U = ns.utils
local FlightPaths = {}
local openMapSession

local function Read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if ok and U.CanRead(value) then return value end
end

local function Name(value)
    if not U.CanRead(value) or type(value) ~= "string" then return nil end
    local name = U.Trim(value)
    if name ~= "" then return name end
end

local function ReadFlightMap(mapID)
    local states = Enum and Enum.FlightPathState
    local nodes = mapID and C_TaxiMap and Read(C_TaxiMap.GetAllTaxiNodes, mapID)
    if type(nodes) == "table" and states and type(states.Current) == "number"
        and type(states.Reachable) == "number"
    then
        local points, current = {}, 0
        for _, info in ipairs(nodes) do
            if U.CanRead(info) and type(info) == "table" and U.CanRead(info.isMapLayerTransition)
                and not info.isMapLayerTransition
            then
                local state = U.ToSafeNumber(info.state)
                local nodeID = U.ToSafeNumber(info.nodeID)
                local name = Name(info.name)
                if state == states.Current and name then current = current + 1 end
                if name and (state == states.Current or state == states.Reachable) then
                    points[#points + 1] = {nodeID = nodeID, name = name}
                end
            end
        end
        if current == 1 then return points end
    end

    if C_TaxiMap and type(C_TaxiMap.GetAllTaxiNodes) == "function" and mapID then return end
    local count = U.ToSafeNumber(Read(NumTaxiNodes))
    if not count or count < 1 then return nil end
    local points, current = {}, 0
    for slot = 1, count do
        local state = Read(TaxiNodeGetType, slot)
        if state == "CURRENT" or state == "REACHABLE" then
            local name = Name(Read(TaxiNodeName, slot))
            if name then
                if state == "CURRENT" then current = current + 1 end
                points[#points + 1] = {name = name}
            end
        end
    end
    if current == 1 then return points end
end

local function Capture()
    local db = ns.state and ns.state.db
    if not openMapSession or type(db) ~= "table" then return false end
    local mapID = U.ToSafeNumber(Read(GetTaxiMapID))
    if mapID and mapID <= 0 then mapID = nil end
    local points = ReadFlightMap(mapID)
    if not points then return false end

    local cache = db.flightPaths
    if type(cache) ~= "table" then
        cache = {}
        db.flightPaths = cache
    end
    if type(cache.points) ~= "table" then cache.points = {} end
    local timestamp = U.ToSafeNumber(Read(time))
    for _, point in ipairs(points) do
        point.mapID = mapID
        point.observedAt = timestamp
        cache.points[point.nodeID or point.name] = point
    end
    cache.lastScannedAt = timestamp or cache.lastScannedAt
    return true
end

function FlightPaths:Collect()
    if openMapSession then Capture() end
    local cache = ns.state and ns.state.db and ns.state.db.flightPaths
    if type(cache) ~= "table" then cache = {} end
    local saved = type(cache.points) == "table" and cache.points or {}
    local points, seenNames = {}, {}

    local function Add(point, source)
        points[#points + 1] = {
            name = point.name, nodeID = point.nodeID, mapID = point.mapID,
            observedAt = point.observedAt, source = source,
        }
        seenNames[point.name] = true
    end

    -- Different node IDs can share a name; a name-only record adds nothing once
    -- an identified node with that name has been observed.
    for _, point in pairs(saved) do
        if point.nodeID then Add(point, "Flight master") end
    end
    for _, point in pairs(saved) do
        if not point.nodeID and not seenNames[point.name] then Add(point, "Flight master") end
    end
    local confirmedCount = #points

    table.sort(points, function(left, right)
        if left.name ~= right.name then return left.name < right.name end
        return (left.nodeID or 0) < (right.nodeID or 0)
    end)

    return {points = points, confirmedCount = confirmedCount, lastScannedAt = cache.lastScannedAt}
end

local eventFrame = CreateFrame("Frame")
for _, event in ipairs({"TAXIMAP_OPENED", "TAXI_NODE_STATUS_CHANGED", "TAXIMAP_CLOSED", "PLAYER_ENTERING_WORLD"}) do
    pcall(eventFrame.RegisterEvent, eventFrame, event)
end

eventFrame:SetScript("OnEvent", function(_, event)
    if event == "TAXIMAP_CLOSED" or event == "PLAYER_ENTERING_WORLD" then
        openMapSession = nil
        return
    end
    if event == "TAXI_NODE_STATUS_CHANGED" then
        if openMapSession then Capture() end
        return
    end
    local session = {}
    openMapSession = session
    if not Capture() and C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0, function()
            if openMapSession == session then Capture() end
        end)
    end
end)

ns:RegisterModule("Data.FlightPaths", FlightPaths)
