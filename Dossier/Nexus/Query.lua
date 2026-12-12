local _,ns=...
-- Nexus M2 - Query and formula engine. Definitions are plain data trees (from the component
-- specification); nothing here is executed as code. Every node is checked against a whitelist,
-- node count and depth are limited, named references are checked for cycles, units are inferred
-- before anything runs. A value that cannot be computed is nil with a status, never 0 or NaN.
--
-- Query:   {source="kills", range=RANGE?, where={{field,op,value},...}?, group=FIELD|"day"|"hour"|
--           "weekday"|"session"?, measure={agg="count"|"sum"|"avg"|"min"|"max"|"distinct", field=?}?,
--           sort="value"|"key"?, limit=N?}
-- Range:   {last="session"|"today"|"all"} | {hours=N} | {days=N} | {from=EPOCH?, to=EPOCH?}
-- Formula: {const=N, unit=?} | {query=QUERY} | {ref="name"} | {op="add"|"sub"|"mul"|"div"|"min"|"max",
--           args={A,B}} | {op="neg"|"abs"|"round", args={A}} | {op="per_hour", args={A}, time="active"}
local Q={MAX_NODES=200,MAX_DEPTH=12,MAX_LIMIT=500,CACHE=64}
ns.NexusQuery=Q
local P=ns.NexusProvider

local AGG={count=true,sum=true,avg=true,min=true,max=true,distinct=true}
local OPS={eq=true,ne=true,lt=true,le=true,gt=true,ge=true,["in"]=true,contains=true}
local TIME_GROUPS={day=true,hour=true,weekday=true,session=true}
local BINARY={add=true,sub=true,mul=true,div=true,min=true,max=true}
local UNARY={neg=true,abs=true,round=true,per_hour=true}
local QUERY_KEYS={source=true,range=true,where=true,group=true,measure=true,sort=true,limit=true}
local RANGE_KEYS={last=true,hours=true,days=true,from=true,to=true}
local LAST={session=true,today=true,all=true}

local function measureOf(q) return q.measure or {agg=q.source=="activity" and "sum" or "count"} end
local function isInt(v) return type(v)=="number" and v==v and v==math.floor(v) and math.abs(v)<2^53 end
local function scalar(v) local t=type(v); return t=="string" or t=="boolean" or (t=="number" and v==v) end

local function checkRange(r)
    if r==nil then return true end
    if type(r)~="table" then return nil,"range" end
    for k in pairs(r) do if not RANGE_KEYS[k] then return nil,"range key "..tostring(k) end end
    if r.last~=nil and not LAST[r.last] then return nil,"range last" end
    for _,k in ipairs({"hours","days","from","to"}) do
        if r[k]~=nil and not (isInt(r[k]) and r[k]>=0) then return nil,"range "..k end
    end
    return true
end

Q.checkRange=checkRange

-- Returns the unit of the query result or nil, err.
function Q.checkQuery(q)
    if type(q)~="table" then return nil,"query" end
    for k in pairs(q) do if not QUERY_KEYS[k] then return nil,"query key "..tostring(k) end end
    local src=P.sources[q.source]
    if not src then return nil,"source "..tostring(q.source) end
    local ok,err=checkRange(q.range)
    if not ok then return nil,err end
    if q.where~=nil then
        if type(q.where)~="table" or #q.where>16 then return nil,"where" end
        for _,c in ipairs(q.where) do
            if type(c)~="table" or not src.fields[c[1]] or not OPS[c[2]] then return nil,"where "..tostring(c and c[1]) end
            if c[2]=="in" then
                if type(c[3])~="table" or #c[3]>64 then return nil,"where in" end
                for _,v in ipairs(c[3]) do if not scalar(v) then return nil,"where value" end end
            elseif not scalar(c[3]) then return nil,"where value" end
        end
    end
    if q.group~=nil and not (TIME_GROUPS[q.group] or src.fields[q.group]) then return nil,"group "..tostring(q.group) end
    local m=measureOf(q)
    if type(m)~="table" or not AGG[m.agg] then return nil,"measure" end
    local unit=src.unit
    if q.source=="activity" then
        if m.agg~="sum" or q.group~=nil and not TIME_GROUPS[q.group] then return nil,"activity" end
        return "seconds"
    end
    if m.agg=="count" or m.agg=="distinct" then
        if m.agg=="distinct" and not src.fields[m.field] then return nil,"measure field" end
        unit="count"
    else
        local f=src.fields[m.field]
        if not f or (f[1]~="int" and f[1]~="number") then return nil,"measure field" end
        unit=f[2] or "number"
    end
    if q.sort~=nil and q.sort~="value" and q.sort~="key" then return nil,"sort" end
    if q.limit~=nil and not (isInt(q.limit) and q.limit>=1 and q.limit<=Q.MAX_LIMIT) then return nil,"limit" end
    return unit
end

local function combine(op,a,b)
    if op=="add" or op=="sub" or op=="min" or op=="max" then
        if a~=b then return nil,"unit "..a.." vs "..b end
        return a
    elseif op=="mul" then
        if a=="number" then return b elseif b=="number" then return a end
        return a.."*"..b
    else
        if a==b then return "ratio" end
        if b=="number" then return a end
        return a.."/"..b
    end
end

-- Static check of a formula tree. defs: optional table name -> formula (for refs).
-- Returns unit or nil, err.
function Q.check(node,defs)
    local count=0
    local visiting={}
    local function walk(n,depth)
        count=count+1
        if count>Q.MAX_NODES then return nil,"too many nodes" end
        if depth>Q.MAX_DEPTH then return nil,"too deep" end
        if type(n)~="table" then return nil,"node" end
        if n.const~=nil then
            if type(n.const)~="number" or n.const~=n.const or math.abs(n.const)>1e15 then return nil,"const" end
            return n.unit or "number"
        elseif n.query~=nil then
            return Q.checkQuery(n.query)
        elseif n.ref~=nil then
            local target=type(defs)=="table" and type(n.ref)=="string" and defs[n.ref]
            if not target then return nil,"ref "..tostring(n.ref) end
            if visiting[n.ref] then return nil,"cycle "..n.ref end
            visiting[n.ref]=true
            local u,err=walk(target,depth+1)
            visiting[n.ref]=nil
            return u,err
        elseif BINARY[n.op] then
            if type(n.args)~="table" or #n.args~=2 then return nil,"args" end
            local a,e1=walk(n.args[1],depth+1); if not a then return nil,e1 end
            local b,e2=walk(n.args[2],depth+1); if not b then return nil,e2 end
            return combine(n.op,a,b)
        elseif UNARY[n.op] then
            if type(n.args)~="table" or #n.args~=1 then return nil,"args" end
            local a,e=walk(n.args[1],depth+1); if not a then return nil,e end
            if n.op=="per_hour" then
                if n.time~=nil and n.time~="active" then return nil,"time" end
                return a.."/h"
            end
            return a
        end
        return nil,"op "..tostring(n.op)
    end
    return walk(node,0)
end

-- Ranges -----------------------------------------------------------------------------------------
local function now() return (time and time()) or os.time() end
function Q.resolveRange(r,parent)
    r=r or parent or {last="all"}
    local t=now()
    if r.last=="session" then return P.sessionStart() or t,t end
    if r.last=="today" then
        local d=(date or os.date)("*t",t)
        return t-(d.hour*3600+d.min*60+d.sec),t
    end
    if r.hours then return t-r.hours*3600,t end
    if r.days then return t-r.days*86400,t end
    if r.from or r.to then return r.from or 0,r.to or t end
    return 0,t
end

-- Execution -------------------------------------------------------------------------------------
local function test(v,op,ref)
    if op=="eq" then return v==ref elseif op=="ne" then return v~=ref end
    if op=="in" then for _,x in ipairs(ref) do if v==x then return true end end return false end
    if v==nil then return false end
    if op=="contains" then
        return type(v)=="string" and type(ref)=="string" and v:lower():find(ref:lower(),1,true)~=nil
    end
    if type(v)~=type(ref) then return false end
    if op=="lt" then return v<ref elseif op=="le" then return v<=ref elseif op=="gt" then return v>ref end
    return v>=ref
end

local WEEKDAY={"So","Mo","Di","Mi","Do","Fr","Sa"}
local function groupKey(rec,group)
    if group=="day" then return (date or os.date)("%Y-%m-%d",rec.t) end
    if group=="hour" then return (date or os.date)("%Y-%m-%d %H",rec.t) end
    if group=="weekday" then return WEEKDAY[tonumber((date or os.date)("%w",rec.t))+1] end
    if group=="session" then
        local key
        for _,s in ipairs(P.state.sessions) do if s.start<=rec.t then key=s.seq else break end end
        return key
    end
    return rec[group]
end

local function aggregate(acc,m,rec)
    if m.agg=="count" then acc.n=acc.n+1; return end
    if m.agg=="distinct" then
        local v=rec[m.field]
        if v~=nil and not acc.set[v] then acc.set[v]=true; acc.n=acc.n+1 end
        return
    end
    local v=rec[m.field]
    if type(v)~="number" then return end
    acc.n=acc.n+1
    acc.sum=acc.sum+v
    acc.min=acc.min and math.min(acc.min,v) or v
    acc.max=acc.max and math.max(acc.max,v) or v
end

local function final(acc,m)
    if m.agg=="count" or m.agg=="distinct" then return acc.n end
    if acc.n==0 then return nil end
    if m.agg=="sum" then return acc.sum elseif m.agg=="avg" then return acc.sum/acc.n end
    return acc[m.agg]
end

local cache,order={},{}
local function serialize(v,out)
    local t=type(v)
    if t=="table" then
        local keys={}
        for k in pairs(v) do keys[#keys+1]=k end
        table.sort(keys,function(a,b) return tostring(a)<tostring(b) end)
        out[#out+1]="{"
        for _,k in ipairs(keys) do out[#out+1]=tostring(k).."="; serialize(v[k],out); out[#out+1]="," end
        out[#out+1]="}"
    else out[#out+1]=t:sub(1,1)..tostring(v) end
    return out
end
Q.serialize=function(v) return table.concat(serialize(v,{})) end

local function remember(key,value)
    if not cache[key] then
        order[#order+1]=key
        if #order>Q.CACHE then cache[table.remove(order,1)]=nil end
    end
    cache[key]=value
    return value
end
function Q.forget() cache,order={},{} end

-- M5: extra filters of the workspace (global filter bar, linked selection) and of one card. Only
-- conditions on fields the source has apply; the rest are ignored for that source.
local function extraWhere(src,scope)
    local list=type(scope)=="table" and scope.where
    if type(list)~="table" then return nil end
    local out={}
    for _,c in ipairs(list) do
        if type(c)=="table" and src.fields[c[1]] and OPS[c[2]] and (scalar(c[3]) or (c[2]=="in" and type(c[3])=="table")) then
            out[#out+1]=c
        end
        if #out>=16 then break end
    end
    return #out>0 and out or nil
end
Q.extraWhere=extraWhere
local function passes(rec,list)
    if not list then return true end
    for _,c in ipairs(list) do
        if not test(rec[c[1]],c[2],c[3]) then return false end
    end
    return true
end

-- Runs a checked query. scope: global filters of the workspace ({actor=N} = one character,
-- where={{field,op,value},...} = extra conditions, see extraWhere).
-- Result: {value=?, rows={{key,value,n}}?, unit, coverage, from, to}
function Q.run(q,parentRange,scope)
    local unit,err=Q.checkQuery(q)
    if not unit then return {error=err} end
    P.ensure()
    local actor=type(scope)=="table" and scope.actor or nil
    local from,to=Q.resolveRange(q.range,parentRange)
    local cov=P.coverage(q.source,from,to)
    local more=extraWhere(P.sources[q.source],scope)
    local key=Q.serialize({q,from,to,P.state.version,cov.status,actor or false,more or false})
    if cache[key] then return cache[key] end
    local m=measureOf(q)
    local result={unit=unit,coverage=cov,from=from,to=to}
    if q.source=="activity" then
        if q.group then
            local rows={}
            for _,sp in ipairs(P.state.spans) do
                local a,b=math.max(sp.start,from),math.min(sp.stop,to)
                if b>a and (actor==nil or sp.actor==actor) then
                    local k=groupKey({t=a},q.group) or "?"
                    rows[k]=(rows[k] or 0)+(b-a)
                end
            end
            local list={}
            for k,v in pairs(rows) do list[#list+1]={key=k,value=v} end
            table.sort(list,function(x,y) return tostring(x.key)<tostring(y.key) end)
            result.rows=list
        else
            result.value=P.activeSeconds(from,to,actor)
        end
        return remember(key,result)
    end
    local list=P.records(q.source)
    local groups,total={},{n=0,sum=0,set={}}
    local where=q.where or {}
    for _,rec in ipairs(list) do
        if rec.t>=from and rec.t<=to and (actor==nil or rec.actor==actor) and passes(rec,more) then
            local pass=true
            for _,c in ipairs(where) do
                if not test(rec[c[1]],c[2],c[3]) then pass=false; break end
            end
            if pass then
                aggregate(total,m,rec)
                if q.group then
                    local k=groupKey(rec,q.group)
                    if k~=nil then
                        local acc=groups[k]
                        if not acc then acc={n=0,sum=0,set={}}; groups[k]=acc end
                        aggregate(acc,m,rec)
                    end
                end
            end
        end
    end
    result.value=final(total,m)
    -- Nothing observable in an archived or switched-off range: no value instead of a false 0.
    if total.n==0 and (cov.status=="archived" or cov.status=="off") then result.value=nil end
    result.n=total.n
    if q.group then
        local rows={}
        for k,acc in pairs(groups) do rows[#rows+1]={key=k,value=final(acc,m),n=acc.n} end
        local byKey=q.sort=="key" or (q.sort==nil and TIME_GROUPS[q.group])
        table.sort(rows,function(a,b)
            if byKey then return tostring(a.key)<tostring(b.key) end
            local x,y=a.value or -math.huge,b.value or -math.huge
            if x~=y then return x>y end
            return tostring(a.key)<tostring(b.key)
        end)
        if q.limit and #rows>q.limit then for i=#rows,q.limit+1,-1 do rows[i]=nil end end
        result.rows=rows
    end
    return remember(key,result)
end

-- M5 timeline: the single records of a query in time order (the newest `max`, default 60), each
-- {t, label, value}. The label is the group field, else a descriptive field of the source.
local LABEL_FIELDS={"name","zone","cause","trigger","subzone"}
function Q.events(q,parentRange,scope,max)
    local unit,err=Q.checkQuery(q)
    if not unit then return {error=err,events={}} end
    P.ensure()
    max=math.max(1,math.min(Q.MAX_LIMIT,tonumber(max) or 60))
    local src=P.sources[q.source]
    local actor=type(scope)=="table" and scope.actor or nil
    local from,to=Q.resolveRange(q.range,parentRange)
    local more=extraWhere(src,scope)
    local label=q.group and src.fields[q.group] and q.group
    if not label then for _,f in ipairs(LABEL_FIELDS) do if src.fields[f] then label=f; break end end end
    local m=measureOf(q)
    local out={}
    if q.source=="activity" then return {events=out,from=from,to=to,unit=unit,coverage=P.coverage(q.source,from,to)} end
    for _,rec in ipairs(P.records(q.source)) do
        if rec.t>=from and rec.t<=to and (actor==nil or rec.actor==actor) and passes(rec,more) and passes(rec,q.where) then
            out[#out+1]={t=rec.t,label=label and rec[label] or nil,value=m.field and rec[m.field] or nil}
        end
    end
    table.sort(out,function(a,b) return a.t<b.t end)
    if #out>max then
        local tail={}
        for i=#out-max+1,#out do tail[#tail+1]=out[i] end
        out=tail
    end
    return {events=out,from=from,to=to,unit=unit,coverage=P.coverage(q.source,from,to)}
end

-- Evaluates a formula tree. Returns {value=?, unit, status="ok"|"no-data"|"partial"|..., coverage}
-- Aggregate located kills into a fixed grid, preserving all counts inside the selected range.
function Q.mapPoints(q,parentRange,scope)
    if not Q.checkQuery(q) or q.source~="kills" then return {maps={},coverage={status="error"}} end
    P.ensure()
    local from,to=Q.resolveRange(q.range,parentRange)
    local cov=P.coverage(q.source,from,to)
    local actor=type(scope)=="table" and scope.actor or nil
    local more=extraWhere(P.sources.kills,scope)
    local key=Q.serialize({"map",q,from,to,P.state.version,cov.status,actor or false,more or false})
    if cache[key] then return cache[key] end
    local maps,byMap={},{}
    if P.state.ready then
        local cells=10
        for _,r in ipairs(P.records("kills")) do
            if isInt(r.map) and r.map>0 and r.map<2^31 and type(r.x)=="number" and r.x>=0 and r.x<=1
                and type(r.y)=="number" and r.y>=0 and r.y<=1 and r.t>=from and r.t<=to
                and (actor==nil or r.actor==actor) and passes(r,more) and passes(r,q.where) then
                local map=byMap[r.map]
                if not map then
                    map={id=r.map,count=0,points={},bins={}}
                    byMap[r.map]=map; maps[#maps+1]=map
                end
                local col=math.min(cells-1,math.floor(r.x*cells))
                local row=math.min(cells-1,math.floor(r.y*cells))
                local bin=row*cells+col
                local point=map.bins[bin]
                if not point then
                    point={x=0,y=0,count=0}
                    map.bins[bin]=point; map.points[#map.points+1]=point
                end
                point.x,point.y,point.count=point.x+r.x,point.y+r.y,point.count+1
                map.count=map.count+1
            end
        end
        for _,map in ipairs(maps) do
            map.bins=nil
            for _,p in ipairs(map.points) do p.x,p.y=p.x/p.count,p.y/p.count end
        end
        table.sort(maps,function(a,b) return a.count>b.count or (a.count==b.count and a.id<b.id) end)
    end
    return remember(key,{maps=maps,coverage=cov})
end

local RANK={ok=0,partial=1,indexing=2,empty=3,off=3,archived=3}
function Q.evaluate(node,defs,range,scope)
    local unit,err=Q.check(node,defs)
    if not unit then return {error=err} end
    local worst="ok"
    local historyMissing,recordingOff
    local function note(coverage)
        if not coverage then return end
        local s=coverage.status
        if (RANK[s] or 0)>(RANK[worst] or 0) then worst=s end
        historyMissing=historyMissing or coverage.historyMissing
        recordingOff=recordingOff or coverage.recordingOff
    end
    local function eval(n)
        if n.const~=nil then return n.const end
        if n.query then
            local r=Q.run(n.query,range,scope)
            note(r.coverage)
            return r.value
        end
        if n.ref then return eval(defs[n.ref]) end
        local a=eval(n.args[1])
        if n.op=="per_hour" then
            local from,to=Q.resolveRange(nil,range)
            note(P.coverage("activity",from,to))
            local seconds=P.activeSeconds(from,to,type(scope)=="table" and scope.actor or nil)
            if a==nil or seconds<=0 then return nil end
            return a*3600/seconds
        end
        if UNARY[n.op] then
            if a==nil then return nil end
            if n.op=="neg" then return -a elseif n.op=="abs" then return math.abs(a) end
            return math.floor(a+0.5)
        end
        local b=eval(n.args[2])
        if a==nil or b==nil then return nil end
        if n.op=="add" then return a+b elseif n.op=="sub" then return a-b elseif n.op=="mul" then return a*b
        elseif n.op=="min" then return math.min(a,b) elseif n.op=="max" then return math.max(a,b) end
        if b==0 then return nil end
        return a/b
    end
    local value=eval(node)
    if value~=nil and (value~=value or value==math.huge or value==-math.huge) then value=nil end
    local status=worst
    if value==nil and status=="ok" then status="no-data" end
    return {value=value,unit=unit,status=status,historyMissing=historyMissing,recordingOff=recordingOff}
end
