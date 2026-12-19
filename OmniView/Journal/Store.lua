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
    local segment = store:SegmentRows(math.floor(offset / SEGMENT) + 1)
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

local function indexRow(self, key, row, packed)
    self.size = self.size + 1
    if row then
        local n = estimate(row)
        self.bytes = self.bytes + n
        -- Display only. Never feed this counter into retention, pause or removal decisions.
        if not packed then self.plainBytes = self.plainBytes + n end
    end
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

-- Packed segments (P6.8) are decoded by unpackRows, defined with the canonical encoding below.
local unpackRows

-- Segment list: tables, and from version 3 on also packed strings (never restricted values).
local function rawSegments(segments, version)
    if not plain(segments) then return nil end
    local max, count = 0, 0
    for key, value in pairs(segments) do
        if not integer(key) or key < 1 then return nil end
        if type(value) == "string" then
            if version ~= 3 or restricted(value) then return nil end
        elseif not plain(value) then return nil end
        max, count = math.max(max, key), count + 1
    end
    if max == count then return count end
end

-- Migration of the real Enhanced layout is additive. Publish a new namespace
-- only after validation. Unknown versions and invalid rows stay untouched.
function Store.Open(account, stream, progress, pause)
    if not plain(account) then return nil, "account" end
    local data = account.reloaded
    if restricted(data) then return nil, "restricted" end
    if data == nil then
        data = {version=1, stream=stream, catalog={}, segments={}}
    end
    -- version 3 (P6.8): like version 2, full older segments may be packed strings
    if not plain(data) or restricted(data.version)
        or (data.version ~= 1 and data.version ~= 2 and data.version ~= 3) then return nil, "version" end
    local header = data.version == 1 and {version=true,stream=true,catalog=true,segments=true}
        or {version=true,stream=true,catalog=true,segments=true,base=true,pinned=true}
    if not only(data, header)
        or not stringValue(data.stream, 120) or not data.stream:match("^[%w_%-]+$")
        or not plain(data.catalog) then return nil, "header" end
    local base = data.version >= 2 and data.base or 0
    if not integer(base) or base < 0 or base % SEGMENT ~= 0 then return nil, "header" end
    local self = setmetatable({data=data, schemas={}, counts={}, contextKinds={}, size=0, bytes=0,
        base=base, pinned={}, cache={}, cacheOrder={}, packedBytes=0, plainBytes=0}, Store)
    for key, definition in pairs(data.catalog) do
        local schema = compile(key, definition)
        if not schema then return nil, "catalog" end
        self.schemas[key] = schema
    end
    if data.version >= 2 then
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
    local segments = rawSegments(data.segments, data.version)
    if not segments then return nil, "segments" end
    for index = 1, segments do
        local segment = data.segments[index]
        if type(segment) == "string" then
            if index == segments then return nil, "segments" end
            self.packedBytes = self.packedBytes + #segment
            segment = self:SegmentRows(index, pause)
            if not segment then return nil, "packed" end
        end
        local count = arraySize(segment, SEGMENT)
        if not count or count == 0 or (index < segments and count ~= SEGMENT) then return nil, "segments" end
        for i = 1, count do
            local row = segment[i]
            if not checkRow(self, row, self.size) then return nil, "invalid-row" end
            indexRow(self, row[1], row, type(data.segments[index]) == "string")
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
            -- owner 19.12.2026: which field, so a report names the cause (no value, it may be private)
            return nil, "value", f.name .. ":" .. f.kind .. "=" .. type(value)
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
    local pinned, removed, plainRemoved = {}, 0, 0
    for _, entry in ipairs(self.data.pinned or {}) do pinned[#pinned+1] = entry end
    for index = 1, count do
        local segment = self:SegmentRows(index)
        if not segment or #segment ~= SEGMENT then return nil, "segment" end
        local first = self.base + (index - 1) * SEGMENT
        for i = 1, SEGMENT do
            local row = segment[i]
            if type(segments[index])=="table" then plainRemoved=plainRemoved+estimate(row) end
            if CONTEXT[row[1]] then pinned[#pinned+1] = {first + i, row}
            else removed = removed + estimate(row) end
        end
    end
    local rest = {}
    for index = count + 1, #segments do rest[#rest+1] = segments[index] end
    local data = self.data
    data.version, data.base, data.pinned, data.segments = data.version == 3 and 3 or 2, through, pinned, rest
    for _, entry in ipairs(pinned) do self.pinned[entry[1]] = entry[2] end
    self.base, self.bytes = through, self.bytes - removed
    self.plainBytes = self.plainBytes - plainRemoved
    self:ForgetCache()
    self.packedBytes = 0
    for _, segment in ipairs(rest) do if type(segment) == "string" then self.packedBytes = self.packedBytes + #segment end end
    return count * SEGMENT, #pinned
end

-- P6.8 packed segments ----------------------------------------------------------------------------
-- The client counts every distinct value of a save file against its load limit (262,143, finding
-- V1 11.12.2026). A full older segment is therefore stored as ONE string in the canonical row
-- encoding above (the bytes the archive checksum reads): one value instead of tens of thousands.
-- The rows stay in the game and are decoded on demand (a few segments are kept decoded).
local PACK_TAG = "DRP1:"
Store.PACK_TAG = PACK_TAG
Store.CACHE = 4
local byte, sub, find = string.byte, string.sub, string.find
local B_N, B_F, B_T, B_D, B_S, B_L, B_BAR = byte("n"), byte("f"), byte("t"), byte("d"), byte("s"), byte("l"), byte("|")

local function decodeValue(s, pos, depth)
    local c = byte(s, pos)
    if c == B_N then return nil, pos + 1 end
    if c == B_F then return false, pos + 1 end
    if c == B_T then return true, pos + 1 end
    if c == B_D then
        local stop = find(s, ";", pos + 1, true)
        local value = stop and tonumber(sub(s, pos + 1, stop - 1))
        if not value then error("pack") end
        return value, stop + 1
    end
    if c == B_S or c == B_L then
        local colon = find(s, ":", pos + 1, true)
        local n = colon and tonumber(sub(s, pos + 1, colon - 1))
        if not n or n < 0 or n ~= math.floor(n) then error("pack") end
        if c == B_S then
            local stop = colon + n
            if stop > #s then error("pack") end
            return sub(s, colon + 1, stop), stop + 1
        end
        if depth > 0 or n > 512 then error("pack") end
        local list, p = {}, colon + 1
        for i = 1, n do list[i], p = decodeValue(s, p, 1) end
        return list, p
    end
    error("pack")
end

-- pause (optional): called every 32 rows so a caller running in a coroutine can spread the work over frames
local function decodeAll(s, pause)
    if sub(s, 1, #PACK_TAG) ~= PACK_TAG then error("pack") end
    local rows, pos, len = {}, #PACK_TAG + 1, #s
    while pos <= len do
        if pause and #rows % 32 == 31 then pause() end
        local row, k = {}, 0
        while byte(s, pos) ~= B_BAR do
            k = k + 1
            if k > 68 or pos > len then error("pack") end
            row[k], pos = decodeValue(s, pos, 0)
        end
        pos = pos + 1
        rows[#rows + 1] = row
        if #rows > SEGMENT then error("pack") end
    end
    return rows
end

unpackRows = function(s)
    local ok, rows = pcall(decodeAll, s)
    if ok then return rows end
end
Store.unpackRows = function(s) return unpackRows(s) end
-- For callers inside a coroutine: pauses while decoding, raises an error for a damaged text.
Store.decode = function(s, pause) return decodeAll(s, pause) end

local function packRows(self, rows, pause)
    local out = {PACK_TAG}
    for i = 1, #rows do
        if pause and i % 32 == 0 then pause() end
        local row = rows[i]
        for k = 1, 4 + #self.schemas[row[1]].fields do encode(row[k], out) end
        out[#out + 1] = "|"
    end
    return table.concat(out)
end

local function same(a, b, width)
    for k = 1, width do
        local x, y = a[k], b[k]
        if type(x) == "table" and type(y) == "table" then
            if #x ~= #y then return false end
            for i = 1, #x do if x[i] ~= y[i] then return false end end
        elseif x ~= y then return false end
    end
    return true
end

-- Rows of segment `index` (decoded and cached when packed).
-- With `pause` (opening the journal inside the start coroutine, 14.12.2026) the decoding yields in between.
function Store:SegmentRows(index, pause)
    local segment = self.data.segments[index]
    if type(segment) ~= "string" then return segment end
    local rows = self.cache[index]
    if rows then return rows end
    if pause then rows = decodeAll(segment, pause) else rows = unpackRows(segment) end
    if not rows then return nil end
    self.cache[index] = rows
    local order = self.cacheOrder
    order[#order + 1] = index
    while #order > Store.CACHE do
        local old = table.remove(order, 1)
        self.cache[old] = nil
    end
    return rows
end

-- 14.12.2026: decodes the packed segment holding `seq` with `pause` (inside a caller's coroutine), so a
-- following Get does not decode 2,000 rows in one frame. Returns true when nothing (more) is to do.
function Store:Prefetch(seq, pause)
    if seq <= self.base then return true end
    local index = math.floor((seq - self.base - 1) / SEGMENT) + 1
    if type(self.data.segments[index]) ~= "string" or self.cache[index] then return true end
    return self:SegmentRows(index, pause) ~= nil
end

function Store:NeedsDecode(seq)
    if seq <= self.base then return false end
    local index = math.floor((seq - self.base - 1) / SEGMENT) + 1
    return type(self.data.segments[index]) == "string" and not self.cache[index]
end

function Store:ForgetCache()
    self.cache, self.cacheOrder = {}, {}
end

function Store:IsPacked(index)
    return type(self.data.segments[index]) == "string"
end

-- Packs the full segment `index` (never the last one). Checked before the switch: the string must
-- decode to exactly the stored rows. Returns the string length.
-- 14.12.2026 (Orgrimmar stutter): with `pause` the work runs in the caller's coroutine and yields in between;
-- a decode error then ends that coroutine (pcall cannot be yielded through in Lua 5.1). The journal may
-- change meanwhile (relief removes old segments), so the switch only happens if the segment is still there.
function Store:Pack(index, pause)
    local segments = self.data.segments
    local segment = segments[index]
    if type(segment) ~= "table" or index >= #segments or #segment ~= SEGMENT then return nil, "segment" end
    local text = packRows(self, segment, pause)
    local rows
    if pause then rows = decodeAll(text, pause) else rows = unpackRows(text) end
    if not rows or #rows ~= SEGMENT then return nil, "verify" end
    segments = self.data.segments
    if segments[index] ~= segment then return nil, "moved" end
    local replaced=0
    for i = 1, SEGMENT do
        if pause and i % 64 == 0 then pause() end
        replaced=replaced+estimate(segment[i])
        if not same(rows[i], segment[i], 4 + #self.schemas[segment[i][1]].fields) then return nil, "verify" end
    end
    local data = self.data
    if data.segments[index] ~= segment then return nil, "moved" end
    if data.version == 1 then data.base, data.pinned = 0, {} end
    data.version = 3
    data.segments[index] = text
    self.packedBytes = self.packedBytes + #text
    self.plainBytes = self.plainBytes - replaced
    return #text
end

-- Back to plain tables (rollback before installing an older version, see MIGRATION.md).
function Store:UnpackAll()
    local data, count = self.data, 0
    for index, segment in ipairs(data.segments) do
        if type(segment) == "string" then
            local rows = unpackRows(segment)
            if not rows then return nil, "packed" end
            data.segments[index] = rows
            for _,row in ipairs(rows) do self.plainBytes=self.plainBytes+estimate(row) end
            count = count + 1
        end
    end
    if data.version == 3 then
        if data.base == 0 and #data.pinned == 0 then
            data.version, data.base, data.pinned = 1, nil, nil
        else
            data.version = 2
        end
    end
    self:ForgetCache()
    self.packedBytes = 0
    return count
end
