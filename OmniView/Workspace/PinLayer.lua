local _,ns=...
-- Manual local map layers use the same normalized integers as recorded routes.
local L={MAX_PINS=60,MAX_EDGES=100,MAX_LABEL=64,
    SHAPES={"square","diamond","cross"},COLORS={"amber","cyan","rose","white"}}
ns.WorkspacePinLayer=L
L.RGB={amber={1,0.68,0.23},cyan={0.29,0.83,0.95},rose={0.98,0.4,0.52},white={0.91,0.94,1}}

local function integer(v,min,max)
    return type(v)=="number" and v>=min and v<=max and v%1==0
end
local function list(t,max)
    if type(t)~="table" or #t>max then return nil end
    for k in pairs(t) do if not integer(k,1,#t) then return nil end end
    for i=1,#t do if t[i]==nil then return nil end end
    return true
end
local function known(list,key)
    for _,value in ipairs(list) do if key==value then return true end end
end
local function allowed(t,keys)
    for k in pairs(t) do if not keys[k] then return nil end end
    return true
end
local LAYER_KEYS={version=true,map=true,pins=true,edges=true}
local PIN_KEYS={x=true,y=true,shape=true,color=true,label=true}
local EDGE_KEYS={from=true,to=true,arrow=true}

function L.validate(data)
    local scale=ns.WorkspaceRoute.SCALE
    if type(data)~="table" or data.version~=1 or not integer(data.map,1,2^31-1)
        or not list(data.pins,L.MAX_PINS) or not list(data.edges,L.MAX_EDGES) or not allowed(data,LAYER_KEYS) then return nil end
    for _,pin in ipairs(data.pins) do
        if type(pin)~="table" or not allowed(pin,PIN_KEYS) or not integer(pin.x,0,scale)
            or not integer(pin.y,0,scale) or not known(L.SHAPES,pin.shape) or not L.RGB[pin.color]
            or (pin.label~=nil and not ns.WorkspaceSpec.plain(pin.label,L.MAX_LABEL)) then return nil end
    end
    for _,edge in ipairs(data.edges) do
        if type(edge)~="table" or not allowed(edge,EDGE_KEYS) or not integer(edge.from,1,#data.pins)
            or not integer(edge.to,1,#data.pins) or edge.from==edge.to or type(edge.arrow)~="boolean" then return nil end
    end
    return true
end

function L.remove(layer,index)
    table.remove(layer.pins,index)
    for i=#layer.edges,1,-1 do
        local edge=layer.edges[i]
        if edge.from==index or edge.to==index then
            table.remove(layer.edges,i)
        else
            if edge.from>index then edge.from=edge.from-1 end
            if edge.to>index then edge.to=edge.to-1 end
        end
    end
end

function L.link(layer,a,b,arrow)
    for _,edge in ipairs(layer.edges) do
        if edge.from==a and edge.to==b then edge.arrow=arrow; return true end
    end
    if #layer.edges>=L.MAX_EDGES or a==b then return nil end
    layer.edges[#layer.edges+1]={from=a,to=b,arrow=arrow}
    return true
end

function L.merge(maps,layer)
    local out,matched={}
    for i,map in ipairs(maps) do
        if map.id==layer.map then
            out[i]={id=map.id,count=map.count,points=map.points,routes=map.routes,layer=layer}
            matched=true
        else
            out[i]=map
        end
    end
    if not matched then table.insert(out,1,{id=layer.map,points={},layer=layer}) end
    return out
end

