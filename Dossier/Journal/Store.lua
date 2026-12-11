local _, ns = ...
local Store = {}
Store.__index = Store
ns.JournalStore = Store

local SEGMENT = 2000
local MAX_INT = 9007199254740991
local kinds = {text=true, bool=true, int=true, number=true, ref=true, refs=true, ints=true, texts=true}
local elementKind = {refs="ref", ints="int", texts="text"}

local function restricted(value)
    return (type(issecretvalue) == "function" and issecretvalue(value))
        or (type(canaccessvalue) == "function" and not canaccessvalue(value))
end

local function plain(value)
    return not restricted(value) and type(value) == "table"
        and (type(canaccesstable) ~= "function" or canaccesstable(value))
        and (type(issecrettable) ~= "function" or not issecrettable(value))
        and getmetatable(value) == nil
end

local function integer(value)
    return not restricted(value) and type(value) == "number"
        and math.abs(value) <= MAX_INT and value == math.floor(value)
end

local function stringValue(value, limit)
    return not restricted(value) and type(value) == "string" and #value <= limit
end

local function arraySize(t, limit)
    if not plain(t) then return nil end
    local max, count = 0, 0
    for key in pairs(t) do
        if not integer(key) or key < 1 or key > limit then return nil end
        max, count = math.max(max, key), count + 1
    end
    if max == count then return count end
end

local function only(t, allowed)
    if not plain(t) then return false end
    for k in pairs(t) do
        if restricted(k) or type(k) ~= "string" or not allowed[k] then return false end
    end
    return true
end

local function compile(key, definition)
    if not stringValue(key, 96) or not key:match("^[a-z][a-z0-9_.]*@[1-9]%d*$")
        or not only(definition, {source=true,fields=true}) then return nil end
    if not stringValue(definition.source, 80) or definition.source == "" then return nil end
    local size = arraySize(definition.fields, 64)
    if not size then return nil end
    local fields, names = {}, {}
    for i = 1, size do
        local spec = definition.fields[i]
        if not stringValue(spec, 96) then return nil end
        local name, kind, optional = spec:match("^([A-Za-z][A-Za-z0-9_]*):([a-z]+)(%??)$")
        if not name or not kinds[kind] or names[name] then return nil end
        names[name] = true
        fields[i] = {name=name, kind=kind, optional=optional == "?"}
    end
    return {fields=fields, names=names}
end

local function scalar(kind, value, previous)
    if restricted(value) then return false end
    if kind == "text" then return stringValue(value, 8192) end
    if kind == "bool" then return type(value) == "boolean" end
    if kind == "number" then return type(value) == "number" and math.abs(value) <= MAX_INT end
    if not integer(value) then return false end
    if kind == "ref" then return value > 0 and value <= previous end
    return kind == "int"
end

local function valueOK(kind, value, previous)
    local element = elementKind[kind]
    if not element then return scalar(kind, value, previous) end
    local count = arraySize(value, 512)
    if not count then return false end
    for i = 1, count do
        if not scalar(element, value[i], previous) then return false end
    end
    return true
end

local function copyValue(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for i = 1, #value do result[i] = value[i] end
    return result
end

-- Version 2 (P5.32): rows 1..base were moved to the verified external archive. Context rows of
-- the removed range (sessions, actors, observed identities) stay as pinned copies, so later rows
-- keep valid references and the actor of a character survives.
local CONTEXT = {["session.started@1"]=true, ["identity.actor@1"]=true, ["identity.observed@1"]=true}
Store.SEGMENT = SEGMENT

local function rowAt(store, seq)
    if seq <= store.base then return store.pinned[seq] end
    local offset = seq - store.base - 1
    local segment = store.data.segments[math.floor(offset / SEGMENT) + 1]
    return segment and segment[offset % SEGMENT + 1]
end

local function contextRef(store, ref, previous, key)
    if not integer(ref) then return false end
    return ref == 0 or (ref > 0 and ref <= previous and store.contextKinds[ref] == key)
end

-- Approximate size of a row in the SavedVariables file (the client writes one value per line with
-- indentation and an index comment). Only for the user's storage overview, never for decisions.
local function estimate(value)
    local t = type(value)
    if t == "string" then return #value + 18 end
    if t == "table" then
        local n = 24
        for i = 1, #value do n = n + estimate(value[i]) end
        return n
    end
    return 22
end
Store.estimate = estimate

local function indexRow(self, key, row)
    self.size = self.size + 1
    if row then self.bytes = self.bytes + estimate(row) end
    self.counts[key] = (self.counts[key] or 0) + 1
    if key == "session.started@1" or key == "identity.actor@1" then
        self.contextKinds[self.size] = key
    end
end

local function checkRow(self, row, previous)
    if not plain(row) or not stringValue(row[1], 96) then return false end
    local schema = self.schemas[row[1]]
    if not schema or restricted(row[2]) or (row[2] ~= false and not integer(row[2])) then return false end
    if not contextRef(self, row[3], previous, "session.started@1")
        or not contextRef(self, row[4], previous, "identity.actor@1") then return false end
    for k in pairs(row) do
        if not integer(k) or k < 1 or k > 4 + #schema.fields then return false end
    end
    for i, f in ipairs(schema.fields) do
        local value = row[i + 4]
        if restricted(value) then return false end
        if value == nil then
            if not f.optional then return false end
        elseif not valueOK(f.kind, value, previous) then return false end
    end
    return true
end

-- Migration of the real Enhanced layout is additive. Publish a new namespace
-- only after validation. Unknown versions and invalid rows stay untouched.
function Store.Open(account, stream, progress)
    if not plain(account) then return nil, "account" end
    local data = account.reloaded
    if restricted(data) then return nil, "restricted" end
    if data == nil then
        data = {version=1, stream=stream, catalog={}, segments={}}
    end
    if not plain(data) or restricted(data.version) or (data.version ~= 1 and data.version ~= 2) then return nil, "version" end
    local header = data.version == 1 and {version=true,stream=true,catalog=true,segments=true}
        or {version=true,stream=true,catalog=true,segments=true,base=true,pinned=true}
    if not only(data, header)
        or not stringValue(data.stream, 120) or not data.stream:match("^[%w_%-]+$")
        or not plain(data.catalog) then return nil, "header" end
    local base = data.version == 2 and data.base or 0
    if not integer(base) or base < 0 or base % SEGMENT ~= 0 then return nil, "header" end
    local self = setmetatable({data=data, schemas={}, counts={}, contextKinds={}, size=0, bytes=0,
        base=base, pinned={}}, Store)
    for key, definition in pairs(data.catalog) do
        local schema = compile(key, definition)
        if not schema then return nil, "catalog" end
        self.schemas[key] = schema
    end
    if data.version == 2 then
        local count = arraySize(data.pinned, MAX_INT)
        if not count then return nil, "pinned" end
        local last = 0
        for i = 1, count do
            local entry = data.pinned[i]
            local seq, row = plain(entry) and entry[1], plain(entry) and entry[2]
            if not integer(seq) or seq <= last or seq > base or not plain(row) or not CONTEXT[row[1]] then return nil, "pinned" end
            self.size = seq - 1
            if not checkRow(self, row, seq - 1) then return nil, "pinned" end
            self.size, last = seq, seq
            self.contextKinds[seq], self.pinned[seq] = row[1], row
            self.bytes = self.bytes + estimate(entry)
            if progress then progress(seq, row[1], self) end
        end
        self.size = base
    end
    local segments = arraySize(data.segments, MAX_INT)
    if not segments then return nil, "segments" end
    for index = 1, segments do
        local segment = data.segments[index]
        local count = arraySize(segment, SEGMENT)
        if not count or count == 0 or (index < segments and count ~= SEGMENT) then return nil, "segments" end
        for i = 1, count do
            local row = segment[i]
            if not checkRow(self, row, self.size) then return nil, "invalid-row" end
            indexRow(self, row[1], row)
            if progress then progress(self.size, row[1], self) end
        end
    end
    account.reloaded = data
    return self
end

function Store.Definition(key, source, fields)
    if not compile(key, {source=source,fields=fields}) then return nil, "schema" end
    return {source=source,fields=copyValue(fields)}
end

function Store:Register(key, source, fields, checkOnly)
    local definition = {source=source,fields=fields}
    local schema = compile(key, definition)
    if not schema then return nil, "schema" end
    local existing = self.data.catalog[key]
    if existing then
        if existing.source ~= source or #existing.fields ~= #fields then return nil, "schema-conflict" end
        for i = 1, #fields do
            if fields[i] ~= existing.fields[i] then return nil, "schema-conflict" end
        end
    elseif not checkOnly then
        self.data.catalog[key] = {source=source, fields=copyValue(fields)}
        self.schemas[key] = schema
    end
    return true
end

function Store:Append(key, fields, observedAt, session, actor)
    if not stringValue(key, 96) or not self.schemas[key] then return nil, "unknown-type" end
    if restricted(observedAt) or restricted(session) or restricted(actor) then return nil, "restricted" end
    local schema = self.schemas[key]
    if not only(fields, schema.names) then return nil, "fields" end
    if observedAt ~= nil and not integer(observedAt) then return nil, "time" end
    if session == nil then session = 0 end
    if actor == nil then actor = 0 end
    if not contextRef(self, session, self.size, "session.started@1")
        or not contextRef(self, actor, self.size, "identity.actor@1") then return nil, "context" end
    local row = {key, observedAt or false, session, actor}
    for i, f in ipairs(schema.fields) do
        local value = fields[f.name]
        if restricted(value) then return nil, "restricted" end
        if value == nil then
            if not f.optional then return nil, "required" end
        elseif valueOK(f.kind, value, self.size) then
            row[i + 4] = copyValue(value)
        else
            return nil, "value"
        end
    end
    if self.size >= MAX_INT then return nil, "sequence" end
    local offset = self.size - self.base
    local index = math.floor(offset / SEGMENT) + 1
    local segment = self.data.segments[index]
    if not segment then segment = {}; self.data.segments[index] = segment end
    segment[offset % SEGMENT + 1] = row
    indexRow(self, key, row)
    return self.size
end

function Store:Get(seq)
    if not integer(seq) or seq < 1 or seq > self.size then return nil end
    local row = rowAt(self, seq)
    if not row then return nil end
    local fields = {}
    for i, f in ipairs(self.schemas[row[1]].fields) do fields[f.name] = copyValue(row[i + 4]) end
    return {stream=self.data.stream, seq=seq, type=row[1], observedAt=row[2] or nil,
        session=row[3], actor=row[4], fields=fields}
end

function Store:Replay(consumer, after)
    after = after or 0
    if not integer(after) or after < 0 or after > self.size then return nil, "cursor" end
    local stop = self.size
    for seq = after + 1, stop do
        if seq > self.base or self.pinned[seq] then consumer(self:Get(seq)) end
    end
    return stop
end

-- Canonical row encoding and checksum, identical to tools/journal_offload.py: nil n, false f, true t,
-- number d<%.17g>;, string s<bytes>:<value>, list l<count>: followed by its values, row end "|".
-- Two remainders of the byte sequence read as a base-256 number (Lua 5.1 has no bit operators).
local P1, P2 = 2147483647, 2147483629
local function encode(value, out)
    local t = type(value)
    if value == nil then out[#out+1] = "n"
    elseif value == false then out[#out+1] = "f"
    elseif value == true then out[#out+1] = "t"
    elseif t == "number" then out[#out+1] = "d" .. string.format("%.17g", value) .. ";"
    elseif t == "string" then out[#out+1] = "s" .. #value .. ":" .. value
    else
        out[#out+1] = "l" .. #value .. ":"
        for i = 1, #value do encode(value[i], out) end
    end
end
function Store:Feed(sum, seq)
    local row = rowAt(self, seq)
    if not row then return nil end
    local out = {}
    for k = 1, 4 + #self.schemas[row[1]].fields do encode(row[k], out) end
    out[#out+1] = "|"
    local text = table.concat(out)
    local h1, h2 = sum[1], sum[2]
    for i = 1, #text do
        local b = string.byte(text, i)
        h1 = (h1 * 256 + b) % P1
        h2 = (h2 * 256 + b) % P2
    end
    sum[1], sum[2], sum[3] = h1, h2, sum[3] + #text
    return sum
end
function Store.Sum() return {0, 0, 0} end
function Store.SumText(sum) return string.format("%d:%d:%d", sum[1], sum[2], sum[3]) end

-- Remove the whole segments up to `through` after the caller verified them against the archive.
-- Everything is computed first; the stored table changes in one step.
function Store:Offload(through)
    if not integer(through) or through % SEGMENT ~= 0 or through <= self.base then return nil, "range" end
    local count = math.floor((through - self.base) / SEGMENT)
    local segments = self.data.segments
    if count >= #segments then return nil, "range" end
    local pinned, removed = {}, 0
    for _, entry in ipairs(self.data.pinned or {}) do pinned[#pinned+1] = entry end
    for index = 1, count do
        local segment = segments[index]
        if #segment ~= SEGMENT then return nil, "segment" end
        local first = self.base + (index - 1) * SEGMENT
        for i = 1, SEGMENT do
            local row = segment[i]
            if CONTEXT[row[1]] then pinned[#pinned+1] = {first + i, row}
            else removed = removed + estimate(row) end
        end
    end
    local rest = {}
    for index = count + 1, #segments do rest[#rest+1] = segments[index] end
    local data = self.data
    data.version, data.base, data.pinned, data.segments = 2, through, pinned, rest
    for _, entry in ipairs(pinned) do self.pinned[entry[1]] = entry[2] end
    self.base, self.bytes = through, self.bytes - removed
    return count * SEGMENT, #pinned
end
