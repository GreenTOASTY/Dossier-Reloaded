local _,ns=...
-- the elements inside a block (owner 11.12.2026: "alle Elemente in diesen Bauklötzen sollen
-- verschiebbar und ebenso größenverstellbar sein", also deletable, switchable and fixable).
-- Pure data: an item keeps its own arrangement in item.parts, every rectangle in per mille (0-1000) of
-- the block's width and height, so a resized block keeps its arrangement. Without item.parts the
-- default arrangement below is used, computed from the block's pixel size.
--
-- item.parts = {title={x,y,w,h,hide,align}, meta=..., value=..., chart=..., caption=...,
--               labels={{text,x,y,w,h,color,align}, ...}}
-- item.shape = "rect" (default) | "round" | "diamond" | "triangle" | "hexagon" | "octagon" | "pentagon" | "star" | "shield" | "none"
-- Text size follows the height of an element's box, so resizing a box resizes its text.
local P={MAX_LABELS=8,MAX_LABEL_TEXT=120,MAX_VALUES=6,MAX_ARROWS=6,UNIT=1000,MAX_Z=ns.WorkspaceLayout.MAX_Z}
ns.WorkspaceParts=P

-- Elements per card kind (metric cards show a value, lists and bars a chart).
P.KINDS={metric={"title","meta","value","caption"},rows={"title","meta","chart","caption"},bars={"title","meta","chart","axis","caption"},
    line={"title","meta","chart","axis","caption"},table={"title","meta","chart","caption"},timeline={"title","meta","chart","axis","caption"},
    map={"title","meta","chart","caption"},pie={"title","meta","chart","caption"},timer={"title","meta","chart"},model={"title","meta","chart"},canvas={"chart"}}
P.TEXT={title=true,meta=true,period=true,viewType=true,value=true,caption=true}
for kind,ids in pairs(P.KINDS) do
    if kind~="canvas" then ids[#ids+1]="period"; ids[#ids+1]="viewType" end
end
P.SHAPES={"rect","round","diamond","triangle","hexagon","octagon","pentagon","star","shield","none"}
-- R4-25 shape library: filled outlines in 0..1 of the element (x right, y down), drawn as thin strips
P.POLYGONS={
    diamond={0.5,0,1,0.5,0.5,1,0,0.5},
    triangle={0.5,0, 1,1, 0,1},
    hexagon={0.25,0, 0.75,0, 1,0.5, 0.75,1, 0.25,1, 0,0.5},
    octagon={0.3,0, 0.7,0, 1,0.3, 1,0.7, 0.7,1, 0.3,1, 0,0.7, 0,0.3},
    pentagon={0.5,0, 1,0.38, 0.81,1, 0.19,1, 0,0.38},
    star={0.5,0, 0.62,0.35, 1,0.38, 0.69,0.6, 0.79,1, 0.5,0.77, 0.21,1, 0.31,0.6, 0,0.38, 0.38,0.35},
    shield={0,0, 1,0, 1,0.45, 0.85,0.75, 0.5,1, 0.15,0.75, 0,0.45},
}
local SHAPE={free=true}
for _,id in ipairs(P.SHAPES) do SHAPE[id]=true end
-- R4-142: the real outline of an element, whichever way its shape was chosen (0..1 of the element)
P.POLYGONS.rect={0,0, 1,0, 1,1, 0,1}
P.POLYGONS.round={}
for i=0,47 do
    local a=i*math.pi/24
    P.POLYGONS.round[2*i+1],P.POLYGONS.round[2*i+2]=0.5+0.5*math.cos(a),0.5+0.5*math.sin(a)
end
function P.turnOf(item,def)
    local v=type(item)=="table" and item.turn or nil
    if v==nil and type(def)=="table" then v=def.turn end
    v=type(v)=="number" and v==v and math.abs(v)<=36000 and math.floor(v+0.5)%360 or 0
    return v
end
function P.setTurn(item,degrees)
    if type(degrees)~="number" or degrees~=degrees or math.abs(degrees)>36000 then return false end
    item.turn=math.floor(degrees+0.5)%360
    return true
end
-- the hand-drawn contour of an element (shape "free"), checked
function P.contourOf(item,def)
    local F=ns.WorkspaceFreeform
    return F and (F.valid(type(item)=="table" and item.contour) or F.valid(type(def)=="table" and def.contour)) or nil
end
-- Outline in pixels of the w x h element, or nil when it is the plain upright rectangle (or has no surface).
function P.outline(item,def,style,w,h)
    local shape=P.shapeOf(item,def)
    local turn=P.turnOf(item,def)
    if shape=="none" then return nil end
    local poly
    if style and style.outline then
        poly={}
        for i,p in ipairs(style.outline) do poly[2*i-1],poly[2*i]=p[1]/1000,p[2]/1000 end
    elseif shape=="free" then poly=P.contourOf(item,def) or P.POLYGONS.rect
    else poly=P.POLYGONS[shape] end
    if not poly or poly==P.POLYGONS.rect and turn==0 then return nil end
    return ns.WorkspaceFreeform.pixels(poly,w,h,turn)
end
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
-- QA-081: above a comfortable size everything grows with the element, instead of small letters in a large frame
P.COMFORT={metric={240,120},other={460,340}}
local function plainDefaults(kind,w,h)
    local list={}
    local function put(id,x,y,bw,bh,align) list[id]={x=x,y=y,w=math.max(1,bw),h=math.max(1,bh),align=align} end
    -- R4-47: a free surface fills the whole element
    -- owner 13.12.2026: the menu dots belong to every element; without them editing a free surface failed
    -- on every frame of a drag (Parts.lua "menu" nil, a storm of errors)
    if kind=="canvas" then
        put("chart",0,0,w,h)
        put("menu",math.max(0,w-25),math.min(4,math.max(0,h-12)),math.min(22,w),math.min(17,h))
        return list
    end
    if kind=="metric" then
        if (w<70 and h<92) or (h<36 and w<150) then
            put("value",2,2,w-4,h-4,"CENTER")
        elseif h<92 then
            if w>=150 then
                put("title",8,4,w*0.55-8,math.min(15,h*0.4),"LEFT")
                -- QA-081: a number per hour without its period was read as the current rate
                if h>=40 then put("period",8,math.min(22,h*0.4+6),w*0.4-8,12,"LEFT") end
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
        if (kind=="timer" or kind=="model") and w>=130 and h>=116 then
            put("title",10,8,w-40,15,"LEFT")
            put("meta",10,25,w-20,13,"LEFT")
            put("chart",10,44,w-20,h-48)
            put("menu",math.max(0,w-25),4,22,17)
            return list
        end
        local axis=kind=="bars" or kind=="line" or kind=="timeline"
        local room=h-44-26-(axis and 14 or 0)
        -- owner 13.12.2026: the labels no longer squeeze the chart flat (a map stopped shrinking and was
        -- cut off): with little room only the title stays, with even less the chart takes the whole card
        if w<90 or h<60 or (room<math.max(40,h*0.45) and h<80) then
            put("chart",2,2,w-4,h-4)
        elseif room<math.max(40,h*0.45) then
            put("title",8,4,w-34,14,"LEFT")
            put("chart",4,22,w-8,h-26)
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

function P.defaults(kind,w,h)
    if kind=="canvas" then return plainDefaults(kind,w,h) end
    local base=P.COMFORT[kind] or P.COMFORT.other
    local k=math.max(1,math.min(4,math.min(w/base[1],h/base[2])))
    local list=plainDefaults(kind,w/k,h/k)
    if k==1 then return list end
    for id,r in pairs(list) do
        if id=="menu" then r.x,r.y=math.max(0,w-25),4
        else r.x,r.y,r.w,r.h=r.x*k,r.y*k,r.w*k,r.h*k end
    end
    return list
end

-- Extra values of a component/2 definition ("v1", "v2" ...): formula and colour come from the
-- definition, the item may only move, resize, align or hide them (item.parts.values[i]).
local function valueIndex(id) return type(id)=="string" and tonumber(id:match("^v(%d+)$")) or nil end
P.valueIndex=valueIndex
function P.arrowIndex(id) return type(id)=="string" and tonumber(id:match("^a(%d+)$")) or nil end
local function defParts(def) return type(def)=="table" and type(def.parts)=="table" and def.parts or nil end
-- Background artwork follows the canvas. Each independent shape or functional piece
-- has a placement in item.parts.pieces[index], per mille of the element.
P.PIECES={text=true,value=true,chart=true,checklist=true,table=true,sheet=true,control=true}
function P.pieceIndex(id) return type(id)=="string" and tonumber(id:match("^p(%d+)$")) or nil end
function P.editablePiece(piece)
    return P.PIECES[piece.type] or piece.type=="shape" and piece.role=="shape"
end
local function canvasItems(def)
    return type(def)=="table" and def.view=="canvas" and type(def.canvas)=="table" and type(def.canvas.items)=="table" and def.canvas.items or nil
end
local function ensurePieces(parts,def)
    local items=canvasItems(def)
    if not items then return end
    parts.pieces=type(parts.pieces)=="table" and parts.pieces or {}
    for i,piece in ipairs(items) do
        if P.editablePiece(piece) and type(parts.pieces[i])~="table" then
            parts.pieces[i]=ns.WorkspaceCanvas.pieceRect(piece)
        end
    end
end
local function resolvePieces(out,item,def,w,h)
    out.pieces={}
    local items=canvasItems(def)
    if not items then return end
    local stored=type(item)=="table" and type(item.parts)=="table" and item.parts or defParts(def)
    local own=stored and stored.pieces or {}
    for i,piece in ipairs(items) do
        if P.editablePiece(piece) then
            local r=type(own[i])=="table" and own[i] or ns.WorkspaceCanvas.pieceRect(piece)
            local x,y,bw,bh=P.toPixels(r,w,h)
            out.pieces[i]={x=x,y=y,w=bw,h=bh,align=r.align,color=r.color,bg=r.bg,bgHidden=r.bgHidden,hide=r.hide==true or r.deleted==true,type=piece.type,z=r.z,fontSize=r.fontSize}
        end
    end
    local alpha=stored and stored.bgAlpha
    out.bgAlpha=type(alpha)=="number" and alpha or 100
end
local function resolveValues(out,item,def,w,h)
    local dp=defParts(def)
    for i,v in ipairs(dp and dp.values or {}) do
        local own=type(item)=="table" and type(item.parts)=="table" and type(item.parts.values)=="table" and item.parts.values[i]
        local r=type(own)=="table" and own or v
        local x,y,bw,bh=P.toPixels(r,w,h)
        out.values[i]={x=x,y=y,w=bw,h=bh,align=r.align or v.align or "CENTER",hide=r.hide==true or r.deleted==true,color=r.color or v.color,bg=r.bg,bgHidden=r.bgHidden,z=r.z,fontSize=r.fontSize,rot=r.rot}
    end
end
-- QA-076 (owner 16.12.2026): period and kind are always two parts of their own. Older elements and
-- definitions with one common line ("meta") are divided while they are read.
P.META_SPLIT=0.58
local function splitMeta(out,unit)
    local meta=out.meta
    if unit and out.period and not out.viewType then out.viewType={x=20,y=20,w=600,h=200,hide=true} end
    if type(meta)~="table" or out.period or out.viewType then return end
    local period,viewType={},{}
    for k,v in pairs(meta) do period[k],viewType[k]=v,v end
    local first=meta.w*P.META_SPLIT
    if unit then first=math.max(1,math.min(meta.w-1,math.floor(first+0.5))) end
    if meta.w<2 then first=meta.w end
    period.w=first
    viewType.x,viewType.w=meta.x+first,math.max(1,meta.w-first)
    if unit and viewType.x+viewType.w>P.UNIT then viewType.x=P.UNIT-viewType.w end
    out.period,out.viewType=period,viewType
    if unit then meta.hide,meta.deleted=true,nil else out.meta=nil end
end
-- Resolved arrangement for drawing: {id={x,y,w,h (pixels),align,hide}} plus labels and values.
-- Order: the item's own arrangement, else the definition's (component/2), else the defaults.
function P.resolve(item,kind,w,h,def)
    local stored=type(item)=="table" and type(item.parts)=="table" and item.parts or defParts(def)
    local out={labels={},values={},arrows={},bgHidden=stored and stored.bgHidden==true}
    resolveValues(out,item,def,w,h)
    resolvePieces(out,item,def,w,h)
    if not stored then
        for id,r in pairs(P.defaults(kind,w,h)) do out[id]={x=r.x,y=r.y,w=r.w,h=r.h,align=r.align} end
        splitMeta(out)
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
            out[id]={x=x,y=y,w=bw,h=bh,align=r.align,color=r.color,bg=r.bg,bgHidden=r.bgHidden,hide=r.hide==true or r.deleted==true,z=r.z,fontSize=r.fontSize,rot=r.rot}
        else
            out[id]=kind=="canvas" and id=="chart" and defaultLayout.chart or defaults[id]
        end
    end
    for i,l in ipairs(stored.labels or {}) do
        local x,y,bw,bh=P.toPixels(l,w,h)
        out.labels[i]={x=x,y=y,w=bw,h=bh,align=l.align,text=l.text,color=l.color,bg=l.bg,bgHidden=l.bgHidden,z=l.z,icon=l.icon,fontSize=l.fontSize,rot=l.rot}
    end
    for i,a in ipairs(stored.arrows or {}) do
        local x,y,bw,bh=P.toPixels(a,w,h)
        out.arrows[i]={x=x,y=y,w=bw,h=bh,direction=a.direction,color=a.color,z=a.z,rot=a.rot}
    end
    splitMeta(out)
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
    return {x=r.x,y=r.y,w=r.w,h=r.h,align=r.align,hide=r.hide,deleted=r.deleted,text=r.text,color=r.color,bg=r.bg,bgHidden=r.bgHidden,direction=r.direction,z=r.z,icon=r.icon,fontSize=r.fontSize,rot=r.rot}
end
function P.ensure(item,kind,w,h,def)
    local dp=defParts(def)
    if type(item.parts)=="table" then
        local parts=item.parts
        parts.labels=parts.labels or {}
        ensurePieces(parts,def)
        if kind=="canvas" and not parts.chart then
            parts.chart=rectCopy(dp and dp.chart) or {x=0,y=0,w=P.UNIT,h=P.UNIT}
        end
        if not parts.menu then
            local r=P.defaults(kind,w,h).menu or {x=math.max(0,w-25),y=4,w=22,h=17}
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
        splitMeta(parts,true)
        return parts
    end
    local parts={labels={},values={},arrows={}}
    if dp then
        if dp.pieces then
            parts.pieces={}
            for i,r in pairs(dp.pieces) do parts.pieces[i]=rectCopy(r) end
        end
        parts.bgAlpha=dp.bgAlpha
        parts.bgHidden=dp.bgHidden
        parts.fitShape=dp.fitShape
        for i,l in ipairs(dp.labels or {}) do parts.labels[i]=rectCopy(l) end
        for i,v in ipairs(dp.values or {}) do
            local r=rectCopy(v)
            r.color=nil
            parts.values[i]=r
        end
        for i,a in ipairs(dp.arrows or {}) do parts.arrows[i]=rectCopy(a) end
    end
    ensurePieces(parts,def)
    local defaults=P.defaults(kind,w,h)
    local menu=defaults.menu or {x=math.max(0,w-25),y=4,w=22,h=17}
    parts.menu=rectCopy(dp and dp.menu) or P.toMille(menu.x,menu.y,menu.w,menu.h,w,h)
    for _,id in ipairs(P.KINDS[kind] or P.KINDS.metric) do
        local r=defaults[id]
        if dp and dp[id] then
            parts[id]=rectCopy(dp[id])
        elseif r then
            local m=P.toMille(r.x,r.y,r.w,r.h,w,h)
            m.align=r.align
            parts[id]=m
        elseif id~="period" and id~="viewType" then
            -- not shown by default at this size: kept hidden in the top left, the player can show it
            parts[id]={x=20,y=20,w=600,h=200,hide=true}
        end
    end
    splitMeta(parts,true)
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
    local piece=P.pieceIndex(id)
    if piece then return parts.pieces and parts.pieces[piece] end
    return parts[id]
end
P.get=target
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
function P.setDeleted(item,kind,w,h,id,deleted,def)
    local rect=target(P.ensure(item,kind,w,h,def),id)
    if not rect then return false end
    rect.deleted,rect.hide=deleted and true or nil,nil
    return true
end
function P.toggleBackground(item,kind,w,h,id,def)
    local parts=P.ensure(item,kind,w,h,def)
    local scope=parts
    if id then scope=target(parts,id) end
    if not scope then return false end
    scope.bgHidden=not scope.bgHidden or nil
    return true
end
local function validFont(n)
    return type(n)=="number" and n>=6 and n<=96 and n==math.floor(n)
end
function P.setFontSize(item,kind,w,h,id,size,def)
    if size~=nil and not validFont(size) then return false end
    if not (P.TEXT[id] or type(id)=="number" or valueIndex(id) or P.pieceIndex(id)) then return false end
    local r=target(P.ensure(item,kind,w,h,def),id)
    if not r or r.icon then return false end
    r.fontSize=size
    return true
end
function P.setColor(item,kind,w,h,id,key,hex,def)
    if key~="color" and key~="bg" then return false end
    if hex~=nil and not ns.WorkspaceLayout.hex(hex) then return false end
    local r=target(P.ensure(item,kind,w,h,def),id)
    if not r then return false end
    r[key]=hex
    return true
end
function P.canRotate(id)
    return P.TEXT[id] or type(id)=="number" or valueIndex(id) or P.arrowIndex(id)
end
function P.setRotation(item,kind,w,h,id,degrees,def)
    if not P.canRotate(id) or type(degrees)~="number" or degrees~=degrees or math.abs(degrees)>36000 then return false end
    local r=target(P.ensure(item,kind,w,h,def),id)
    if not r then return false end
    local value=math.floor(degrees+0.5)%360
    r.rot=value~=0 and value or nil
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
-- Unset or equal z uses the built-in order: chart and axis first, then the remaining parts.
function P.ids(kind,resolved)
    local ids={}
    local function add(id)
        local r=target(resolved,id)
        if r and not r.hide then ids[#ids+1]=id end
    end
    local builtins=P.KINDS[kind] or P.KINDS.metric
    add("chart")
    add("axis")
    local pieces=resolved.pieces or {}
    for i=1,ns.WorkspaceCanvas.MAX_ITEMS do
        if pieces[i] and pieces[i].type=="shape" then add("p"..i) end
    end
    for _,id in ipairs(builtins) do if id~="chart" and id~="axis" then add(id) end end
    for i in ipairs(resolved.labels) do add(i) end
    for i in ipairs(resolved.values) do add("v"..i) end
    for i in ipairs(resolved.arrows) do add("a"..i) end
    for i=1,ns.WorkspaceCanvas.MAX_ITEMS do
        if pieces[i] and pieces[i].type~="shape" then add("p"..i) end
    end
    return ids
end
local function zOf(resolved,id)
    local r=target(resolved,id)
    return r and r.z or 0
end
function P.ranks(resolved,ids)
    local ordered=ns.WorkspaceLayout.stackOrder(ids,function(id) return zOf(resolved,id) end)
    local ranks={}
    for n,i in ipairs(ordered) do ranks[ids[i]]=n-1 end
    return ranks
end
P.LAYER_MOVES=ns.WorkspaceLayout.LAYER_MOVES
function P.moveLayer(item,kind,cw,ch,id,how,def)
    local resolved=P.resolve(item,kind,cw,ch,def)
    local ids=P.ids(kind,resolved)
    for i,current in ipairs(ids) do
        if id==current then
            local parts=P.ensure(item,kind,cw,ch,def)
            return ns.WorkspaceLayout.restack(ids,function(key) return zOf(resolved,key) end,
                function(key,z) target(parts,key).z=z end,i,how)
        end
    end
    return false
end

-- Two levels per part, one for its contents and one for a button or editor handle.
local maxParts=math.max(ns.WorkspaceCanvas.MAX_ITEMS+1,#P.KINDS.bars)+P.MAX_LABELS+P.MAX_VALUES+P.MAX_ARROWS
P.MENU_LEVEL=4+2*maxParts
P.HIT_LEVEL=P.MENU_LEVEL+3
P.GRIP_LEVEL=P.HIT_LEVEL+2*maxParts+2
function P.level(card,ranks,id)
    return (card:GetFrameLevel() or 1)+4+2*(ranks[id] or 0)
end
-- Hidden elements of an item (to show them again): names and "v1" ... for extra values.
function P.hidden(item)
    local list={}
    if type(item.parts)~="table" then return list end
    for id,r in pairs(item.parts) do
        if id~="labels" and id~="values" and id~="arrows" and id~="meta" and type(r)=="table" and r.hide then list[#list+1]=id end
    end
    for i,r in ipairs(item.parts.values or {}) do if r.hide then list[#list+1]="v"..i end end
    for i,r in pairs(type(item.parts.pieces)=="table" and item.parts.pieces or {}) do if type(r)=="table" and r.hide then list[#list+1]="p"..i end end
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
local function validIcon(name)
    for _,key in ipairs(ns.WorkspaceLayout.ICONS) do if key==name then return true end end
end
function P.addIcon(item,kind,w,h,name,def)
    if not validIcon(name) then return nil end
    local list=P.ensure(item,kind,w,h,def).labels
    if #list>=P.MAX_LABELS then return nil end
    list[#list+1]={icon=name,x=400,y=400,w=200,h=200}
    P.moveLayer(item,kind,w,h,#list,"front",def)  -- R4-70: new parts in front
    return #list
end
function P.addLabel(item,kind,cw,ch,text,def)
    text=plain(text)
    if not text then return nil,"text" end
    local parts=P.ensure(item,kind,cw,ch,def)
    if #parts.labels>=P.MAX_LABELS then return nil,"full" end
    parts.labels[#parts.labels+1]={text=text,x=100,y=400,w=800,h=200,align="CENTER"}
    P.moveLayer(item,kind,cw,ch,#parts.labels,"front",def)  -- R4-70
    return #parts.labels
end
function P.setLabel(item,index,text)
    text=plain(text)
    local l=type(item.parts)=="table" and item.parts.labels and item.parts.labels[index]
    if not (l and not l.icon and text) then return false end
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
    P.moveLayer(item,kind,w,h,"a"..index,"front",def)  -- R4-70
    return index
end
function P.setArrow(item,index,direction)
    local a=item.parts and item.parts.arrows and item.parts.arrows[index]
    if not (a and DIRECTION[direction]) then return false end
    a.direction,a.rot=direction,nil
    return true
end
function P.removeArrow(item,index)
    local list=item.parts and item.parts.arrows
    if not (list and list[index]) then return false end
    table.remove(list,index)
    return true
end
function P.reset(item) item.parts=nil end
-- R4-54: opacity of a free surface's background in percent (20-100); the building blocks stay opaque
P.BG_ALPHAS={100,80,60,40,20}
function P.setBackgroundAlpha(item,kind,w,h,percent,def)
    if type(percent)~="number" or percent<20 or percent>100 or percent%1~=0 then return false end
    local parts=P.ensure(item,kind,w,h,def)
    parts.bgAlpha=percent~=100 and percent or nil
    return true
end
local SHAPE_INSETS={
    round={160,160,680,680},diamond={270,270,460,460},triangle={325,400,350,490},
    hexagon={170,200,660,600},octagon={170,170,660,660},pentagon={240,230,520,540},
    star={370,365,260,265},shield={230,190,540,470},
}
function P.shapeArea(shape,w,h)
    local r=SHAPE_INSETS[shape] or {0,0,P.UNIT,P.UNIT}
    return r[1]*w/P.UNIT,r[2]*h/P.UNIT,r[3]*w/P.UNIT,r[4]*h/P.UNIT
end
function P.reflowShape(item,kind,w,h,shape,def)
    local parts=P.ensure(item,kind,w,h,def)
    local sx,sy,sw,sh=P.shapeArea(parts.fitShape,P.UNIT,P.UNIT)
    local tx,ty,tw,th=P.shapeArea(shape,P.UNIT,P.UNIT)
    local function fit(rect)
        if not rect then return end
        local bw=clamp(int(rect.w*tw/sw),1,tw)
        local bh=clamp(int(rect.h*th/sh),1,th)
        rect.x=clamp(tx+int((rect.x-sx)*tw/sw),tx,tx+tw-bw)
        rect.y=clamp(ty+int((rect.y-sy)*th/sh),ty,ty+th-bh)
        rect.w,rect.h=bw,bh
    end
    for _,id in ipairs(P.KINDS[kind] or {}) do
        if not (kind=="canvas" and id=="chart") then fit(parts[id]) end
    end
    for _,list in ipairs({parts.labels or {},parts.arrows or {},parts.values or {},parts.pieces or {}}) do
        for _,rect in pairs(list) do fit(rect) end
    end
    parts.fitShape=SHAPE_INSETS[shape] and shape or nil
    return P.setShape(item,shape)
end
function P.setShape(item,shape)
    if not SHAPE[shape] then return false end
    item.shape=shape
    return true
end
function P.shapeOf(item,def)
    return P.validShape(item and item.shape) or P.validShape(def and def.shape) or (def and def.view=="canvas" and "none") or "rect"
end

-- Clean copy for import and export (workspace/2); nil when the value is unusable.
local function rect(r)
    if type(r)~="table" then return nil end
    local x,y,w,h=int(r.x),int(r.y),int(r.w),int(r.h)
    if not (x and y and w and h) then return nil end
    w,h=clamp(w,1,P.UNIT),clamp(h,1,P.UNIT)
    if r.fontSize~=nil and not validFont(r.fontSize) then return nil end
    if (r.color~=nil and not ns.WorkspaceLayout.hex(r.color)) or (r.bg~=nil and not ns.WorkspaceLayout.hex(r.bg)) then return nil end
    if r.rot~=nil and (type(r.rot)~="number" or r.rot<0 or r.rot>=360 or r.rot%1~=0) then return nil end
    local z=int(r.z)
    return {x=clamp(x,0,P.UNIT-w),y=clamp(y,0,P.UNIT-h),w=w,h=h,
        color=ns.WorkspaceLayout.hex(r.color),bg=ns.WorkspaceLayout.hex(r.bg),bgHidden=r.bgHidden==true or nil,fontSize=r.fontSize,rot=r.rot,align=P.ALIGN[r.align] and r.align or nil,hide=r.hide==true or nil,deleted=r.deleted==true or nil,z=z and z~=0 and clamp(z,-P.MAX_Z,P.MAX_Z) or nil}
end
function P.validate(parts)
    if type(parts)~="table" then return nil end
    local out={labels={},bgHidden=parts.bgHidden==true or nil,fitShape=P.validShape(parts.fitShape)}
    for _,id in ipairs({"title","meta","period","viewType","value","chart","axis","caption","menu"}) do out[id]=rect(parts[id]) end
    if type(parts.values)=="table" then
        out.values={}
        for i=1,math.min(#parts.values,P.MAX_VALUES) do out.values[i]=rect(parts.values[i]) or {x=0,y=0,w=1000,h=1000,hide=true} end
    end
    if type(parts.labels)=="table" then
        for i=1,math.min(#parts.labels,P.MAX_LABELS) do
            local l=parts.labels[i]
            local r=rect(l)
            local text=type(l)=="table" and plain(l.text)
            if r and validIcon(l.icon) and l.text==nil and not r.fontSize then
                r.icon=l.icon
                r.hide,r.align=nil,nil
                out.labels[#out.labels+1]=r
            elseif r and text and l.icon==nil then
                r.text=text
                r.color=ns.WorkspaceLayout and ns.WorkspaceLayout.hex(l.color) or nil
                r.hide=nil
                out.labels[#out.labels+1]=r
            end
        end
    end
    if type(parts.pieces)=="table" then
        out.pieces={}
        for i,r in pairs(parts.pieces) do
            -- Sparse indices (background shapes have no rectangles) are JSON object keys.
            local n=tonumber(i)
            if n and n>=1 and n<=ns.WorkspaceCanvas.MAX_ITEMS and n%1==0 then out.pieces[n]=rect(r) end
        end
    end
    if type(parts.bgAlpha)=="number" and parts.bgAlpha>=20 and parts.bgAlpha<100 and parts.bgAlpha%1==0 then out.bgAlpha=parts.bgAlpha end
    if type(parts.arrows)=="table" then
        out.arrows={}
        for i=1,math.min(#parts.arrows,P.MAX_ARROWS) do
            local a=parts.arrows[i]
            local r=rect(a)
            if r and DIRECTION[a.direction] then
                r.direction=a.direction
                r.color=ns.WorkspaceLayout.hex(a.color)
                r.align,r.hide=nil,nil
                out.arrows[#out.arrows+1]=r
            end
        end
    end
    return out
end
function P.validShape(v) return SHAPE[v] and v or nil end
