local _,ns=...
-- R4-145 (owner 16.12.2026): OmniView records whatever the game offers, after every update and without a new
-- add-on version. Nothing is switched off by a version number. This file only looks: which functions and events
-- the recording relies on are gone or fail since the update, and which data types that touches. What the
-- reviewed client lacked already (Journal/ClientNeeds.lua, plus what failed here before the update) is no news.
-- It cannot see a function that still answers but means something else.
local E,J,R=ns.Economy,ns.ReloadedJournal,ns.Recording
local N=ns.ClientNeeds
local H={}
ns.Health=H

local function set(text,into)
    into=into or {}
    for name in (type(text)=="string" and text or ""):gmatch("%S+") do into[name]=true end
    return into
end
local function saved()
    if type(OmniViewDB)~="table" then return nil end
    local h=OmniViewDB.health
    if type(h)~="table" then h={}; OmniViewDB.health=h end
    return h
end
-- Names that did not work before the update either.
local function known()
    local h=saved()
    -- R4-167: plus what failed at run time on the reviewed client, so a fresh install does not blame the update
    return set(N.failed,set(N.missingEvents,set(N.missing,set(h and h.known))))
end
local function exists(choice)
    for name in choice:gmatch("[^|]+") do
        if ns.StateStream.resolve(name) then return true end
    end
    return false
end
-- true/false, nil when the client cannot be asked
local function eventKnown(event)
    local valid=C_EventUtils and C_EventUtils.IsEventValid
    if type(valid)~="function" then return nil end
    local ok,res=pcall(valid,event)
    if not ok then return nil end
    return res==true
end

-- Everything that does not work right now, known or not:
-- {calls={[name]=true}, events=…, queries={[name]="missing"|"error"|"refused"}, failing={[name]=true}}
local function measure()
    local out={calls={},events={},queries={},failing={}}
    for _,need in pairs(N.types) do
        for choice in need.calls:gmatch("%S+") do
            if out.calls[choice]==nil then
                out.calls[choice]=not exists(choice) or nil
                for name in choice:gmatch("[^|]+") do
                    local f=ns.StateStream.resolve(name)
                    if f and E.failing[f] and E.failing[f]>=H.FAILS then out.failing[choice]=true end
                end
            end
        end
        for event in need.events:gmatch("%S+") do
            if out.events[event]==nil then out.events[event]=eventKnown(event)==false or nil end
        end
    end
    for _,event in ipairs(ns.ClientEvents or {}) do
        if eventKnown(event)==false then out.events[event]=true end
    end
    for _,entry in ipairs(ns.ClientGetters or {}) do
        if not ns.StateStream.resolve(entry[1]) then out.queries[entry[1]]="missing" end
    end
    local lists=ns.StateStream.outcomes()
    for _,name in ipairs(lists.error) do out.queries[name]="error" end
    for _,name in ipairs(lists.halted) do out.queries[name]="refused" end
    return out
end
H.measure=measure
H.FAILS=3   -- errors in a row without an answer in between

local function sorted(map)
    local out={}
    for name in pairs(map) do out[#out+1]=name end
    table.sort(out)
    return out
end

-- The result for the Recording page: {update=bool, count=n, types={[kind]={lost=bool, calls={}, events={},
-- failing={}, errors={}, queries={}}}}. lost: nothing leads to this type any more.
local cache,cacheAt
function H.report(fresh)
    local now=E.read(GetTime) or 0
    if cache and not fresh and now-cacheAt<5 and now>=cacheAt then return cache end
    local out={update=J.unreviewedBuild==true,build=J.detectedBuild,count=0,types={}}
    local seen={}
    local function note(kind,list,name)
        local t=out.types[kind]
        if not t then t={calls={},events={},failing={},errors={},queries={}}; out.types[kind]=t end
        t[list][#t[list]+1]=name
        if not seen[name] then seen[name]=true; out.count=out.count+1 end
    end
    if out.update then
        local m,old=measure(),known()
        for kind,need in pairs(N.types) do
            local all,gone=0,0
            for event in need.events:gmatch("%S+") do
                all=all+1
                if m.events[event] then
                    gone=gone+1
                    if not old[event] then note(kind,"events",event) end
                end
            end
            for choice in need.calls:gmatch("%S+") do
                if not old[choice] then
                    if m.calls[choice] then note(kind,"calls",choice) elseif m.failing[choice] then note(kind,"failing",choice) end
                end
            end
            local t=out.types[kind]
            if t then t.lost=all>0 and all==gone; table.sort(t.calls); table.sort(t.events); table.sort(t.failing) end
        end
        for _,name in ipairs(sorted(m.queries)) do
            if not old[name] then note(ns.Catalog.kind(ns.StateStream.rowType(name)),"queries",name) end
        end
        if not exists("C_EventUtils.IsEventValid") then
            note("event.raw","calls","C_EventUtils.IsEventValid"); note("event.block","calls","C_EventUtils.IsEventValid")
        end
        for _,event in ipairs(sorted(m.events)) do
            if not old[event] then
                local kind=ns.EventStream.familyOf(event)
                if kind then note(ns.Catalog.kind(kind),"events",event)
                else note("event.raw","events",event); note("event.block","events",event) end
            end
        end
    end
    -- an error inside the add-on's own handlers counts on every client: rows may be missing
    for key,n in pairs(J.errorDetails or {}) do
        local event,_,text=key:match("^(.-)|(.-)|(.*)$")
        local file=text and text:match("([%w]+%.lua)")
        for kind in (file and N.files[file] or ""):gmatch("%S+") do
            local need=N.types[kind]
            if need and (" "..need.events.." "):find(" "..event.." ",1,true) then note(kind,"errors",event.." ("..n.."x)") end
        end
    end
    cache,cacheAt=out,now
    return out
end
function H.problem(kind) return H.report().types[kind] end

-- What did not work on a reviewed client is remembered, so a later update is not blamed for it.
function H.remember()
    local h=saved()
    if not h or J.unreviewedBuild or not J.active then return end
    local m,all=measure(),set(h.known)
    for _,part in ipairs({m.calls,m.events,m.queries,m.failing}) do for name in pairs(part) do all[name]=true end end
    -- what answered in this session works after all
    for name in pairs(all) do if ns.StateStream.answered(name) then all[name]=nil end end
    local shipped=set(N.failed,set(N.missingEvents,set(N.missing)))
    for name in pairs(shipped) do all[name]=nil end
    h.build,h.known=J.detectedBuild,table.concat(sorted(all)," ")
end
E.on("PLAYER_LOGOUT",function() pcall(H.remember) end)

-- One line per new client build: that recording goes on, and after the first full pass how much is affected.
function H.tell()
    local h=saved()
    if not h or not J.unreviewedBuild or not (DEFAULT_CHAT_FRAME and ns.Locale) or h.told==J.detectedBuild then return end
    h.told=J.detectedBuild
    local n=H.report(true).count
    DEFAULT_CHAT_FRAME:AddMessage("|cffffcc55OmniView|r "..ns.Locale.get(n>0 and "HEALTH_TOLD" or "HEALTH_TOLD_OK",n))
    if ns.Diag then ns.Diag.info("health","build %s: %d function(s) or event(s) no longer work",tostring(J.detectedBuild),n) end
end
H.TELL_AFTER=240
E.on("OMNIVIEW_SESSION_STARTED",function()
    cache=nil
    if J.unreviewedBuild and C_Timer and C_Timer.After then C_Timer.After(H.TELL_AFTER,function() pcall(H.tell) end) end
end)
