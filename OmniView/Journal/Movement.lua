local _,ns=...
-- P5.2 - Time anchor, own movement and world state. Read-only client queries about the player:
-- position, facing, speed and movement states. No input is observed; a jump is not recorded as
-- such, only the airborne state the client reports.
--
-- movement.block format "m2" adds world height in centi-yards after powerType. rows separated by ";", values by ",". Columns:
--   dt     ms since the previous row (first row: ms since the block start)
--   mx,my  map position * 1e6          wx,wy  world position in centi-yards
--   facing radians * 1000              speed  yards per second * 100
--   flags  bit set, see FLAGS
--   health,healthMax,power,powerMax  own unit values      powerType  absolute
-- Every column except dt, flags and powerType is written as the difference to the previous available value of
-- that column in the same block; the first available value is absolute. An empty value means the
-- client did not provide it. A row is written when any value changed, otherwise every HEARTBEAT ms.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read,bool=E.int,E.text,E.read,E.bool
local M={INTERVAL=100,HEARTBEAT=10000,BLOCK_MS=30000,BLOCK_CHARS=7000}
ns.MovementJournal=M
M.FLAGS={"falling","flying","swimming","submerged","mounted","indoors","taxi","combat","dead","resting","stealthed","afk","gliding","glideKnown"}

local function define(kind,fields) assert(J:RegisterType(kind.."@1","omniview.world",fields)) end
local function emit(kind,f)
    if J.active and not J.loggingOut then return J:Emit(kind.."@1",f,int(read(time))) end
end
define("time.anchor",{"epoch:int?","server:int?","clock:number","reason:text","format:text","interval:int","heartbeat:int"})
assert(J:RegisterType("movement.block@2","omniview.world",{"anchor:ref","start:int","map:int?","instance:int?","samples:int","data:text","reason:text"}))
define("movement.block",{"anchor:ref","start:int","map:int?","instance:int?","samples:int","data:text","reason:text"})
define("world.zone",{"signal:text","map:int?","zone:text?","subzone:text?","instance:int?","instanceType:text?",
    "difficulty:int?","instanceName:text?"})
define("movement.edge",{"state:text","ms:int","anchor:ref","map:int?","instance:int?","mx:int?","my:int?","wx:int?","wy:int?","z:int?","facing:int?","flags:int?"})
define("movement.flutter",{"anchor:ref","from:int","to:int","count:int"})
define("world.loading",{"state:text","anchor:ref?","ms:int?"})

local function clock()
    local t=read(GetTime)
    if not E.restricted(t) and type(t)=="number" then return t end
end
-- R3-07: the interval comes from the recording settings (ns.Recording), default INTERVAL.
function M.interval()
    local R=ns.Recording
    local v=R and R.movementInterval and R.movementInterval()
    return type(v)=="number" and v or M.INTERVAL
end
local anchor
function M.anchor(reason)
    local now=clock()
    if not now then return end
    local seq=emit("time.anchor",{epoch=int(read(time)),server=int(read(GetServerTime)),clock=now,reason=reason,
        format="m2",interval=M.interval(),heartbeat=M.HEARTBEAT})
    if seq then anchor={seq=seq,clock=now} end
    return seq
end
local function ms(now) return anchor and now and math.floor((now-anchor.clock)*1000+0.5) end
function M.now() return ms(clock()),anchor and anchor.seq end

local function number(v) if not E.restricted(v) and type(v)=="number" and v==v and math.abs(v)<1e12 then return v end end
local function scaled(v,f) v=number(v); return v and math.floor(v*f+0.5) end
local function flagBit(i,value) return bool(value)==true and 2^(i-1) or 0 end
local function flags(gliding)
    local added=gliding~=nil and 2^13+flagBit(13,gliding) or 0
    return math.floor(added+flagBit(1,read(IsFalling))+flagBit(2,read(IsFlying))+flagBit(3,read(IsSwimming))+flagBit(4,read(IsSubmerged))
        +flagBit(5,read(IsMounted))+flagBit(6,read(IsIndoors))+flagBit(7,read(UnitOnTaxi,"player"))
        +flagBit(8,read(UnitAffectingCombat,"player"))+flagBit(9,read(UnitIsDeadOrGhost,"player"))+flagBit(10,read(IsResting))
        +flagBit(11,read(IsStealthed))+flagBit(12,read(UnitIsAFK,"player")))
end
M.readFlags=flags

local function sample(includeGlide)
    local gliding
    if includeGlide then
        gliding=bool(read(C_PlayerInfo and C_PlayerInfo.GetGlidingInfo))
    end
    local map=int(read(C_Map and C_Map.GetBestMapForUnit,"player"))
    local mx,my
    if map then
        local pos=E.table(read(C_Map.GetPlayerMapPosition,map,"player"))
        if pos then mx,my=read(pos.GetXY,pos) end
    end
    local wy,wx,z,instance=read(UnitPosition,"player")
    return map,int(instance),{scaled(mx,1e6),scaled(my,1e6),scaled(wx,100),scaled(wy,100),
        scaled(read(GetPlayerFacing),1000),scaled(read(GetUnitSpeed,"player"),100),flags(gliding),
        scaled(read(UnitHealth,"player"),1),scaled(read(UnitHealthMax,"player"),1),
        scaled(read(UnitPower,"player"),1),scaled(read(UnitPowerMax,"player"),1),scaled(read(UnitPowerType,"player"),1),scaled(z,100)}
end

M.position=sample

local block
local function flush(reason)
    if not block or block.samples==0 then block=nil; return end
    local b=block; block=nil
    if not J.active or J.loggingOut then return end
    return J:Emit("movement.block@2",{anchor=b.anchor,start=b.start,map=b.map,instance=b.instance,samples=b.samples,
        data=table.concat(b.rows,";"),reason=reason},int(read(time)))
end
M.flush=flush

-- Read-only preview of the ongoing block. Do not flush, sample or start a new journal entry.
function M.pending()
    if not (block and block.samples>0 and J.active and J.inWorld and not J.loggingOut) then return end
    if ns.Recording and not ns.Recording.enabled("movement.block@2") then return end
    if block.previewSamples~=block.samples then
        block.previewSamples=block.samples
        block.previewData=table.concat(block.rows,";")
    end
    return {map=block.map,actor=J.actor,session=J.active,samples=block.samples,t=int(read(time)),
        pending={anchor=block.anchor,start=block.start,data=block.previewData}}
end

local COLUMNS,ABSOLUTE=13,{[7]=true,[12]=true}
local function append(now,map,instance,values)
    local at=ms(now)
    if not at then return end
    if block and (block.map~=map or block.instance~=instance) then flush("map") end
    if block and (at-block.start>=M.BLOCK_MS or block.chars>=M.BLOCK_CHARS) then flush(block.chars>=M.BLOCK_CHARS and "size" or "time") end
    if not block then
        block={anchor=anchor.seq,start=at,last=at,map=map,instance=instance,rows={},chars=0,samples=0,base={}}
    end
    local out={tostring(at-block.last)}
    for i=1,COLUMNS do
        local v=values[i]
        if v==nil then out[i+1]=""
        elseif ABSOLUTE[i] then out[i+1]=tostring(v)
        else
            local base=block.base[i]
            out[i+1]=tostring(base and v-base or v)
            block.base[i]=v
        end
    end
    local row=table.concat(out,",")
    block.rows[#block.rows+1]=row
    block.chars=block.chars+#row+1
    block.samples=block.samples+1
    block.last=at
end

local last={}
local lastRow,elapsed=nil,0
local function same(map,instance,values)
    if last.map~=map or last.instance~=instance then return false end
    for i=1,COLUMNS do if last[i]~=values[i] then return false end end
    return true
end
function M.tick(now)
    if not J.active or not J.inWorld or J.loggingOut or not anchor then return end
    now=now or clock()
    if not now then return end
    local map,instance,values=sample(true)
    local at=ms(now)
    if M.edgeTick then M.edgeTick(at) end
    if same(map,instance,values) and lastRow and at-lastRow<M.HEARTBEAT then return end
    append(now,map,instance,values)
    last={map=map,instance=instance}
    for i=1,COLUMNS do last[i]=values[i] end
    lastRow=at
end

M.cost={calls=0,totalUs=0,maxUs=0}
if type(CreateFrame)=="function" then
    local frame=CreateFrame("Frame")
    frame:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+(number(dt) or 0)
        if elapsed*1000<M.interval() then return end
        elapsed=0
        local a=read(debugprofilestop)
        M.tick()
        local b=read(debugprofilestop)
        if number(a) and number(b) then
            local us=math.floor((b-a)*1000)
            M.cost.calls,M.cost.totalUs,M.cost.maxUs=M.cost.calls+1,M.cost.totalUs+us,math.max(M.cost.maxUs,us)
        end
    end)
end

-- A new rate: close the running block and start a new anchor that names the interval.
function M.retime()
    if not anchor then return end
    flush("interval")
    last,lastRow={},nil
    M.anchor("interval")
end

-- R4-79 (14.12.2026): some clients fire STOPPED/STARTED_MOVING alternately up to ~380 times a second
-- (0-6 ms apart) while the player keeps moving. A stop is held for FLAP_MS; a start within that window
-- cancels both and is counted. Each run of such pairs is kept as one movement.flutter row.
M.FLAP_MS=250
local pendingStop,flutter
local function edge(state)
    local at,ref=M.now()
    if not at or not ref or not J.inWorld then return end
    local map,instance,v=sample()
    return {state=state,ms=at,anchor=ref,map=map,instance=instance,mx=v[1],my=v[2],
        wx=v[3],wy=v[4],z=v[13],facing=v[5],flags=v[7]}
end
local function flushFlutter()
    if flutter then
        local f=flutter; flutter=nil
        emit("movement.flutter",{anchor=f.anchor,from=f.from,to=f.to,count=f.count})
    end
end
local function releaseStop()
    if pendingStop then
        local f=pendingStop; pendingStop=nil
        flushFlutter()
        emit("movement.edge",f)
    end
end
M.releaseStop=releaseStop
function M.resetEdges() pendingStop,flutter=nil,nil end
function M.edgeTick(at)
    if pendingStop and at and at-pendingStop.ms>=M.FLAP_MS then releaseStop() end
end
E.on("PLAYER_STOPPED_MOVING",function()
    local f=edge("stop")
    if not f then return end
    releaseStop()
    pendingStop=f
end)
E.on("PLAYER_STARTED_MOVING",function()
    local f=edge("start")
    if not f then return end
    if pendingStop and pendingStop.anchor==f.anchor and f.ms-pendingStop.ms<M.FLAP_MS then
        if flutter and flutter.anchor==f.anchor then flutter.to,flutter.count=f.ms,flutter.count+1
        else flushFlutter(); flutter={anchor=f.anchor,from=pendingStop.ms,to=f.ms,count=1} end
        pendingStop=nil
        return
    end
    releaseStop()
    flushFlutter()
    emit("movement.edge",f)
end)

local zoneKey
local function zone(signal)
    local name,kind,difficulty,_,_,_,_,id=read(GetInstanceInfo)
    local f={signal=signal,map=int(read(C_Map and C_Map.GetBestMapForUnit,"player")),zone=text(read(GetRealZoneText)),
        subzone=text(read(GetSubZoneText)),instance=int(id),instanceType=text(kind),difficulty=int(difficulty),
        instanceName=text(name)}
    local key=E.key(f,{"map","zone","subzone","instance","instanceType","difficulty"})
    if key~=zoneKey and emit("world.zone",f) then zoneKey=key end
end
for _,signal in ipairs({"ZONE_CHANGED","ZONE_CHANGED_INDOORS","ZONE_CHANGED_NEW_AREA"}) do
    E.on(signal,function() zone(signal) end)
end
E.on("OMNIVIEW_SESSION_STARTED",function()
    block,last,lastRow,zoneKey=nil,{},nil,nil
    M.resetEdges()
    M.anchor("session-start")
    zone("session-start")
end)
E.on("PLAYER_ENTERING_WORLD",function()
    if not anchor then return end
    zone("enter-world")
end)
E.on("LOADING_SCREEN_ENABLED",function()
    M.releaseStop(); flush("loading")
    emit("world.loading",{state="enabled",anchor=anchor and anchor.seq,ms=ms(clock())})
end)
E.on("LOADING_SCREEN_DISABLED",function()
    emit("world.loading",{state="disabled",anchor=anchor and anchor.seq,ms=ms(clock())})
end)
E.on("PLAYER_LEAVING_WORLD",function() M.releaseStop(); flush("leaving-world"); last,lastRow={},nil end)
E.on("PLAYER_LOGOUT",function()
    M.releaseStop(); flush("logout")
    if M.cost.calls>0 then
        E.emit("performance",{signal="movement-sampler",calls=M.cost.calls,totalUs=M.cost.totalUs,maxUs=M.cost.maxUs})
    end
end)
