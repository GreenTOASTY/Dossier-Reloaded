local addon, ns = ...
local Store = ns.JournalStore
local Runtime = {status="waiting", errors=0, subscribers={}, types={}}
ns.ReloadedJournal = Runtime

local schemas = {
    {"identity.actor@1", {"guid:text?","name:text?","realm:text?","region:int?","faction:text?","guidStatus:text"}},
    {"identity.observed@1", {"guid:text?","name:text?","realm:text?","region:int?","faction:text?","guidStatus:text"}},
    {"session.started@1", {"build:text","interface:int","addon:text","locale:text?"}},
    {"session.ended@1", {"reason:text"}},
    {"coverage.gap@1", {"previous:ref","reason:text","lastSeen:int?"}},
}

local function restricted(value)
    return (type(issecretvalue) == "function" and issecretvalue(value))
        or (type(canaccessvalue) == "function" and not canaccessvalue(value))
end

local function read(fn, expected, ...)
    if type(fn) ~= "function" then return nil, "missing" end
    local ok, value = pcall(fn, ...)
    if not ok then return nil, "error" end
    if restricted(value) then return nil, "restricted" end
    if type(value) ~= expected or value == "" then return nil, "unavailable" end
    return value, "observed"
end

local function now()
    return read(time, "number")
end

local function readPlayer()
    local guid, guidStatus = read(UnitGUID, "string", "player")
    return {guid=guid, guidStatus=guidStatus, name=read(UnitName,"string","player"),
        realm=read(GetRealmName,"string"), region=read(GetCurrentRegion,"number"),
        faction=read(UnitFactionGroup,"string","player")}
end

local function guidKey(fields)
    if fields.guid then return tostring(fields.region or "?") .. "/" .. fields.guid end
end

local function equalIdentity(a, b)
    for _, key in ipairs({"guid","guidStatus","name","realm","region","faction"}) do
        if a[key] ~= b[key] then return false end
    end
    return true
end

local function remember(self, seq, kind, journal)
    if kind == "identity.actor@1" or kind == "identity.observed@1" then
        local event = journal:Get(seq)
        local id = kind == "identity.actor@1" and seq or event.actor
        local key = guidKey(event.fields)
        self.alias[id] = event.fields
        if key then self.guid[key] = id; self.knownKey[id] = key end
    elseif kind == "session.started@1" or kind == "session.ended@1" then
        local event = journal:Get(seq)
        self.lastSession = kind == "session.started@1" and seq or event.session
        self.closed = kind == "session.ended@1"
        self.lastSeen = event.observedAt
    end
end

local function fail(self, reason)
    self.errors = self.errors + 1
    self.lastError = reason
    if ns.Diag and reason ~= "adapter-error" then ns.Diag.error("journal", tostring(reason)) end
end

-- Modules may declare their type during TOC loading, before SavedVariables
-- are available. Archived types remain readable after a producer is removed.
function Runtime:RegisterType(key, source, fields)
    local def, reason = Store.Definition(key,source,fields)
    if not def then return nil,reason end
    local old = self.types[key]
    if old then
        if old.source ~= source or #old.fields ~= #fields then return nil,"schema-conflict" end
        for i, f in ipairs(fields) do
            if old.fields[i] ~= f then return nil,"schema-conflict" end
        end
        return true
    end
    if self.store then
        local ok, err = self.store:Register(key,source,fields)
        if not ok then return nil,err end
    end
    self.types[key] = def
    return true
end

for _, spec in ipairs(schemas) do
    assert(Runtime:RegisterType(spec[1],"dossier.core",spec[2]))
end

function Runtime:Emit(kind, fields, at, session, actor)
    if self.status ~= "ready" or self.loggingOut then return nil, "unavailable" end
    if restricted(kind) or type(kind) ~= "string" or not self.types[kind] then return nil, "inactive-type" end
    -- P6.4: types the player switched off are not written; history stays untouched.
    local filter = ns.Recording
    if filter and not filter.enabled(kind) then return nil, "recording-off" end
    if not restricted(session) and session == nil then session = self.active end
    if not restricted(actor) and actor == nil then actor = self.actor end
    local seq, err = self.store:Append(kind,fields,at,session,actor)
    -- A row whose required context was not written because its type is switched off is filtered,
    -- not an error.
    if not seq and filter and (err == "required" or err == "context") and filter.filtering() then
        return nil, "recording-off"
    end
    if not seq then fail(self,err); return nil, err end
    if ns.JournalStats then pcall(ns.JournalStats.add,seq,kind,fields,at,session,actor) end
    if ns.NexusProvider then pcall(ns.NexusProvider.add,seq,kind,fields,at,session,actor) end
    return seq
end

-- A character-local marker is only a hint into this exact stream. Never
-- overwrite a foreign/future marker or merge conflicting known GUIDs.
local function characterMarker(char)
    if type(char) ~= "table" then return nil end
    local marker = char.reloaded
    if marker == nil then return nil, true end
    if type(marker) == "table" and marker.version == 1 then return marker, true end
    return nil, false
end

function Runtime:Start(fields, at)
    if self.active or self.status ~= "ready" then return end
    local marker, writable = characterMarker(DossierDBChar)
    local key = guidKey(fields)
    local actor = key and self.guid[key]
    if not actor and marker and marker.stream == self.store.data.stream and self.alias[marker.actor] then
        local known = self.knownKey[marker.actor]
        if not key or not known or key == known then actor = marker.actor end
    end
    if not actor then
        actor = self:Emit("identity.actor@1",fields,at)
        if not actor then return end
        remember(self,actor,"identity.actor@1",self.store)
    elseif not equalIdentity(self.alias[actor],fields) then
        local seq = self:Emit("identity.observed@1",fields,at,0,actor)
        if not seq then return end
        remember(self,seq,"identity.observed@1",self.store)
    end
    -- P6.3: a different stream remembered by this character hints at an account file the game rejected
    self.previousStream = marker and marker.stream or nil
    if writable then DossierDBChar.reloaded = {version=1,stream=self.store.data.stream,actor=actor} end
    if self.lastSession then
        local gap = {previous=self.lastSession, lastSeen=self.lastSeen,
            reason=self.closed and "between-sessions" or "unclosed-session"}
        if not self:Emit("coverage.gap@1",gap,at,0,actor) then return end
    end
    local before = self.store.bytes
    local session = self:Emit("session.started@1", {build=self.build,interface=self.interface,
        addon=ns.constants.VERSION,locale=read(GetLocale,"string")},at,0,actor)
    if session then
        self.active, self.actor, self.lastSession, self.lastSeen, self.closed = session, actor, session, at, false
        self.sessionBytes = before
        self:Dispatch("DOSSIER_SESSION_STARTED")
    end
end

function Runtime:Finish()
    self.pending = nil
    if ns.JournalPacking and self.store then ns.JournalPacking.logout(self.store) end
    if not self.active then self.loggingOut = true; return end
    local at = now()
    if self:Emit("session.ended@1",{reason="logout-or-reload"},at,self.active,self.actor) then
        self.lastSeen, self.closed = at, true
    end
    self.active, self.actor = nil, nil
    self.loggingOut = true
end

function Runtime:Open()
    if self.status ~= "waiting" then return end
    local ok, _, build, _, interface = pcall(GetBuildInfo)
    if not ok or restricted(build) or restricted(interface) or interface ~= 16001 or build ~= "71346" then
        self.status = "unsupported-build"
        return
    end
    self.build, self.interface = build, interface
    self.guid, self.knownKey, self.alias = {}, {}, {}
    self.status = "checking"
    local stream = string.format("dr-%s-%08x-%08x-%08x",tostring(now() or 0),
        math.random(0,0xffffff),math.random(0,0xffffff),math.random(0,0xffffff))
    local timer = C_Timer and C_Timer.After
    local measure = type(debugprofilestop) == "function" and debugprofilestop
    -- Ü1.65: signals before "ready" are lost, so startup must be short. While the loading screen is up
    -- nothing is drawn and a large slice costs no smoothness; afterwards a few milliseconds per frame.
    -- Without a clock the old fixed 256-row step stays.
    local started = measure and measure()
    self.startSteps = 0
    local worker = coroutine.create(function()
        local slice = measure and measure()
        local function rebuild(seq, kind, journal)
            remember(self,seq,kind,journal)
            if ns.ItemJournal then ns.ItemJournal.index(seq,kind,journal) end
            if timer and seq % 16 == 0 then
                local budget = self.inWorld and 4 or 40
                if (measure and measure()-slice >= budget) or (not measure and seq % 256 == 0) then
                    coroutine.yield()
                    slice = measure and measure()
                end
            end
        end
        local journal, err = Store.Open(DossierDB,stream,rebuild)
        if not journal then self.status = "read-only"; fail(self,err); return end
        for key, def in pairs(self.types) do
            local registered, why = journal:Register(key,def.source,def.fields,true)
            if not registered then self.status="read-only"; fail(self,why); return end
        end
        for key, def in pairs(self.types) do journal:Register(key,def.source,def.fields) end
        self.store, self.status = journal, "ready"
        self.startMs = started and math.floor(measure()-started+0.5) or nil
        if ns.Diag then ns.Diag.info("journal", "ready size=%s base=%s version=%s steps=%d ms=%s dropped=%d", tostring(journal.size), tostring(journal.base), tostring(journal.data and journal.data.version), self.startSteps or 0, tostring(self.startMs), self.droppedEarly or 0) end
        if ns.JournalStats then pcall(ns.JournalStats.attach,journal) end
        if ns.JournalPacking then pcall(ns.JournalPacking.schedule) end
        if self.pending then
            local pending = self.pending
            self.pending = nil
            self:Start(pending.fields,pending.at)
        end
    end)
    local function step()
        if self.loggingOut then return end
        self.startSteps = (self.startSteps or 0) + 1
        local resumed = coroutine.resume(worker)
        if not resumed then self.status = "read-only"; fail(self,"initialization"); return end
        if coroutine.status(worker) ~= "dead" then timer(0,step) end
    end
    step()
end

-- One normal Core frame fans each client signal out to registered adapters.
-- Adapters extract reviewed fields before calling Emit.
function Runtime:Subscribe(event, producer, callback)
    local group = self.subscribers[event]
    if not group then
        if event ~= "DOSSIER_SESSION_STARTED" and not ns.RegisterCoreEvent(event) then return nil, "event-unavailable" end
        group = {}
        self.subscribers[event] = group
    end
    for _, sub in ipairs(group) do
        if sub.name == producer then return nil, "duplicate-producer" end
    end
    group[#group+1] = {name=producer,fn=callback}
    return true
end

function Runtime:Dispatch(event, ...)
    if self.loggingOut then return end
    if event == "PLAYER_ENTERING_WORLD" then self.inWorld = true end
    if event == "PLAYER_LEAVING_WORLD" then self.inWorld = false end
    local group = self.subscribers[event]
    if group then
        self.eventCounts = self.eventCounts or {}
        self.eventCounts[event] = (self.eventCounts[event] or 0) + 1
        for _, sub in ipairs(group) do
            if sub.name ~= "dossier.core" and self.status == "checking" then
                -- counted so the startup gap is visible in the diagnostic log
                self.droppedEarly = (self.droppedEarly or 0) + 1
            elseif sub.name == "dossier.core" or self.status == "ready" then
                local ok, err = pcall(sub.fn,self,...)
                if not ok then
                    fail(self,"adapter-error")
                    -- Keep where it failed: event, producer and the first line of the message.
                    local key = event.."|"..sub.name.."|"..string.sub(tostring(err):match("[^\n]*") or "",1,160)
                    self.errorDetails, self.errorKeys = self.errorDetails or {}, self.errorKeys or {}
                    if not self.errorDetails[key] and #self.errorKeys < 20 then
                        table.insert(self.errorKeys,key); self.errorDetails[key] = 0
                    end
                    if self.errorDetails[key] then self.errorDetails[key] = self.errorDetails[key] + 1 end
                    -- diagnostic log: first time, then every 10th and 100th repetition
                    local n = self.errorDetails[key] or 1
                    if ns.Diag and (n == 1 or n == 10 or n == 100 or n % 1000 == 0) then
                        ns.Diag.error("adapter", "%s | %s | %s (x%d)", event, sub.name, tostring(err):match("[^\n]*") or "", n)
                    end
                end
            end
        end
    end
    -- Give subscribed producers their final callback with the session still open.
    if event == "PLAYER_LOGOUT" then self:Finish() end
end

local function subscribe(event, callback)
    if not Runtime:Subscribe(event,"dossier.core",callback) then fail(Runtime,"event-unavailable") end
end

subscribe("ADDON_LOADED",function(self, name)
    if name == addon then self:Open() end
end)
subscribe("PLAYER_LOGIN",function(self)
    if self.status ~= "checking" and self.status ~= "ready" then return end
    local fields, at = readPlayer(), now()
    if self.status == "checking" then self.pending = self.pending or {fields=fields,at=at}
    elseif self.status == "ready" then self:Start(fields,at) end
end)
if not ns.RegisterCoreEvent("PLAYER_LOGOUT") then fail(Runtime,"event-unavailable") end

local function mib(bytes) return string.format("%.1f MiB",(bytes or 0)/1048576) end
function Runtime:Summary()
    -- on the user's command only: refresh the client's memory figure for this add-on
    if type(UpdateAddOnMemoryUsage)=="function" then pcall(UpdateAddOnMemoryUsage) end
    local memory=read(GetAddOnMemoryUsage,"number","Dossier")
    local ram=memory and memory>=0 and mib(memory*1024) or "unbekannt"
    local store=self.store
    local size,bytes=store and store.size or 0,store and store.bytes or 0
    local events=self.active and size-self.active+1 or 0
    local sessionBytes=self.active and self.sessionBytes and bytes-self.sessionBytes or 0
    return string.format("Journal: %s | Ereignisse gesamt: %d (ca. %s in dieser Datei) | aktuelle Sitzung: %d (ca. %s) | archiviert und ausgelagert: %d | Abschnitte: %d | Fehler: %d | Letzter Fehler: %s | Addon-RAM: %s",
        self.status,size,mib(bytes),events,mib(sessionBytes),store and store.base or 0,store and #store.data.segments or 0,
        self.errors,self.lastError or "-",ram)
end
