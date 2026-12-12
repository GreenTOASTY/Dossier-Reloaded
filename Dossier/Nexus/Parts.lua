local _,ns=...
-- Nexus M4e - the elements inside a block (owner 11.12.2026: "alle Elemente in diesen Bauklötzen sollen
-- verschiebbar und ebenso größenverstellbar sein", also deletable, switchable and fixable).
-- Pure data: an item keeps its own arrangement in item.parts, every rectangle in per mille (0-1000) of
-- the block's width and height, so a resized block keeps its arrangement. Without item.parts the
-- default arrangement below is used, computed from the block's pixel size.
--
-- item.parts = {title={x,y,w,h,hide,align}, meta=..., value=..., chart=..., caption=...,
--               labels={{text,x,y,w,h,color,align}, ...}}
-- item.shape = "rect" (default) | "round" | "diamond" | "triangle" | "none"
-- Text size follows the height of an element's box, so resizing a box resizes its text.
local P={MAX_LABELS=8,MAX_LABEL_TEXT=120,MAX_VALUES=6,MAX_ARROWS=6,UNIT=1000}
ns.NexusParts=P

-- Elements per card kind (metric cards show a value, lists and bars a chart).
P.KINDS={metric={"title","meta","value","caption"},rows={"title","meta","chart","caption"},bars={"title","meta","chart","axis","caption"},
    line={"title","meta","chart","axis","caption"},table={"title","meta","chart","caption"},timeline={"title","meta","chart","axis","caption"},
    map={"title","meta","chart","caption"}}
P.TEXT={title=true,meta=true,value=true,caption=true}
P.SHAPES={"rect","round","diamond","triangle","none"}
local SHAPE={}
for _,id in ipairs(P.SHAPES) do SHAPE[id]=true end
P.ALIGN={LEFT=true,CENTER=true,RIGHT=true}
P.DIRECTIONS={"right","left","up","down"}
local DIRECTION={}
for _,id in ipairs(P.DIRECTIONS) do DIRECTION[id]=true end

local function int(v) return type(v)=="number" and v==v and math.floor(v+0.5) or nil end
local function clamp(v,lo,hi) if v<lo then return lo elseif v>hi then return hi end return v end
P.clamp=clamp

-- Rectangle in per mille from pixels (and back).
local function mille(px,size) return clamp(int(px*P.UNIT/math.max(size,1)) or 0,0,P.UNIT) end
function P.toMille(x,y,w,h,cw,ch)
    return {x=mille(x,cw),y=mille(y,ch),w=math.max(1,mille(w,cw)),h=math.max(1,mille(h,ch))}
end
function P.toPixels(r,cw,ch)
    return r.x*cw/P.UNIT,r.y*ch/P.UNIT,r.w*cw/P.UNIT,r.h*ch/P.UNIT
end

-- Default arrangement in pixels for a card of w x h. Small cards keep what fits: a flat card shows the
-- title on the left and the value on the right, a narrow one the title above the value, a tiny one the
-- value alone (enhanced.52 showed only the number as soon as one side was small).
function P.defaults(kind,w,h)
    local list={}
    local function put(id,x,y,bw,bh,align) list[id]={x=x,y=y,w=math.max(1,bw),h=math.max(1,bh),align=align} end
    if kind=="metric" then
        if (w<70 and h<92) or (h<36 and w<150) then
            put("value",2,2,w-4,h-4,"CENTER")
        elseif h<92 then
            if w>=150 then
                put("title",8,4,w*0.55-8,math.min(15,h*0.4),"LEFT")
                put("value",w*0.4,2,w*0.6-8,h-4,"RIGHT")
            else
                put("title",4,2,w-8,math.min(14,h*0.35),"CENTER")
                put("value",4,h*0.35,w-8,h*0.65-2,"CENTER")
            end
        elseif w<130 then
            put("title",6,6,w-12,14,"CENTER")
            put("value",4,24,w-8,math.min(30,h-30),"CENTER")
            put("caption",6,h-20,w-12,13,"CENTER")
        else
            put("title",10,8,w-40,15,"LEFT")
            put("meta",10,25,w-20,13,"LEFT")
            put("value",10,42,w-20,math.min(30,h-62),"LEFT")
            put("caption",10,h-21,w-20,13,"LEFT")
        end
    else
        if w<90 or h<60 then
            put("chart",2,2,w-4,h-4)
        else
            put("title",10,8,w-40,15,"LEFT")
            put("meta",10,25,w-20,13,"LEFT")
            local axis=kind=="bars" or kind=="line" or kind=="timeline"
            local axisHeight=axis and 14 or 0
            put("chart",10,44,w-20,h-44-26-axisHeight)
            if axis then put("axis",10,h-39,w-20,13) end
            put("caption",10,h-21,w-20,13,"LEFT")
        end
    end
    put("menu",math.max(0,w-25),math.min(4,math.max(0,h-12)),math.min(22,w),math.min(17,h))
    return list
end

-- Extra values of a component/2 definition ("v1", "v2" ...): formula and colour come from the
-- definition, the item may only move, resize, align or hide them (item.parts.values[i]).
local function valueIndex(id) return type(id)=="string" and tonumber(id:match("^v(%d+)$")) or nil end
P.valueIndex=valueIndex
function P.arrowIndex(id) return type(id)=="string" and tonumber(id:match("^a(%d+)$")) or nil end
local function defParts(def) return type(def)=="table" and type(def.parts)=="table" and def.parts or nil end
local function resolveValues(out,item,def,w,h)
    local dp=defParts(def)
    for i,v in ipairs(dp and dp.values or {}) do
        local own=type(item)=="table" and type(item.parts)=="table" and type(item.parts.values)=="table" and item.parts.values[i]
        local r=type(own)=="table" and own or v
        local x,y,bw,bh=P.toPixels(r,w,h)
        out.values[i]={x=x,y=y,w=bw,h=bh,align=r.align or v.align or "CENTER",hide=r.hide==true,color=v.color}
    end
end
-- Resolved arrangement for drawing: {id={x,y,w,h (pixels),align,hide}} plus labels and values.
-- Order: the item's own arrangement, else the definition's (component/2), else the defaults.
function P.resolve(item,kind,w,h,def)
    local stored=type(item)=="table" and type(item.parts)=="table" and item.parts or defParts(def)
    local out={labels={},values={},arrows={}}
    resolveValues(out,item,def,w,h)
    if not stored then
        for id,r in pairs(P.defaults(kind,w,h)) do out[id]={x=r.x,y=r.y,w=r.w,h=r.h,align=r.align} end
        return out,false
    end
    local defaultLayout=P.defaults(kind,w,h)
    local defaults=not (item and item.parts) and defaultLayout or {}
    local menu=stored.menu
    if menu then
        local x,y,mw,mh=P.toPixels(menu,w,h)
        out.menu={x=x,y=y,w=mw,h=mh}
    else
        out.menu=defaultLayout.menu
    end
    for _,id in ipairs(P.KINDS[kind] or P.KINDS.metric) do
        local r=stored[id]
        if type(r)=="table" then
            local x,y,bw,bh=P.toPixels(r,w,h)
            out[id]={x=x,y=y,w=bw,h=bh,align=r.align,hide=r.hide==true}
        else
            out[id]=defaults[id]
        end
    end
    for i,l in ipairs(stored.labels or {}) do
        local x,y,bw,bh=P.toPixels(l,w,h)
        out.labels[i]={x=x,y=y,w=bw,h=bh,align=l.align,text=l.text,color=l.color}
    end
    for i,a in ipairs(stored.arrows or {}) do
        local x,y,bw,bh=P.toPixels(a,w,h)
        out.arrows[i]={x=x,y=y,w=bw,h=bh,direction=a.direction,color=a.color}
    end
    return out,true
end

-- Text size for a box of h pixels (value text a little larger).
function P.fontSize(id,h)
    local f=id=="value" and 0.82 or 0.78
    return clamp(int(h*f) or 12,6,96)
end

-- The first change stores the current arrangement (the definition's or the default), so nothing
-- jumps when editing starts. Formulas never move into the item, only rectangles.
local function rectCopy(r)
    if type(r)~="table" then return nil end
    return {x=r.x,y=r.y,w=r.w,h=r.h,align=r.align,hide=r.hide,text=r.text,color=r.color,direction=r.direction}
end
function P.ensure(item,kind,w,h,def)
    local dp=defParts(def)
    if type(item.parts)=="table" then
        local parts=item.parts
        parts.labels=parts.labels or {}
        if not parts.menu then
            local r=P.defaults(kind,w,h).menu
            parts.menu=rectCopy(dp and dp.menu) or P.toMille(r.x,r.y,r.w,r.h,w,h)
        end
        if dp and dp.values then
            parts.values=parts.values or {}
            for i,v in ipairs(dp.values) do
                if not parts.values[i] then
                    local r=rectCopy(v)
                    r.color=nil
                    parts.values[i]=r
                end
            end
        end
        return parts
    end
    local parts={labels={},values={},arrows={}}
    if dp then
        for i,l in ipairs(dp.labels or {}) do parts.labels[i]=rectCopy(l) end
        for i,v in ipairs(dp.values or {}) do
            local r=rectCopy(v)
            r.color=nil
            parts.values[i]=r
        end
        for i,a in ipairs(dp.arrows or {}) do parts.arrows[i]=rectCopy(a) end
    end
    local defaults=P.defaults(kind,w,h)
    local menu=defaults.menu
    parts.menu=rectCopy(dp and dp.menu) or P.toMille(menu.x,menu.y,menu.w,menu.h,w,h)
    for _,id in ipairs(P.KINDS[kind] or P.KINDS.metric) do
        local r=defaults[id]
        if dp and dp[id] then
            parts[id]=rectCopy(dp[id])
        elseif r then
            local m=P.toMille(r.x,r.y,r.w,r.h,w,h)
            m.align=r.align
            parts[id]=m
        else
            -- not shown by default at this size: kept hidden in the top left, the player can show it
            parts[id]={x=20,y=20,w=600,h=200,hide=true}
        end
    end
    item.parts=parts
    return parts
end

-- Moves or resizes one element; rectangles stay inside the block.
local function target(parts,id)
    if type(id)=="number" then return parts.labels[id] end
    local v=valueIndex(id)
    if v then return parts.values and parts.values[v] end
    local a=P.arrowIndex(id)
    if a then return parts.arrows and parts.arrows[a] end
    return parts[id]
end
function P.set(item,kind,cw,ch,id,x,y,w,h,def)
    local parts=P.ensure(item,kind,cw,ch,def)
    local target=target(parts,id)
    if not target then return false end
    local m=P.toMille(x,y,w,h,cw,ch)
    m.w=clamp(m.w,1,P.UNIT); m.h=clamp(m.h,1,P.UNIT)
    m.x=clamp(m.x,0,P.UNIT-m.w); m.y=clamp(m.y,0,P.UNIT-m.h)
    target.x,target.y,target.w,target.h=m.x,m.y,m.w,m.h
    return true
end
function P.setHidden(item,kind,cw,ch,id,hide,def)
    local parts=P.ensure(item,kind,cw,ch,def)
    local t=type(id)~="number" and target(parts,id)
    if not t then return false end
    t.hide=hide and true or nil
    return true
end
function P.setAlign(item,kind,cw,ch,id,align,def)
    if not P.ALIGN[align] then return false end
    local parts=P.ensure(item,kind,cw,ch,def)
    local t=target(parts,id)
    if not t then return false end
    t.align=align
    return true
end
-- Hidden elements of an item (to show them again): names and "v1" ... for extra values.
function P.hidden(item)
    local list={}
    if type(item.parts)~="table" then return list end
    for id,r in pairs(item.parts) do
        if id~="labels" and id~="values" and id~="arrows" and type(r)=="table" and r.hide then list[#list+1]=id end
    end
    for i,r in ipairs(item.parts.values or {}) do if r.hide then list[#list+1]="v"..i end end
    table.sort(list)
    return list
end

-- Own text labels inside a block (plain text, no escape codes).
local function plain(v)
    if type(v)~="string" then return nil end
    v=v:gsub("^%s+",""):gsub("%s+$","")
    if v=="" or #v>P.MAX_LABEL_TEXT or v:find("|",1,true) or v:find("%c") then return nil end
    return v
end
P.plain=plain
function P.addLabel(item,kind,cw,ch,text,def)
    text=plain(text)
    if not text then return nil,"text" end
    local parts=P.ensure(item,kind,cw,ch,def)
    if #parts.labels>=P.MAX_LABELS then return nil,"full" end
    parts.labels[#parts.labels+1]={text=text,x=100,y=400,w=800,h=200,align="CENTER"}
    return #parts.labels
end
function P.setLabel(item,index,text)
    text=plain(text)
    local l=type(item.parts)=="table" and item.parts.labels and item.parts.labels[index]
    if not (l and text) then return false end
    l.text=text
    return true
end
function P.removeLabel(item,index)
    local labels=type(item.parts)=="table" and item.parts.labels
    if not (labels and labels[index]) then return false end
    table.remove(labels,index)
    return true
end
function P.addArrow(item,kind,w,h,def)
    local parts=P.ensure(item,kind,w,h,def)
    parts.arrows=parts.arrows or {}
    if #parts.arrows>=P.MAX_ARROWS then return nil end
    local index=#parts.arrows+1
    parts.arrows[index]={x=200,y=400,w=600,h=200,direction="right"}
    return index
end
function P.setArrow(item,index,direction)
    local a=item.parts and item.parts.arrows and item.parts.arrows[index]
    if not (a and DIRECTION[direction]) then return false end
    a.direction=direction
    return true
end
function P.removeArrow(item,index)
    local list=item.parts and item.parts.arrows
    if not (list and list[index]) then return false end
    table.remove(list,index)
    return true
end
function P.reset(item) item.parts=nil end
function P.setShape(item,shape)
    if not SHAPE[shape] then return false end
    item.shape=shape
    return true
end
function P.shapeOf(item,def)
    return P.validShape(item and item.shape) or P.validShape(def and def.shape) or "rect"
end

-- Clean copy for import and export (workspace/2); nil when the value is unusable.
local function rect(r)
    if type(r)~="table" then return nil end
    local x,y,w,h=int(r.x),int(r.y),int(r.w),int(r.h)
    if not (x and y and w and h) then return nil end
    w,h=clamp(w,1,P.UNIT),clamp(h,1,P.UNIT)
    return {x=clamp(x,0,P.UNIT-w),y=clamp(y,0,P.UNIT-h),w=w,h=h,
        align=P.ALIGN[r.align] and r.align or nil,hide=r.hide==true or nil}
end
function P.validate(parts)
    if type(parts)~="table" then return nil end
    local out={labels={}}
    for _,id in ipairs({"title","meta","value","chart","axis","caption","menu"}) do out[id]=rect(parts[id]) end
    if type(parts.values)=="table" then
        out.values={}
        for i=1,math.min(#parts.values,P.MAX_VALUES) do out.values[i]=rect(parts.values[i]) or {x=0,y=0,w=1000,h=1000,hide=true} end
    end
    if type(parts.labels)=="table" then
        for i=1,math.min(#parts.labels,P.MAX_LABELS) do
            local l=parts.labels[i]
            local r=rect(l)
            local text=type(l)=="table" and plain(l.text)
            if r and text then
                r.text=text
                r.color=ns.NexusLayout and ns.NexusLayout.hex(l.color) or nil
                r.hide=nil
                out.labels[#out.labels+1]=r
            end
        end
    end
    if type(parts.arrows)=="table" then
        out.arrows={}
        for i=1,math.min(#parts.arrows,P.MAX_ARROWS) do
            local a=parts.arrows[i]
            local r=rect(a)
            if r and DIRECTION[a.direction] then
                r.direction=a.direction
                r.color=ns.NexusLayout.hex(a.color)
                r.align,r.hide=nil,nil
                out.arrows[#out.arrows+1]=r
            end
        end
    end
    return out
end
function P.validShape(v) return SHAPE[v] and v or nil end
