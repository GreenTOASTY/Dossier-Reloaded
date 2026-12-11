local _,ns=...
-- Nexus M2 - Data provider. Turns journal rows into semantic sources the query engine reads:
-- kills, money, experience, zones, movement and active time. The journal stays the only truth;
-- the indexes here live in memory only and are rebuilt from it (lazily, a batch per frame).
-- Coverage: every answer says how far back the data reaches and whether older rows were archived
-- out of the game file ("archived") or the type is not recorded ("off"). Missing data is never 0.
local P={BATCH=400,IDLE=300,DEDUPE=60}
ns.NexusProvider=P

local function num(v) if type(v)=="number" and v==v and v~=math.huge and v~=-math.huge then return v end end

-- Source definitions. fields: name -> {type, unit}. types lists the journal kinds a source reads,
-- for coverage (recording state) only.
P.sources={
    kills={types={"combat.kill@1"},label={"Kills","Kills"},unit="count",
        fields={npc={"int"},name={"text"},map={"int"},x={"number"},y={"number"},killer={"text"},signal={"text"},actor={"int"}}},
    money={types={"economy.delta@1"},label={"Goldänderungen","Money changes"},unit="count",
        fields={amount={"int","copper"},income={"int","copper"},expense={"int","copper"},trigger={"text"},cause={"text"},actor={"int"}}},
    xp={types={"player.xp@1"},label={"Erfahrung","Experience"},unit="count",
        fields={amount={"int","xp"},level={"int"},actor={"int"}}},
    zones={types={"world.zone@1"},label={"Gebietswechsel","Zone changes"},unit="count",
        fields={map={"int"},zone={"text"},subzone={"text"},instance={"text"},actor={"int"}}},
    movement={types={"movement.block@1","movement.block@2"},label={"Bewegung","Movement"},unit="count",
        fields={map={"int"},samples={"int"},actor={"int"}}},
    activity={types={},label={"Aktive Spielzeit","Active play time"},unit="seconds",fields={}},
}

local function fresh()
    local s={upto=0,first=nil,last=nil,version=0,records={},seen={},npcNames={},sessions={},spans={},
        xp={},interactions={},building=false,ready=false}
    for id in pairs(P.sources) do s.records[id]={} end
    return s
end
P.state=fresh()

local function store()
    local J=ns.ReloadedJournal
    return J and J.store
end

local function push(id,rec)
    rec.actor=P.state.actor
    local list=P.state.records[id]
    list[#list+1]=rec
end

-- Active time: consecutive journal rows of a session no further apart than IDLE seconds form one
-- span. Longer silences (AFK, loading, closed game) do not count.
local function activity(at,session)
    local s=P.state
    local spans=s.spans
    local last=spans[#spans]
    local actor=s.actor
    if last and last.session==session and last.actor==actor and at>=last.stop and at-last.stop<=P.IDLE then
        last.stop=at
    elseif not last or at>last.stop or last.session~=session or last.actor~=actor then
        spans[#spans+1]={start=at,stop=at,session=session,actor=actor}
    end
end

local function unitName(st,ref)
    if type(ref)~="number" or not st then return nil end
    local ok,row=pcall(st.Get,st,ref)
    if ok and row and row.fields then return row.fields.name end
end

local readers={}
readers["combat.kill@1"]=function(seq,f,at,st)
    local s=P.state
    local guid=f.guid
    if guid then
        local prev=s.seen[guid]
        if prev and at-prev<=P.DEDUPE then return end
        s.seen[guid]=at
    end
    local name=f.name
    if f.npc then
        name=name or s.npcNames[f.npc]
        if not name then
            name=unitName(st,f.unit)
            if name then s.npcNames[f.npc]=name end
        end
    end
    push("kills",{t=at,seq=seq,npc=f.npc,name=name,map=f.map,x=num(f.x),y=num(f.y),killer=f.killer,signal=f.signal})
end
-- The cause of a money change is the open interaction it happened in (merchant, mail, ...): the
-- trigger is only the client signal. Without an interaction the cause is "other" (quests, ...).
P.CAUSES={"merchant","auction","mail","trade","trainer","taxi","loot"}
local CAUSE_RANK={}
for i,c in ipairs(P.CAUSES) do CAUSE_RANK[c]=i end
readers["economy.interaction@1"]=function(seq,f)
    if f.state=="open" and type(f.kind)=="string" then P.state.interactions[seq]=f.kind end
end
readers["economy.delta@1"]=function(seq,f,at)
    local d=num(f.delta)
    if not d then return end
    local cause,best
    if type(f.contexts)=="table" then
        for _,ref in ipairs(f.contexts) do
            local kind=P.state.interactions[ref]
            local rank=kind and (CAUSE_RANK[kind] or #P.CAUSES+1)
            if rank and (not best or rank<best) then cause,best=kind,rank end
        end
    end
    push("money",{t=at,seq=seq,amount=d,income=d>0 and d or 0,expense=d<0 and -d or 0,trigger=f.trigger,cause=cause or "other"})
end
readers["player.xp@1"]=function(seq,f,at)
    local s=P.state
    local level,xp,max=num(f.level),num(f.xp),num(f.max)
    -- per character: snapshots of two characters must not be compared
    local who=s.actor or 0
    local prev=s.xp[who]
    if level and xp then s.xp[who]={level=level,xp=xp,max=max} end
    if not (prev and level and xp) then return end
    local gain
    if level==prev.level then
        if xp>prev.xp then gain=xp-prev.xp end
    elseif level==prev.level+1 and prev.max then
        gain=math.max(prev.max-prev.xp,0)+xp
    end
    if gain and gain>0 then push("xp",{t=at,seq=seq,amount=gain,level=level}) end
end
readers["world.zone@1"]=function(seq,f,at)
    push("zones",{t=at,seq=seq,map=f.map,zone=f.zone,subzone=f.subzone,instance=f.instanceType})
end
local function block(seq,f,at)
    push("movement",{t=at,seq=seq,map=f.map,samples=f.samples or 0,data=nil})
end
readers["movement.block@1"]=block
readers["movement.block@2"]=block
readers["session.started@1"]=function(seq,f,at)
    P.state.sessions[#P.state.sessions+1]={seq=seq,start=at}
end

local function index(seq,kind,fields,at,session,st,actor)
    local s=P.state
    s.actor=actor
    if seq<=s.upto then return end
    s.upto=seq
    if type(at)~="number" then return end
    if not s.first or at<s.first then s.first=at end
    if not s.last or at>s.last then s.last=at end
    if session and kind~="session.ended@1" then activity(at,session) end
    local reader=readers[kind]
    if reader then reader(seq,fields or {},at,st) end
    s.version=s.version+1
end

-- Live rows from Runtime:Emit. Ignored until the first build ran (it then catches up).
function P.add(seq,kind,fields,at,session,actor)
    local s=P.state
    if not s.ready or seq~=s.upto+1 then return end
    index(seq,kind,fields,at,session,store(),actor)
end

-- Build or continue the index. Lazy: the first query or the Nexus window starts it.
-- With C_Timer a batch per frame, else synchronously (tests, logout).
function P.ensure()
    local s=P.state
    local st=store()
    if not st then return false end
    if s.stream~=st.data.stream then P.state=fresh(); s=P.state; s.stream=st.data.stream end
    if s.ready and s.upto>=st.size then return true end
    if s.building then return false end
    s.building=true
    if s.upto<st.base then s.upto=st.base; s.archived=st.base>0 end
    local timer=C_Timer and C_Timer.After
    local function step()
        local cur=store()
        if cur~=st or P.state~=s then return end
        local stop=math.min(st.size,s.upto+P.BATCH)
        for seq=s.upto+1,stop do
            local row=st:Get(seq)
            if row then index(seq,row.type,row.fields,row.observedAt,row.session,st,row.actor) else s.upto=seq end
        end
        if s.upto<st.size then
            if timer then timer(0,step) else step() end
        else
            s.building=false; s.ready=true
        end
    end
    step()
    return s.ready
end

function P.reset() P.state=fresh() end

-- Coverage of a source for [from,to]: status ok | partial | archived | off | empty | indexing
function P.coverage(id,from,to)
    local s=P.state
    local src=P.sources[id]
    if not src then return {status="unknown"} end
    local out={first=s.first,last=s.last}
    if not s.ready then out.status="indexing"; return out end
    local off=#src.types>0
    local R=ns.Recording
    for _,kind in ipairs(src.types) do
        if not R or R.enabled(kind) then off=false end
    end
    local st=store()
    local archived=(st and st.base or 0)>0 or s.archived
    if s.first and from and from<s.first and archived then
        out.status=(to and to<s.first) and "archived" or "partial"
    elseif #s.records[id]==0 and id~="activity" then
        out.status=off and "off" or "empty"
    else
        out.status=off and "partial" or "ok"
    end
    out.archived=archived or nil
    return out
end

function P.records(id) return P.state.records[id] end

-- Active seconds inside [from,to] (both epoch seconds, inclusive), optionally of one character.
function P.activeSeconds(from,to,actor)
    local total=0
    for _,sp in ipairs(P.state.spans) do
        local a,b=math.max(sp.start,from or sp.start),math.min(sp.stop,to or sp.stop)
        if b>a and (actor==nil or sp.actor==actor) then total=total+(b-a) end
    end
    return total
end

function P.sessionStart()
    local list=P.state.sessions
    local last=list[#list]
    return last and last.start
end

-- Movement samples of one block row as map points {t,x,y} (map coordinates 0..1), decoded on demand.
function P.points(rec,out)
    out=out or {}
    local st=store()
    local row=st and st:Get(rec.seq)
    local data=row and row.fields and row.fields.data
    if type(data)~="string" then return out end
    local base={}
    local ms,rows=0,{}
    for line in data:gmatch("[^;]+") do
        local col,i=line..",",0
        local vals={}
        for v in col:gmatch("([^,]*),") do
            i=i+1
            vals[i]=v
        end
        ms=ms+(tonumber(vals[1]) or 0)
        local x,y=tonumber(vals[2]),tonumber(vals[3])
        if x then base[1]=(base[1] or 0)+x end
        if y then base[2]=(base[2] or 0)+y end
        if x and y and base[1] and base[2] then rows[#rows+1]={ms=ms,x=base[1]/1e6,y=base[2]/1e6} end
    end
    for _,r in ipairs(rows) do
        out[#out+1]={t=rec.t-(ms-r.ms)/1000,x=r.x,y=r.y,map=rec.map}
    end
    return out
end
