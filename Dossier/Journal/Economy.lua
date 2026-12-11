local _, ns = ...
local journal = ns.ReloadedJournal
local E = { contexts = {}, unavailable = {} }
ns.Economy = E

local function restricted(value)
    return (type(issecretvalue) == "function" and issecretvalue(value))
        or (type(canaccessvalue) == "function" and not canaccessvalue(value))
end

E.restricted = restricted

function E.int(value)
    if not restricted(value) and type(value) == "number" and value >= 0
        and value <= 9007199254740991 and value == math.floor(value) then return value end
    return nil
end

function E.text(value)
    if not restricted(value) and type(value) == "string" and #value <= 8192 then return value end
    return nil
end

function E.bool(value)
    if not restricted(value) and type(value) == "boolean" then return value end
    return nil
end

function E.read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e, f, g, h, i, j, k, l = pcall(fn, ...)
    if ok then return a, b, c, d, e, f, g, h, i, j, k, l end
end

function E.table(value)
    if restricted(value) or type(value) ~= "table" then return end
    if type(canaccesstable) == "function" and not canaccesstable(value) then return end
    if type(issecrettable) == "function" and issecrettable(value) then return end
    return value
end

function E.type(key, fields)
    assert(journal:RegisterType("economy." .. key .. "@1", "dossier.economy", fields))
end

function E.emit(key, fields)
    if not journal.active then return end
    return journal:Emit("economy." .. key .. "@1", fields, E.int(E.read(time)))
end

local listeners, metrics = {}, {}
E.metrics = metrics
E.type("performance", {"signal:text","calls:int","totalUs:int","maxUs:int"})
function E.on(signal, fn)
    if not listeners[signal] then
        listeners[signal] = {}
        local ok = journal:Subscribe(signal, "dossier.economy", function(_, ...)
            if journal.active then
                local start = E.read(debugprofilestop)
                local failure
                for _, callback in ipairs(listeners[signal]) do
                    local ok, err = pcall(callback, ...)
                    if not ok and failure == nil then failure = err end
                end
                local finish = E.read(debugprofilestop)
                if not restricted(start) and not restricted(finish) and type(start)=="number" and type(finish)=="number" then
                    local us=E.int(math.floor((finish-start)*1000))
                    if us then
                        local m=metrics[signal] or {calls=0,totalUs=0,maxUs=0}
                        m.calls,m.totalUs,m.maxUs=m.calls+1,m.totalUs+us,math.max(m.maxUs,us)
                        metrics[signal]=m
                    end
                end
                -- Re-raise the first failure after all callbacks ran, so the runtime records it.
                if failure ~= nil then error(failure, 0) end
            end
        end)
        if not ok then E.unavailable[#E.unavailable+1] = signal end
    end
    table.insert(listeners[signal],fn)
end

E.type("baseline", {"amount:int","trigger:text"})
E.type("delta", {"previous:ref","before:int","after:int","delta:int","trigger:text","contexts:refs?"})
E.type("gap", {"reason:text","previous:ref?"})
E.type("diagnostic", {"source:text","reason:text","count:int?"})
local balance, previous, gapReason, paused

local function gap(reason)
    if reason ~= gapReason then E.emit("gap", {reason=reason, previous=previous}) end
    balance, previous, gapReason = nil, nil, reason
end

local function sample(trigger)
    if not journal.inWorld then return end
    local raw = E.read(GetMoney)
    local amount = E.int(raw)
    if amount == nil then
        gap(restricted(raw) and "restricted-wallet" or "unavailable-wallet")
        return
    end
    -- P6.4: money that changed while the player had switched recording off is not booked into the
    -- next delta (ingame test 11.12.2026: 13 copper looted during the pause appeared in a 49 copper
    -- change). Once recording is back an explicit gap and a new baseline follow.
    local filter = ns.Recording
    if filter and not filter.enabled("economy.delta@1") then
        if balance ~= nil and balance ~= amount then paused = true end
        return
    end
    if paused then
        paused = nil
        gap("recording-off")
    end
    local seq
    if balance == nil then
        seq = E.emit("baseline", {amount=amount, trigger=trigger})
    elseif balance ~= amount then
        local refs = {}
        for _, ref in pairs(E.contexts) do refs[#refs+1] = ref end
        table.sort(refs)
        seq = E.emit("delta", {previous=previous, before=balance, after=amount,
            delta=amount-balance, trigger=trigger, contexts=#refs > 0 and refs or nil})
    end
    if seq then balance, previous, gapReason = amount, seq, nil end
end

E.on("DOSSIER_SESSION_STARTED", function()
    for _, signal in ipairs(E.unavailable) do E.emit("diagnostic",{source=signal,reason="unavailable-event"}) end
    sample("session-ready")
end)
E.on("PLAYER_ENTERING_WORLD", function() sample("enter-world") end)
E.on("PLAYER_MONEY", function() sample("player-money") end)
E.on("PLAYER_LEAVING_WORLD", function() gap("leaving-world") end)
E.on("PLAYER_LOGOUT", function()
    for signal,m in pairs(metrics) do
        E.emit("performance",{signal=signal,calls=m.calls,totalUs=m.totalUs,maxUs=m.maxUs})
    end
    if journal.errors > 0 then
        E.emit("diagnostic", {source="runtime",reason=journal.lastError or "error",count=journal.errors})
        for _,key in ipairs(journal.errorKeys or {}) do
            local event,producer,message=key:match("^([^|]*)|([^|]*)|(.*)$")
            E.emit("diagnostic",{source=(event or "?").." / "..(producer or "?"),reason="adapter-error: "..(message or ""),
                count=journal.errorDetails[key]})
        end
    end
end)
