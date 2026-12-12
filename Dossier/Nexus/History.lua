local _,ns=...
-- M11 (decision D2, 11.12.2026): read-only access to the local history add-on Dossier_History, written
-- by tools/journal_history.py from the private archive after a relief. It holds journal rows 1..through
-- of one stream in the packed row format of Journal/Store.lua. The provider reads them with the same
-- readers as live rows, so archived days stay in the statistics. Without the add-on (not created yet,
-- disabled, other stream) nothing changes: the provider reports such ranges as incomplete.
local H={CACHE=2,NAME="Dossier_History"}
ns.NexusHistory=H

local state -- nil: not tried, false: unavailable, table: {data,schemas,cache,order}

local function loadAddOn()
    if type(_G.DossierHistory)=="table" then return end
    local fn=(C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
    if type(fn)=="function" then pcall(fn,H.NAME) end
end

local function open()
    if state~=nil then return state end
    state=false
    loadAddOn()
    local d=_G.DossierHistory
    local S=ns.JournalStore
    local SEGMENT=S and S.SEGMENT
    if not SEGMENT or type(d)~="table" or d.version~=1 or type(d.stream)~="string"
        or type(d.through)~="number" or d.through<0 or d.through%SEGMENT~=0
        or type(d.segments)~="table" or #d.segments*SEGMENT~=d.through or type(d.catalog)~="table" then
        return state
    end
    local schemas={}
    for key,def in pairs(d.catalog) do
        if type(def)~="table" or not S.Definition(key,def.source,def.fields) then return state end
        local names={}
        for i,spec in ipairs(def.fields) do names[i]=spec:match("^([%w_]+):") end
        schemas[key]=names
    end
    state={data=d,schemas=schemas,cache={},order={}}
    return state
end

-- Rows 1..through of `stream` are available (loads the add-on on first use). Returns through or nil.
function H.through(stream)
    local s=open()
    if not s or s.data.stream~=stream then return nil end
    return s.data.through
end

local function segment(s,index)
    local rows=s.cache[index]
    if rows~=nil then return rows end
    local text=s.data.segments[index]
    rows=type(text)=="string" and ns.JournalStore.unpackRows(text) or false
    s.cache[index]=rows
    s.order[#s.order+1]=index
    if #s.order>H.CACHE then s.cache[table.remove(s.order,1)]=nil end
    return rows
end

-- Row of the history in the shape of Store:Get, or nil.
function H.Get(seq)
    local s=open()
    if not s or type(seq)~="number" or seq<1 or seq>s.data.through or seq~=math.floor(seq) then return nil end
    local SEGMENT=ns.JournalStore.SEGMENT
    local rows=segment(s,math.floor((seq-1)/SEGMENT)+1)
    local row=rows and rows[(seq-1)%SEGMENT+1]
    local names=row and s.schemas[row[1]]
    if not names then return nil end
    local fields={}
    for i,name in ipairs(names) do fields[name]=row[i+4] end
    return {stream=s.data.stream,seq=seq,type=row[1],observedAt=row[2] or nil,session=row[3],actor=row[4],fields=fields}
end

-- Releases the decoded segments (the provider keeps only its own compact records).
function H.forget()
    if state then state.cache,state.order={},{} end
end

-- Tests: forget the cached state (after changing _G.DossierHistory).
function H.reset() state=nil end
