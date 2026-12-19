local _,ns=...
-- P6.8 Packing of older journal segments (see Store.lua). Runs in small steps after login, never in
-- combat, one segment per step; at logout at most a few due segments are packed so the save file
-- already contains them. The newest RECENT segments stay plain (fast access, the last one grows).
-- "/omniview pack off" unpacks everything (rollback before installing an older version).
local P={RECENT=2,STEP=0.5,COMBAT_WAIT=5,LOGOUT_MAX=3,FRAME_MS=2,START_WAIT=90}
ns.JournalPacking=P

local function settings()
    if type(OmniViewDB)~="table" then return nil end
    if type(OmniViewDB.storage)~="table" then OmniViewDB.storage={} end
    return OmniViewDB.storage
end

function P.enabled()
    local s=settings()
    return not (s and s.pack==false)
end

-- R4-171 step 32.4: may segments be compressed (DRP2)? Only when this client can, and never when a Companion that does
-- not read the form works with this file: Companion 82 and newer say so in their receipt. Without any receipt no
-- Companion has handled this file yet.
function P.zips()
    local codec=ns.WorkspaceHistoryCodec
    if not (codec and codec.canDeflate and codec.canDeflate()) then return false end
    local reads=ns.CompanionReads
    if type(reads)=="table" and type(reads.packs)=="number" then return reads.packs>=2 end
    return ns.ArchiveReceipt==nil and ns.StorageReceipt==nil
end

-- Indexes of full segments that may be packed, or compressed.
function P.due(store)
    local list,segments={},store.data.segments
    local zips=P.zips() and not P.zipFailed
    for i=1,#segments-P.RECENT do
        local segment=segments[i]
        if type(segment)=="table" and #segment==store.SEGMENT
            or zips and type(segment)=="string" and segment:sub(1,#store.PACK_TAG)==store.PACK_TAG then list[#list+1]=i end
    end
    return list
end

-- Packs up to `max` due segments; returns how many were packed. `pause` spreads the work (see Store:Pack).
function P.step(store,max,pause)
    local n=0
    for _,index in ipairs(P.due(store)) do
        if n>=max then break end
        local done,why
        if type(store.data.segments[index])=="string" then
            done,why=store:Zip(index,pause)
            if why=="codec" then P.zipFailed=true end      -- this session only; the segment stays as it is
        else done=store:Pack(index,pause,P.zips() and not P.zipFailed) end
        if done then n=n+1 else break end
    end
    P.packed=(P.packed or 0)+n
    if n>0 and ns.Diag then ns.Diag.info("pack","packed %d segment(s), %d packed bytes",n,store.packedBytes or 0) end
    return n
end

local function journal()
    local J=ns.ReloadedJournal
    return J and J.status=="ready" and J.store or nil,J
end

-- 14.12.2026 (real session in Orgrimmar): one segment (2,000 rows plus the check) took a whole frame, every
-- half second after login. Now one segment is packed over many frames, at most FRAME_MS per frame, and
-- packing begins only START_WAIT seconds after login, when loading and the first index are done.
local function clock() return debugprofilestop() end
local function hasClock() return type(debugprofilestop)=="function" end
local worker,deadline
local runner
local function pause()
    if deadline and clock()>=deadline then coroutine.yield() end
end
-- Runs one segment through the coroutine; done(n) is called with the packed count when it finishes.
local function spread(store,done)
    if not (hasClock() and CreateFrame) then done(P.step(store,1)); return end
    worker=coroutine.create(function() return P.step(store,1,pause) end)
    runner=runner or CreateFrame("Frame")
    runner:SetScript("OnUpdate",function(self)
        local J=ns.ReloadedJournal
        if not worker or (J and J.loggingOut) then self:SetScript("OnUpdate",nil); worker=nil; return end
        if type(InCombatLockdown)=="function" and InCombatLockdown() then return end
        deadline=clock()+P.FRAME_MS
        local ok,n=coroutine.resume(worker)
        if coroutine.status(worker)=="dead" then
            worker=nil
            self:SetScript("OnUpdate",nil)
            done(ok and n or 0)
        end
    end)
end
P.spread=spread

local scheduled
local tick
local function after(n)
    local store=journal()
    if not store then return end
    if n>0 and #P.due(store)>0 then
        scheduled=true; C_Timer.After(P.STEP,tick)
    elseif P.packed and P.packed>0 and ns.StorageGuard and ns.StorageGuard.scan then
        P.packed=0
        pcall(ns.StorageGuard.scan)
    end
end
tick=function()
    scheduled=nil
    local store,J=journal()
    if not store or (J and J.loggingOut) or not P.enabled() then return end
    if type(InCombatLockdown)=="function" and InCombatLockdown() then
        scheduled=true; C_Timer.After(P.COMBAT_WAIT,tick); return
    end
    if hasClock() and CreateFrame then scheduled=true; spread(store,function(n) scheduled=nil; after(n) end); return end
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
    local J=ns.ReloadedJournal
    local wait=P.STEP
    if J and J.startedAt and type(GetTime)=="function" and GetTime()-J.startedAt<P.START_WAIT then
        wait=P.START_WAIT-(GetTime()-J.startedAt)
    end
    C_Timer.After(wait,tick)
end

function P.logout(store)
    if store and P.enabled() then pcall(P.step,store,P.LOGOUT_MAX) end
end

-- "/omniview pack on|off" (R4-13: answer in the player's language)
local function de()
    if ns.Locale and ns.Locale.lang then return ns.Locale.lang()=="de" end
    return type(GetLocale)=="function" and GetLocale()=="deDE"
end
function P.command(on)
    local s=settings()
    if not s then return de() and "OmniView: Journal noch nicht bereit." or "OmniView: journal not ready." end
    local store=journal()
    if on then
        s.pack=nil
        P.schedule()
        return de() and "OmniView: Ältere Journalabschnitte werden gepackt gespeichert (weniger Werte in der Speicherdatei)."
            or "OmniView: older journal segments are stored packed (fewer save-file values)."
    end
    s.pack=false
    local count=store and store:UnpackAll() or 0
    if de() then return "OmniView: Packen aus, "..tostring(count or 0).." Abschnitte entpackt. Vor dem Installieren einer älteren Version /reload." end
    return "OmniView: packing off, "..tostring(count or 0).." segments unpacked. Reload before installing an older version."
end
