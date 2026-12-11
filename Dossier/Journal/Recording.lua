local _,ns=...
-- P6.4 Recording filter: which data set types are written from now on. Settings live in
-- DossierDB.recording; existing history is never touched. Technically necessary types always stay
-- on. A type whose prerequisite is off is off as well (shown in the tree, never hidden). Every
-- change, and the state at each session start, is journaled as journal.recording, so an export can
-- tell "not recorded" from "did not happen".
local R={VERSION=1}
ns.Recording=R
local K=ns.Catalog
local J=ns.ReloadedJournal

assert(J:RegisterType("journal.recording@1","dossier.core",{"all:bool","off:texts","reason:text"}))

local function settings()
    if type(DossierDB)~="table" then return {version=R.VERSION,all=true,off={}} end
    local s=DossierDB.recording
    if type(s)~="table" or s.version~=R.VERSION then
        s={version=R.VERSION,all=true,off={}}
        DossierDB.recording=s
    end
    if type(s.off)~="table" then s.off={} end
    return s
end
R.settings=settings

local base={}
local function kindOf(key)
    local b=base[key]
    if not b then b=K.kind(key) or key; base[key]=b end
    return b
end

-- Own switch of a type (true = on), without prerequisites.
function R.own(kind)
    local t=K.types[kind]
    if t and t.essential then return true end
    local s=settings()
    return s.all~=false and not s.off[kind]
end

-- Effective state: own switch and every prerequisite on. Returns on, reason ("essential", "off",
-- "global-off", "requires:<kind>").
function R.state(kind,seen)
    local t=K.types[kind]
    if t and t.essential then return true,"essential" end
    -- P6.3 storage guard: near the file limit only the compact profile (1) or nothing optional (0)
    local g=R.guard
    if g and t and (g==0 or (t.level or 3)>g) then return false,"storage-guard" end
    local s=settings()
    if s.all==false then return false,"global-off" end
    if s.off[kind] then return false,"off" end
    seen=seen or {}
    if seen[kind] then return true end
    seen[kind]=true
    for _,need in ipairs(K.requires[kind] or {}) do
        if not R.state(need,seen) then return false,"requires:"..need end
    end
    return true
end

-- Hot path for Runtime:Emit; unknown types (tests, future) are recorded.
function R.enabled(key)
    local s=settings()
    if s.all~=false and next(s.off)==nil and not R.guard then return true end
    local kind=kindOf(key)
    if not K.types[kind] then return true end
    return (R.state(kind))
end
function R.filtering()
    local s=settings()
    return R.guard~=nil or s.all==false or next(s.off)~=nil
end

-- All types below a category (recursively).
function R.typesOf(category,out)
    out=out or {}
    local c=K.categories[category]
    if not c then return out end
    for _,kind in ipairs(c.types) do out[#out+1]=kind end
    for _,child in ipairs(c.children) do R.typesOf(child,out) end
    return out
end

-- "on", "some" or "off" for a category, by effective state of its switchable types; "locked" if it
-- holds only technically necessary types.
function R.categoryState(category)
    local on,total=0,0
    for _,kind in ipairs(R.typesOf(category)) do
        if not K.types[kind].essential then
            total=total+1
            if R.state(kind) then on=on+1 end
        end
    end
    if total==0 then return "locked" end
    if on==total then return "on" end
    if on==0 then return "off" end
    return "some"
end

local function journal(reason)
    if not J.active or J.loggingOut then return end
    local s=settings()
    local off={}
    for kind in pairs(s.off) do off[#off+1]=kind end
    table.sort(off)
    J:Emit("journal.recording@1",{all=s.all~=false,off=off,reason=reason},time())
end
-- Written at once, so an export shows the switch before the first row it affects (ingame test
-- 11.12.2026: a delayed line came after a kill that was recorded under the new setting).
local function changed()
    journal("changed")
    if ns.Diag then
        local s=R.settings()
        local off=0
        for _ in pairs(s.off or {}) do off=off+1 end
        ns.Diag.info("recording","changed: all=%s, %d type(s) off",tostring(s.all~=false),off)
    end
end

-- Switch types on or off. Returns the types that are now off only because of this change
-- (dependents), for the confirmation shown in the tree.
function R.set(kinds,on)
    local s=settings()
    local before={}
    for kind in pairs(K.types) do before[kind]=(R.state(kind)) end
    for _,kind in ipairs(kinds) do
        local t=K.types[kind]
        if t and not t.essential then s.off[kind]=(not on) or nil end
    end
    if on and s.all==false then s.all=true end
    local dependents={}
    local direct={}
    for _,kind in ipairs(kinds) do direct[kind]=true end
    for kind in pairs(K.types) do
        if before[kind] and not R.state(kind) and not direct[kind] then dependents[#dependents+1]=kind end
    end
    table.sort(dependents)
    changed()
    return dependents
end
function R.setCategory(category,on) return R.set(R.typesOf(category),on) end
function R.setAll(on)
    local s=settings()
    s.all=on and true or false
    if on then s.off={} end
    changed()
end
-- Types that would switch off with `kind` (prerequisite chains), for tooltips.
function R.dependentsOf(kind)
    local out={}
    for other,needs in pairs(K.requires) do
        for _,n in ipairs(needs) do if n==kind then out[#out+1]=other end end
    end
    table.sort(out)
    return out
end

-- P6.3 Storage guard level (nil, 1 compact only, 0 essential only), set by ns.StorageGuard; each
-- change is journaled with its stage as reason, so exports name the gap.
function R.setGuard(level,stage)
    if R.guard==level then return end
    R.guard=level
    journal(level and "storage-guard:"..tostring(stage) or "storage-guard:off")
end

-- State at each session start, so every session states its coverage.
if ns.Economy and ns.Economy.on then
    ns.Economy.on("DOSSIER_SESSION_STARTED",function() journal("session") end)
end
R.journal=journal
