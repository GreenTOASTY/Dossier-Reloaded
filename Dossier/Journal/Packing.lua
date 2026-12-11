local _,ns=...
-- P6.8 Packing of older journal segments (see Store.lua). Runs in small steps after login, never in
-- combat, one segment per step; at logout at most a few due segments are packed so the save file
-- already contains them. The newest RECENT segments stay plain (fast access, the last one grows).
-- "/dossier pack off" unpacks everything (rollback before installing an older version).
local P={RECENT=2,STEP=0.5,COMBAT_WAIT=5,LOGOUT_MAX=3}
ns.JournalPacking=P

local function settings()
    if type(DossierDB)~="table" then return nil end
    if type(DossierDB.storage)~="table" then DossierDB.storage={} end
    return DossierDB.storage
end

function P.enabled()
    local s=settings()
    return not (s and s.pack==false)
end

-- Indexes of plain full segments that may be packed.
function P.due(store)
    local list,segments={},store.data.segments
    for i=1,#segments-P.RECENT do
        local segment=segments[i]
        if type(segment)=="table" and #segment==store.SEGMENT then list[#list+1]=i end
    end
    return list
end

-- Packs up to `max` due segments; returns how many were packed.
function P.step(store,max)
    local n=0
    for _,index in ipairs(P.due(store)) do
        if n>=max then break end
        if store:Pack(index) then n=n+1 else break end
    end
    P.packed=(P.packed or 0)+n
    if n>0 and ns.Diag then ns.Diag.info("pack","packed %d segment(s), %d packed bytes",n,store.packedBytes or 0) end
    return n
end

local function journal()
    local J=ns.ReloadedJournal
    return J and J.status=="ready" and J.store or nil,J
end

local scheduled
local function tick()
    scheduled=nil
    local store,J=journal()
    if not store or (J and J.loggingOut) or not P.enabled() then return end
    if type(InCombatLockdown)=="function" and InCombatLockdown() then
        scheduled=true; C_Timer.After(P.COMBAT_WAIT,tick); return
    end
    if P.step(store,1)>0 and #P.due(store)>0 then
        scheduled=true; C_Timer.After(P.STEP,tick)
    elseif P.packed and P.packed>0 and ns.StorageGuard and ns.StorageGuard.scan then
        -- the count of distinct values dropped: count anew for the storage page and the warnings
        P.packed=0
        pcall(ns.StorageGuard.scan)
    end
end

-- Called when the journal is ready and whenever more history may be due (new segment).
function P.schedule()
    local store=journal()
    if not store then return end
    if not P.enabled() then
        if store.packedBytes and store.packedBytes>0 then store:UnpackAll() end
        return
    end
    if scheduled or #P.due(store)==0 then return end
    if not (C_Timer and C_Timer.After) then P.step(store,math.huge); return end
    scheduled=true
    C_Timer.After(P.STEP,tick)
end

function P.logout(store)
    if store and P.enabled() then pcall(P.step,store,P.LOGOUT_MAX) end
end

-- "/dossier pack on|off"
function P.command(on)
    local s=settings()
    if not s then return "Dossier: journal not ready." end
    local store=journal()
    if on then
        s.pack=nil
        P.schedule()
        return "Dossier: older journal segments are stored packed (fewer save-file values)."
    end
    s.pack=false
    local count=store and store:UnpackAll() or 0
    return "Dossier: packing off, "..tostring(count or 0).." segments unpacked. Reload before installing an older version."
end
