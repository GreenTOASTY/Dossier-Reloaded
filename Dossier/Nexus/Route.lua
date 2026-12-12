local _,ns=...
-- Portable routes contain normalized integer coordinates in observation order.
-- No journal sequence, timestamp, actor identity or source row belongs in this format.
local R={MAX_POINTS=600,MAX_SEGMENTS=100,SCALE=100000}
ns.NexusRoute=R

local function integer(v,min,max)
    return type(v)=="number" and v>=min and v<=max and v%1==0
end

local function list(t,min,max)
    if type(t)~="table" or #t<min or #t>max then return nil end
    for k in pairs(t) do if not integer(k,1,#t) then return nil end end
    for i=1,#t do if t[i]==nil then return nil end end
    return true
end

function R.validate(route)
    if type(route)~="table" or route.version~=1 or not list(route.segments,1,R.MAX_SEGMENTS) then return nil end
    for k in pairs(route) do if k~="version" and k~="segments" then return nil end end
    local points=0
    for _,segment in ipairs(route.segments) do
        if type(segment)~="table" or not integer(segment.map,1,2^31-1)
            or not list(segment.points,2,R.MAX_POINTS) then return nil end
        for k in pairs(segment) do if k~="map" and k~="points" then return nil end end
        for _,xy in ipairs(segment.points) do
            if not list(xy,2,2) or not integer(xy[1],0,R.SCALE) or not integer(xy[2],0,R.SCALE) then return nil end
        end
        points=points+#segment.points
        if points>R.MAX_POINTS then return nil end
    end
    return true
end

function R.capture(range,actor)
    local P,Q=ns.NexusProvider,ns.NexusQuery
    if not P.ensure() then return nil,"indexing" end
    local from,to=Q.resolveRange(nil,range)
    local coverage=P.coverage("movement",from,to)
    if coverage.historyMissing then return nil,"history" end
    local segments,segment,last={},nil,nil
    local count,scanned=0,0
    local function flush()
        if segment and last and #segment.points>0 then
            local prior,p=segment.points[#segment.points],last.xy
            if prior[1]~=p[1] or prior[2]~=p[2] then
                segment.points[#segment.points+1]=p
                count=count+1
            end
            if #segment.points>=2 then segments[#segments+1]=segment else count=count-1 end
        end
        segment,last=nil,nil
    end
    for _,row in ipairs(P.records("movement")) do
        if row.t>=from and row.t<=to+32 and (actor==nil or row.actor==actor)
            and integer(row.map,1,2^31-1) then
            for _,p in ipairs(P.points(row)) do
                scanned=scanned+1
                if scanned>40000 then return nil,"limit" end
                if p.t>=from and p.t<=to and p.x>=0 and p.x<=1 and p.y>=0 and p.y<=1 then
                    if not last or p.gap or row.map~=segment.map or row.actor~=last.actor
                        or row.session~=last.session or p.t<last.t or p.t-last.t>12 then
                        flush()
                        segment={map=row.map,points={}}
                    end
                    local xy={math.floor(p.x*R.SCALE+0.5),math.floor(p.y*R.SCALE+0.5)}
                    local prior=segment.points[#segment.points]
                    if not prior or (xy[1]-prior[1])^2+(xy[2]-prior[2])^2>=150^2 then
                        segment.points[#segment.points+1]=xy
                        count=count+1
                    end
                    last={xy=xy,t=p.t,actor=row.actor,session=row.session}
                    if count>R.MAX_POINTS or #segments>R.MAX_SEGMENTS then return nil,"limit" end
                end
            end
        end
    end
    flush()
    if #segments==0 then return nil,"empty" end
    local route={version=1,segments=segments}
    if not R.validate(route) then return nil,"limit" end
    return route
end

function R.groups(route)
    local out,byMap={},{}
    for _,segment in ipairs(route.segments) do
        local group=byMap[segment.map]
        if not group then
            group={id=segment.map,points={},routes={}}
            byMap[segment.map]=group
            out[#out+1]=group
        end
        group.routes[#group.routes+1]=segment.points
    end
    return out
end

