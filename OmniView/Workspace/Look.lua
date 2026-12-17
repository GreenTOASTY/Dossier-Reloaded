local _,ns=...
-- Owner 16.12.2026: share only the colours or only the arrangement. "look/1" carries no components, no
-- filters and no recorded data: colours and shapes of elements, or the places of a workspace's pages.
--   {omniview="look/1", part="colors", name, elements={{kind,paint?,shape?,contour?,turn?},...}}
--   {omniview="look/1", part="layout", name, pages={{layout,items={{kind,pos?,free?,shape?,contour?,turn?},...}},...}}
local K={FORMAT="look/1",MAX_ELEMENTS=200}
ns.WorkspaceLook=K

local PAINT={"accent","text","background","border","colors"}
local function outlineOf(out,item,def)
    local P=ns.WorkspaceParts
    out.shape=P.validShape(item.shape) or def and P.validShape(def.shape) or nil
    if out.shape=="rect" then out.shape=nil end
    local turn=P.turnOf(item,def)
    out.turn=turn~=0 and turn or nil
    out.contour=out.shape=="free" and P.contourOf(item,def) or nil
    if out.shape=="free" and not out.contour then out.shape=nil end
    return out
end
-- What an element looks like now: the colours of its component with the player's own on top.
function K.ofItem(item)
    local def=ns.WorkspaceSpec.get(item.ref)
    local style,paint=def and type(def.style)=="table" and def.style or {},{}
    for _,key in ipairs(PAINT) do
        local v=item.paint and item.paint[key]
        if v==nil then v=style[key] end
        paint[key]=type(v)=="table" and ns.WorkspaceSpec.copy(v) or v
    end
    local out={kind=ns.WorkspaceLayout.kindOf(def),paint=ns.WorkspaceLayout.paint(paint)}
    if out.paint and next(out.paint)==nil then out.paint=nil end
    return outlineOf(out,item,def)
end
local function pagesOf(ws)
    local L,list=ns.WorkspaceLayout,{}
    for p,page in ipairs(L.pages(ws)) do list[p]={layout=page.layout,items=p==1 and (ws.items or {}) or L.itemsOf(ws,p)} end
    return list
end
function K.item(item,name)
    return {omniview=K.FORMAT,part="colors",name=ns.WorkspaceSpec.plain(name,40),elements={K.ofItem(item)}}
end
function K.workspace(ws,name,part)
    local Spec=ns.WorkspaceSpec
    Spec.items(ws)
    local out={omniview=K.FORMAT,part=part,name=Spec.plain(name,40)}
    if part=="colors" then
        out.elements={}
        for _,page in ipairs(pagesOf(ws)) do
            for _,it in ipairs(page.items) do if #out.elements<K.MAX_ELEMENTS then out.elements[#out.elements+1]=K.ofItem(it) end end
        end
        if #out.elements==0 then return nil end
        return out
    end
    out.pages={}
    for p,page in ipairs(pagesOf(ws)) do
        local items={}
        for i,it in ipairs(page.items) do
            local def=Spec.get(it.ref)
            items[i]=outlineOf({kind=ns.WorkspaceLayout.kindOf(def),pos=Spec.copy(it.pos),free=Spec.copy(it.free)},it,def)
        end
        out.pages[p]={layout=page.layout,items=items}
    end
    return out
end

local KIND={metric=true,line=true,table=true,timeline=true,map=true,timer=true,model=true,bar=true,list=true}
local function element(e)
    if type(e)~="table" then return nil end
    for k in pairs(e) do
        if not (k=="kind" or k=="paint" or k=="shape" or k=="contour" or k=="turn" or k=="pos" or k=="free") then return nil end
    end
    local out={kind=KIND[e.kind] and e.kind or "metric"}
    if e.paint~=nil then out.paint=ns.WorkspaceLayout.paint(e.paint); if not out.paint then return nil end end
    if e.shape~=nil and not ns.WorkspaceParts.validShape(e.shape) then return nil end
    return outlineOf(out,e)
end
local function rectangle(v)
    if type(v)~="table" then return nil end
    for _,k in ipairs({"x","y","w","h"}) do
        local n=v[k]
        if type(n)~="number" or n~=n or n<0 or n>100000 then return nil end
    end
    return {x=math.floor(v.x),y=math.floor(v.y),w=math.max(1,math.floor(v.w)),h=math.max(1,math.floor(v.h))}
end
-- Checked copy, or nil and the reason.
function K.validate(t)
    local L=ns.WorkspaceLayout
    if type(t)~="table" or t.omniview~=K.FORMAT then return nil,{{code="format"}} end
    for k in pairs(t) do
        if not (k=="omniview" or k=="part" or k=="name" or k=="elements" or k=="pages") then return nil,{{code="unknown-key",detail=tostring(k)}} end
    end
    local out={omniview=K.FORMAT,part=t.part,name=ns.WorkspaceSpec.plain(t.name,40)}
    if t.part=="colors" then
        if type(t.elements)~="table" or #t.elements<1 or #t.elements>K.MAX_ELEMENTS then return nil,{{code="look"}} end
        out.elements={}
        for i,e in ipairs(t.elements) do
            out.elements[i]=element(e)
            if not out.elements[i] then return nil,{{code="look",detail=tostring(i)}} end
        end
        return out
    elseif t.part~="layout" or type(t.pages)~="table" or #t.pages<1 or #t.pages>L.MAX_PAGES then return nil,{{code="look"}} end
    out.pages={}
    local total=0
    for p,page in ipairs(t.pages) do
        if type(page)~="table" or type(page.items)~="table" then return nil,{{code="look",detail=tostring(p)}} end
        total=total+#page.items
        if total>K.MAX_ELEMENTS then return nil,{{code="look"}} end
        local items={}
        for i,e in ipairs(page.items) do
            local clean=element(e)
            if not clean then return nil,{{code="look",detail=p.."/"..i}} end
            clean.pos,clean.free=rectangle(e.pos),L.freeRect(e.free)
            items[i]=clean
        end
        out.pages[p]={layout=page.layout=="canvas" and "canvas" or "grid",items=items}
    end
    return out
end

-- Pairs elements with those of the look: same kind of display first, then in order.
local function pairUp(items,kinds,wanted)
    local taken,result={},{}
    for pass=1,2 do
        for i in ipairs(items) do
            if not result[i] then
                for n,e in ipairs(wanted) do
                    if not taken[n] and (pass==2 or e.kind==kinds[i]) then taken[n]=true; result[i]=e; break end
                end
            end
        end
    end
    return result
end
local function kindsOf(items)
    local kinds={}
    for i,it in ipairs(items) do kinds[i]=ns.WorkspaceLayout.kindOf(ns.WorkspaceSpec.get(it.ref)) end
    return kinds
end
local function applyOutline(item,e)
    item.shape,item.contour,item.turn=e.shape or "rect",ns.WorkspaceSpec.copy(e.contour),e.turn
    if item.parts then item.parts.fitShape=nil end
end
-- A map cut keeps its own outline; the rest takes colours and shape.
function K.applyToItem(item,e)
    item.paint=ns.WorkspaceSpec.copy(e.paint)
    if not (ns.WorkspaceMapView and ns.WorkspaceMapView.cutOf and ns.WorkspaceMapView.cutOf(item)) then applyOutline(item,e) end
end
function K.apply(ws,look)
    local Spec,L=ns.WorkspaceSpec,ns.WorkspaceLayout
    Spec.items(ws)
    local pages=pagesOf(ws)
    if look.part=="colors" then
        for _,page in ipairs(pages) do
            local kinds=kindsOf(page.items)
            local matched=pairUp(page.items,kinds,look.elements)
            for i,it in ipairs(page.items) do
                K.applyToItem(it,matched[i] or look.elements[(i-1)%#look.elements+1])
            end
        end
        return true
    end
    for p,page in ipairs(pages) do
        local plan=look.pages[p]
        if plan then
            local kinds=kindsOf(page.items)
            local matched=pairUp(page.items,kinds,plan.items)
            local bottom=0
            for _,e in ipairs(plan.items) do if e.free then bottom=math.max(bottom,e.free.y+e.free.h) end end
            for i,it in ipairs(page.items) do
                local e=matched[i]
                it.pos=e and Spec.copy(e.pos) or nil
                if e then applyOutline(it,e) end
                if e and e.free then it.free=Spec.copy(e.free)
                elseif plan.layout=="canvas" then
                    local old=it.free or {w=300,h=160}
                    it.free={x=10,y=bottom+10,w=old.w,h=old.h}
                    bottom=bottom+10+old.h
                end
            end
            L.pages(ws)[p].layout=plan.layout
            local function kindOf(it) return L.kindOf(Spec.get(it.ref)) end
            L.ensure(page.items,kindOf)
            L.resolve(page.items)
        end
    end
    return true
end
