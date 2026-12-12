local _,ns=...
-- P6.6 Storage forecast from the player's own volume statistics (JournalStats). Everything here is a
-- preliminary estimate: it adapts with every played day and falls back to measured defaults while
-- there is little data. Warning stages and their thresholds are adjustable in DossierDB.storage.
local F={VERSION=1}
ns.Forecast=F

F.HORIZONS={7,30,90,182,365,730,1825}
-- Defaults from the measurement of 11.12.2026 (one account, mostly test play; not representative).
F.DEFAULT_BYTES_PER_HOUR=1750000
F.DEFAULT_HOURS_PER_DAY=2
-- Sizes of the saved data at which loading may slow down noticeably; preliminary until V1.
F.STAGES={{id="ok",bytes=0},{id="notice",bytes=20*1048576},{id="warning",bytes=50*1048576},{id="critical",bytes=100*1048576}}

function F.settings()
    DossierDB=DossierDB or {}
    local s=DossierDB.storage
    if type(s)~="table" or s.version~=F.VERSION then
        s={version=F.VERSION,hours="auto"}
        DossierDB.storage=s
    end
    return s
end
function F.stages()
    local s=F.settings()
    if type(s.thresholds)=="table" then
        local out={{id="ok",bytes=0}}
        for i,id in ipairs({"notice","warning","critical"}) do
            out[#out+1]={id=id,bytes=tonumber(s.thresholds[id]) or F.STAGES[i+1].bytes}
        end
        return out
    end
    return F.STAGES
end
function F.stage(bytes)
    local current=F.stages()[1]
    for _,st in ipairs(F.stages()) do if bytes>=st.bytes then current=st end end
    return current.id
end

local function dayNumber(key)
    local y,m,d=key:match("^(%d+)%-(%d+)%-(%d+)$")
    if not y then return nil end
    y,m,d=tonumber(y),tonumber(m),tonumber(d)
    -- days since 1970-01-01 (civil calendar)
    if m<=2 then y=y-1 end
    local era=math.floor(y/400)
    local yoe=y-era*400
    local mp=(m+9)%12
    local doy=math.floor((153*mp+2)/5)+d-1
    local doe=yoe*365+math.floor(yoe/4)-math.floor(yoe/100)+doy
    return era*146097+doe-719468
end
F.dayNumber=dayNumber

-- Bytes of the journal that are still in the game (archived rows have left it).
function F.current()
    local St=ns.JournalStats
    local _,recorded=St.total()
    local J=ns.ReloadedJournal
    local store=J and J.store
    if store and store.size>0 and store.base>0 then
        local live=store.size-store.base
        for _ in pairs(store.pinned or {}) do live=live+1 end
        recorded=math.floor(recorded*math.min(live/store.size,1)+0.5)
    end
    return recorded
end

-- Personal growth model. Returns {bytesPerHour, hoursPerDay, bytesPerDay, days, hours, quality}
-- quality: "default" (too little data, defaults used), "few" (some data), "good".
function F.model(now)
    local St=ns.JournalStats
    local days=St.days()
    local _,bytes=St.total()
    local seconds=St.played()
    local hours=seconds/3600
    local quality="good"
    local perHour
    if hours>=0.5 and bytes>0 then perHour=bytes/hours else perHour=F.DEFAULT_BYTES_PER_HOUR; quality="default" end
    local span=1
    if #days>0 then
        local first=dayNumber(days[1])
        local today=dayNumber(St.day(now or time()))
        if first and today then span=math.max(today-first+1,1) end
    end
    local perDay
    local s=F.settings()
    if tonumber(s.hours) then perDay=tonumber(s.hours)
    elseif hours>0 and #days>0 then perDay=hours/span
    else perDay=F.DEFAULT_HOURS_PER_DAY; quality="default" end
    if quality=="good" and (#days<3 or hours<2) then quality="few" end
    return {bytesPerHour=perHour,hoursPerDay=perDay,bytesPerDay=perHour*perDay,days=#days,span=span,hours=hours,quality=quality}
end

-- Forecast for every horizon: {days, bytes, stage}; plus days until the next stage.
function F.forecast(now)
    local m=F.model(now)
    local current=F.current()
    local out={current=current,stage=F.stage(current),model=m,rows={}}
    for _,days in ipairs(F.HORIZONS) do
        local b=current+m.bytesPerDay*days
        out.rows[#out.rows+1]={days=days,bytes=b,stage=F.stage(b)}
    end
    for _,st in ipairs(F.stages()) do
        if st.bytes>current then
            out.next=st.id
            out.nextDays=m.bytesPerDay>0 and math.ceil((st.bytes-current)/m.bytesPerDay) or nil
            break
        end
    end
    return out
end

-- Merge versions of each recorded data type over the last 30 days.
function F.volumeByType(now)
    local St=ns.JournalStats
    local by=St.byKind(St.day((now or time())-29*86400))
    local merged,list={},{}
    for key,t in pairs(by) do
        local kind=ns.Catalog.kind(key) or key
        local e=merged[kind]
        if not e then e={kind=kind,rows=0,bytes=0}; merged[kind]=e; list[#list+1]=e end
        e.rows=e.rows+t[1]; e.bytes=e.bytes+t[2]
    end
    return list
end

-- Largest types of the last 30 days, for the recommendation.
function F.largest(limit,now)
    local list=F.volumeByType(now)
    table.sort(list,function(a,b)
        if a.bytes==b.bytes then return a.kind<b.kind end
        return a.bytes>b.bytes
    end)
    local out={}
    for i=1,math.min(limit or 6,#list) do out[i]=list[i] end
    return out
end

-- P6.9 Retention: how much stays in the game file once the Companion has archived it. Only archived
-- data ever leaves the game (decision of the owner, 11.12.2026): the Companion reads this setting and
-- names only verified archive segments in its receipt; Journal/Offload.lua checks every checksum.
F.RETENTION={{mode="default"},{mode="days",days=30},{mode="days",days=90},{mode="days",days=180},
    {mode="days",days=365},{mode="events",events=50000},{mode="events",events=200000}}
-- tools/journal_offload.py KEEP; 50,000 since 11.12.2026: about 1.75 distinct values per event keep the
-- file well below the load limit of 262,143 (PERFORMANCE.md, P6.3).
F.DEFAULT_KEEP=50000
function F.retention()
    local r=type(DossierDB)=="table" and DossierDB.retention
    if type(r)=="table" and (r.mode=="days" or r.mode=="events") then return r end
    return {mode="default"}
end
local function same(a,b) return a.mode==b.mode and a.days==b.days and a.events==b.events end
function F.cycleRetention()
    local current=F.retention()
    local idx=1
    for i,r in ipairs(F.RETENTION) do if same(r,current) then idx=i end end
    local nextR=F.RETENTION[idx%#F.RETENTION+1]
    DossierDB=DossierDB or {}
    DossierDB.retention=nextR.mode~="default" and {mode=nextR.mode,days=nextR.days,events=nextR.events} or nil
    return F.retention()
end
-- Size the game file settles at with regular archiving under the current rule (bytes).
function F.steady(model)
    local St=ns.JournalStats
    local rows,bytes=St.total()
    local perEvent=rows>0 and bytes/rows or 230
    local r=F.retention()
    if r.mode=="days" then return model.bytesPerDay*r.days end
    return (r.mode=="events" and r.events or F.DEFAULT_KEEP)*perEvent
end
-- What the archive has taken over so far (from the store and the Companion's receipt).
function F.archived()
    local J=ns.ReloadedJournal
    local store=J and J.store
    local receipt=type(ns.ArchiveReceipt)=="table" and ns.ArchiveReceipt or nil
    return {removed=store and store.base or 0,pending=receipt and receipt.through and store and math.max(receipt.through-store.base,0) or 0,
        archive=receipt and type(receipt.archive)=="string" and receipt.archive:sub(1,8) or nil}
end
