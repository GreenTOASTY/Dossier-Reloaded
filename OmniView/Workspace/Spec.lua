local _,ns=...
-- OmniView Component Specification v1. A component is a declarative definition (JSON text
-- or the same table in Lua): title, view, and either a formula (one value) or a grouped query (rows).
-- Definitions come from the built-in library, the player's own library or an import (for example
-- written by an AI from S.describe()). Every definition passes S.validate before it is stored or shown:
-- whitelisted keys only, plain text without escape codes, formulas and queries checked by WorkspaceQuery
-- (fields, operators, units, size, depth, cycles). Nothing in a definition is ever executed.
--
--   {"omniview": "component/1", "id": "gold-per-hour", "title": "Gold/h", "view": "metric",
--    "formula": {"op": "per_hour", "args": [{"query": {"source": "money",
--                "measure": {"agg": "sum", "field": "amount"}}}]}}
--   {"omniview": "package/1", "name": "...", "components": [ ...components... ]}
local S={FORMAT="component/1",FORMAT2="component/2",PACKAGE="package/1",MAX_TITLE=40,MAX_TEXT=200,MAX_PACKAGE=24,MAX_LIBRARY=200}
-- M4e component/2 = component/1 plus "shape" and "parts": the arrangement of the block's elements in
-- per mille, own labels and up to WorkspaceParts.MAX_VALUES further values with their own formula (owner 11.12.2026:
-- the rules should allow any block, several labels and values, a chart, arrows). component/1 stays valid.
ns.WorkspaceSpec=S

S.VIEWS={metric=true,list=true,bar=true,line=true,table=true,timeline=true,map=true,heatmap=true,histogram=true,scatter=true,boxplot=true,sankey=true,network=true,pie=true,canvas=true,timer=true,model=true}
-- M5: card kind of a view (UI/WorkspacePages.lua builds one frame type per kind)
S.CARD_KINDS={metric="metric",list="rows",bar="bars",line="line",table="table",timeline="timeline",map="map",heatmap="map",histogram="bars",scatter="line",boxplot="line",sankey="line",network="line",pie="pie",canvas="canvas",timer="timer",model="model"}
function S.cardKind(def) return def and S.CARD_KINDS[def.view] or "metric" end
S.UNITS={count=true,number=true,ratio=true,map=true,copper=true,["copper/h"]=true,["copper/count"]=true,xp=true,["xp/count"]=true,["xp/h"]=true,seconds=true,["count/h"]=true}
S.LABELS={cause=true}
local KEYS={omniview=true,id=true,title=true,view=true,formula=true,defs=true,query=true,unit=true,
    caption=true,range=true,labels=true,description=true,style=true}
local KEYS2={network=true,flows=true,axes=true,parts=true,shape=true,turn=true,contour=true,scope=true,route=true,layer=true,liveMap=true,mapLayers=true,mapCut=true,cells=true,canvas=true,timer=true,model=true,rules=true,visible=true,interaction=true}
-- R4-08: what a player can ask their AI for: colours, bar width and gap, line width, values on bars
local STYLE={border="color",borderWidth={1,8},cornerRadius={0,24},outline="polygon",accent="color",text="color",background="color",colors="colors",barWidth={2,48},barGap={0,20},lineWidth={1,6},valueLabels="bool",durationClock="bool"}
S.STYLE=STYLE

local function plain(v,max)
    if type(v)~="string" then return nil end
    v=v:gsub("^%s+",""):gsub("%s+$","")
    if v=="" or #v>max then return nil end
    -- no escape sequences (colors, textures, links) and no control characters
    if v:find("|",1,true) or v:find("%c") then return nil end
    return v
end
S.plain=plain

local function copy(v,depth)
    depth=depth or 0
    if type(v)~="table" or depth>20 then return v end
    local out={}
    for k,x in pairs(v) do out[k]=copy(x,depth+1) end
    return out
end
S.copy=copy

local function isList(list)
    if type(list)~="table" then return false end
    for i in pairs(list) do
        if type(i)~="number" or i%1~=0 or i<1 or i>#list then return false end
    end
    for i=1,#list do if list[i]==nil then return false end end
    return true
end

-- R4-32 (owner 13.12.2026): a map component can bring its own cut, so an AI can build "only the
-- Valley of Strength, with my live trail" or work on an existing cut. {map=uiMapID} plus either
-- "outline" (flat x,y list 0..1, like the scissors store it) or "box" [x1,y1,x2,y2] in the game's map
-- coordinates 0..100 (as /way shows them); neither = the whole map. Returns {map,outline} or nil.
function S.mapCut(v)
    if type(v)~="table" then return nil end
    for k in pairs(v) do if k~="map" and k~="outline" and k~="box" then return nil end end
    local map=v.map
    if type(map)~="number" or map%1~=0 or map<1 or map>=2^31 then return nil end
    local F=ns.WorkspaceFreeform
    if v.outline~=nil and v.box~=nil then return nil end
    local outline
    if v.outline~=nil then
        outline=isList(v.outline) and F.valid(v.outline)
    else
        local box=v.box or {0,0,100,100}
        if not (isList(box) and #box==4) then return nil end
        for i=1,4 do if type(box[i])~="number" or box[i]~=box[i] or box[i]<0 or box[i]>100 then return nil end end
        local x1,y1,x2,y2=math.min(box[1],box[3])/100,math.min(box[2],box[4])/100,math.max(box[1],box[3])/100,math.max(box[2],box[4])/100
        -- at least one coordinate unit wide and high (a line is no area)
        if x2-x1<0.01 or y2-y1<0.01 then return nil end
        outline=F.valid({x1,y1,x2,y1,x2,y2,x1,y2})
    end
    if not outline then return nil end
    return {map=map,outline=outline}
end

-- Validates one component. Returns a clean copy, or nil and a list of {code, detail}.
function S.validate(def)
    local errors={}
    local function err(code,detail) errors[#errors+1]={code=code,detail=detail} end
    if type(def)~="table" then return nil,{{code="not-object"}} end
    local v2=def.omniview==S.FORMAT2
    for k in pairs(def) do if not (KEYS[k] or (v2 and KEYS2[k])) then err("unknown-key",tostring(k)) end end
    if def.omniview~=S.FORMAT and not v2 then err("format",tostring(def.omniview)) end
    if type(def.id)~="string" or not def.id:find("^[a-z0-9][a-z0-9_%-]*$") or #def.id>40 then err("id",tostring(def.id)) end
    local title=plain(def.title,S.MAX_TITLE)
    if not title then err("title") end
    if not S.VIEWS[def.view] then err("view",tostring(def.view)) end
    for _,k in ipairs({"caption","description"}) do
        if def[k]~=nil and not plain(def[k],S.MAX_TEXT) then err("text",k) end
    end
    if def.unit~=nil and not S.UNITS[def.unit] then err("unit",tostring(def.unit)) end
    if def.labels~=nil and not S.LABELS[def.labels] then err("labels",tostring(def.labels)) end
    local Q=ns.WorkspaceQuery
    if def.range~=nil then
        local ok,why=Q.checkRange(def.range)
        if not ok then err("range",why) end
    end
    if def.style~=nil then
        if type(def.style)~="table" then err("style") else
            for k,v in pairs(def.style) do
                local kind=STYLE[k]
                local valid=function(c) return type(c)=="string" and c:match("^#%x%x%x%x%x%x$")~=nil end
                if not kind then err("style",tostring(k))
                elseif kind=="color" and not (valid and valid(v)) then err("style",k)
                elseif kind=="bool" and type(v)~="boolean" then err("style",k)
                elseif kind=="polygon" then
                    local ok=isList(v) and #v>=3 and #v<=16 and not def.style.cornerRadius
                    local area=0
                    if ok then
                        for i,p in ipairs(v) do
                            if not isList(p) or #p~=2 then ok=false; break end
                            for _,n in ipairs(p) do
                                if type(n)~="number" or n<0 or n>1000 or n~=math.floor(n) then ok=false; break end
                            end
                            if not ok then break end
                            if i>1 then
                                local prev=v[i-1]
                                if p[1]==prev[1] and p[2]==prev[2] then ok=false; break end
                                area=area+prev[1]*p[2]-prev[2]*p[1]
                            end
                        end
                    end
                    if ok then
                        local a,b=v[#v],v[1]
                        ok=(a[1]~=b[1] or a[2]~=b[2]) and area+a[1]*b[2]-a[2]*b[1]~=0
                    end
                    if not ok then err("style",k) end
                elseif kind=="colors" then
                    local ok=type(v)=="table" and #v>=1 and #v<=12
                    if ok then for i=1,#v do if not (valid and valid(v[i])) then ok=false end end end
                    if ok then for key in pairs(v) do if type(key)~="number" then ok=false end end end
                    if not ok then err("style",k) end
                elseif type(kind)=="table" and not (type(v)=="number" and v==math.floor(v) and v>=kind[1] and v<=kind[2]) then err("style",k) end
            end
        end
    end
    local unit
    if def.view=="metric" then
        if def.query~=nil then err("metric-query") end
        if def.defs~=nil then
            if type(def.defs)~="table" then err("defs") else
                local n=0
                for k in pairs(def.defs) do
                    n=n+1
                    if type(k)~="string" or not k:find("^[%a_][%w_]*$") then err("defs",tostring(k)) end
                end
                if n>16 then err("defs","count") end
            end
        end
        if def.formula==nil then err("formula","missing") else
            local u,why=Q.check(def.formula,type(def.defs)=="table" and def.defs or nil)
            if not u then err("formula",why) end
            if u and not S.UNITS[u] and def.unit==nil then err("unit",u) end
            unit=u
        end
    elseif def.view=="sankey" or def.view=="network" then
        if not v2 then err("view","component/2") end
        if def.formula~=nil or def.defs~=nil or def.query~=nil then err("rows-formula") end
        if not isList(def.flows) or #def.flows<1 or #def.flows>6 then err("query","flow-count")
        else
            for _,flow in ipairs(def.flows) do
                local u,why=Q.checkFlow(flow)
                if not u then err("query",why)
                elseif def.view=="network" and flow.stage~=1 then err("query","flow-endpoint")
                elseif unit and u~=unit then err("unit",u)
                else unit=u end
            end
        end
    elseif def.view=="boxplot" then
        if not v2 then err("view","component/2") end
        if def.formula~=nil or def.defs~=nil then err("rows-formula") end
        local u,why=Q.checkBoxplot(def.query)
        if not u then err("query",why) end
        unit=u
    elseif def.view=="scatter" then
        if not v2 then err("view","component/2") end
        if def.formula~=nil or def.defs~=nil then err("rows-formula") end
        local units,why=Q.checkScatter(def.query,def.axes)
        if not units then err("query",why) end
        unit="count"
    elseif def.view=="histogram" then
        if not v2 then err("view","component/2") end
        if def.formula~=nil or def.defs~=nil then err("rows-formula") end
        local u,why=Q.checkHistogram(def.query)
        if not u then err("query",why) end
        unit=u
    elseif def.view=="heatmap" then
        if not v2 then err("view","component/2") end
        if def.formula~=nil or def.defs~=nil then err("rows-formula") end
        if def.route~=nil or def.layer~=nil then err("query","heatmap-layer") end
        local u,why=Q.checkHeatmap(def.query)
        if not u then err("query",why) end
        if def.cells~=nil and not (type(def.cells)=="number" and def.cells%1==0 and def.cells>=5 and def.cells<=60) then err("query","heatmap-cells") end
        unit=u
    elseif def.view=="map" then
        if def.formula~=nil or def.defs~=nil then err("rows-formula") end
        local q=def.query
        if def.mapLayers~=nil then
            local ok,why=ns.WorkspaceMapLayers.validate(def.mapLayers)
            if not v2 or not ok then err("query",why or "component/2") end
            if q~=nil or def.route~=nil or def.liveMap~=nil then err("query","mapLayers") end
        elseif def.liveMap~=nil then
            local opt=def.liveMap
            local valid=type(opt)=="table" and (opt.path or opt.combat or opt.gold)
            if valid then
                for key,flag in pairs(opt) do
                    if (key~="path" and key~="combat" and key~="gold") or type(flag)~="boolean" then valid=false end
                end
            end
            if not valid or q~=nil or def.route~=nil or def.layer~=nil or def.scope=="all" then err("query","liveMap") end
        elseif def.route~=nil then
            if not (v2 and ns.WorkspaceRoute and ns.WorkspaceRoute.validate(def.route)) then err("route") end
            if q~=nil then err("query","static route") end
        elseif q~=nil or def.layer==nil then
            if not Q.checkQuery(q) or q.source~="kills" or q.joins or q.group or q.measure or q.limit or q.sort then
                err("query","kills map")
            end
        end
        if def.layer~=nil and not (v2 and ns.WorkspacePinLayer and ns.WorkspacePinLayer.validate(def.layer)) then err("layer") end
        unit="count"
    elseif def.view=="list" or def.view=="bar" or def.view=="line" or def.view=="table" or def.view=="timeline" or def.view=="pie" then
        if def.formula~=nil or def.defs~=nil then err("rows-formula") end
        if def.query==nil then err("query","missing") else
            local u,why=Q.checkQuery(def.query)
            if not u then err("query",why)
            elseif def.query.group==nil and def.view~="timeline" then err("query","group") end
            if u and not S.UNITS[u] and def.unit==nil then err("unit",u) end
            unit=u
        end
    end
    local canvas
    if def.view=="canvas" then
        -- R4-47: a free surface of placed pieces
        if def.formula~=nil or def.query~=nil then err("rows-formula") end
        if not v2 then err("canvas","component/2") end
        local why
        canvas,why=ns.WorkspaceCanvas.validate(def.canvas,type(def.defs)=="table" and def.defs or nil)
        if not canvas then err("canvas",table.concat(why or {},"; ")) end
        unit="count"
    elseif def.canvas~=nil then err("canvas","view") end
    local timer
    if def.view=="timer" then
        -- E01/E02: a stopwatch; its spans become the source "intervals"
        if def.formula~=nil or def.query~=nil then err("rows-formula") end
        if not v2 then err("timer","component/2") end
        local why
        timer,why=S.timer(def.timer)
        if not timer then err("timer",why) end
        unit="seconds"
    elseif def.timer~=nil then err("timer","view") end
    if def.view=="model" then
        if def.formula~=nil or def.query~=nil then err("rows-formula") end
        if not v2 or not S.model(def.model) then err("view","model") end
        unit="count"
    elseif def.model~=nil then err("view","model") end
    -- Paket 6 (E23, E24): conditional style and visibility
    local rules
    if def.interaction~=nil then
        local ok,why=ns.WorkspaceConditions.binding(def.interaction,def)
        if not ok then err("interaction",why) end
    end
    if def.rules~=nil then
        local Cn=ns.WorkspaceConditions
        local why
        rules,why=Cn.checkRules(def.rules,type(def.defs)=="table" and def.defs or nil)
        if not rules then err("rules",why) end
    end
    if def.visible~=nil then
        local ok,why=ns.WorkspaceConditions.check(def.visible,type(def.defs)=="table" and def.defs or nil)
        if not ok then err("visible",why) end
    end
    if def.flows~=nil and def.view~="sankey" and def.view~="network" then err("query","flow-endpoint") end
    if def.network~=nil then
        local modes={size={weight=true,degree=true,uniform=true},strength={weight=true,uniform=true},
            color={weight=true,uniform=true},labels={auto=true,always=true,hover=true}}
        if def.view~="network" or type(def.network)~="table" then err("query","network-display")
        else
            for key,choice in pairs(def.network) do
                if not modes[key] or not modes[key][choice] then err("query","network-display") end
            end
        end
    end
    if def.axes~=nil and def.view~="scatter" then err("query","scatter-axes") end
    if def.liveMap~=nil and def.view~="map" then err("query","liveMap") end
    if def.mapLayers~=nil and def.view~="map" then err("query","mapLayers") end
    local mapCut
    if def.mapCut~=nil then
        mapCut=(def.view=="map" or def.view=="heatmap") and S.mapCut(def.mapCut) or nil
        if not mapCut then err("mapCut") end
    end
    if def.route~=nil and def.view~="map" then err("route") end
    if def.layer~=nil and def.view~="map" then err("layer") end
    local parts,shape
    if v2 then
        if def.scope~=nil and def.scope~="character" and def.scope~="all" then err("scope",tostring(def.scope)) end
        local Pt=ns.WorkspaceParts
        if def.shape~=nil then
            shape=Pt.validShape(def.shape)
            if not shape or shape=="free" and not Pt.contourOf(def) then err("shape",tostring(def.shape)) end
        end
        if def.turn~=nil and not (type(def.turn)=="number" and def.turn==def.turn and def.turn>=0 and def.turn<360) then err("shape","turn") end
        if def.parts~=nil then
            if type(def.parts)~="table" then err("parts") else
                for k in pairs(def.parts) do
                    if not (k=="title" or k=="meta" or k=="period" or k=="viewType" or k=="value" or k=="chart" or k=="axis" or k=="caption" or k=="menu" or k=="labels" or k=="values" or k=="arrows" or k=="bgHidden" or k=="fitShape"
                        or (canvas and (k=="pieces" or k=="bgAlpha"))) then err("parts",tostring(k)) end
                end
                parts=Pt.validate(def.parts)
                if def.parts.bgHidden~=nil and type(def.parts.bgHidden)~="boolean" then err("parts","bgHidden") end
                for _,key in ipairs({"title","meta","period","viewType","value","chart","axis","caption","menu"}) do
                    if def.parts[key]~=nil and not parts[key] then err("parts",key) end
                end
                for _,key in ipairs({"labels","arrows"}) do
                    local list=def.parts[key]
                    if list~=nil and (not isList(list) or #parts[key]~=#list) then err("parts",key) end
                end
                if canvas then
                    if def.parts.bgAlpha~=nil and not parts.bgAlpha then err("parts","bgAlpha") end
                    local pieces=def.parts.pieces
                    if pieces~=nil and type(pieces)~="table" then err("parts","pieces")
                    elseif pieces then
                        local seen={}
                        for key in pairs(pieces) do
                            local i=tonumber(key)
                            local p=i and canvas.items[i]
                            if not p or not Pt.editablePiece(p) or not parts.pieces[i] or seen[i]
                                or (type(key)=="string" and tostring(i)~=key) then err("parts","pieces")
                            else seen[i]=true end
                        end
                    end
                end
                local values=def.parts.values
                if values~=nil then
                    if not isList(values) or #values>Pt.MAX_VALUES then err("parts","values") else
                        parts.values={}
                        for i,v in ipairs(values) do
                            local r=type(v)=="table" and Pt.validate({value=v}).value
                            local u,why
                            if type(v)=="table" then u,why=Q.check(v.formula,type(def.defs)=="table" and def.defs or nil) end
                            if not (r and u) then err("value",tostring(i)..": "..tostring(why or "rect"))
                            elseif v.unit~=nil and not S.UNITS[v.unit] then err("unit",tostring(v.unit))
                            elseif v.unit==nil and not S.UNITS[u] then err("unit",tostring(u))
                            else
                                r.formula=copy(v.formula); r.unit=v.unit or u
                                r.color=ns.WorkspaceLayout and ns.WorkspaceLayout.hex(v.color) or nil
                                parts.values[i]=r
                            end
                        end
                    end
                end
            end
        end
    end
    if #errors>0 then return nil,errors end
    local clean=copy(def)
    clean.title=title
    clean.unit=def.unit or unit
    if v2 then
        clean.contour=shape=="free" and ns.WorkspaceParts.contourOf(def) or nil
        clean.parts,clean.shape,clean.mapCut,clean.canvas,clean.timer,clean.rules=parts,shape,mapCut,canvas,timer,rules end
    return clean
end

-- S07/E19 figure: {who="target" | "last-target" | "latest" | "self" | "last-kill" | "name", name=...};
-- QA-127: {who="group", self=true|nil} shows up to five figures side by side
function S.model(m)
    if type(m)~="table" or not ({target=true,["last-target"]=true,latest=true,self=true,name=true,group=true,["last-kill"]=true})[m.who] then return nil end
    for k in pairs(m) do if k~="who" and k~="name" and not (k=="self" and m.who=="group") then return nil end end
    if m.self~=nil and type(m.self)~="boolean" then return nil end
    if (m.who=="name")~=(plain(m.name,40)~=nil) then return nil end
    return true
end
-- E01/E02 stopwatch settings: {name?, category?, auto={idle=seconds 60..7200, resume="activity"|"combat", zone=true}}
S.TIMER_RESUME={activity=true,combat=true}
function S.timer(t)
    if t==nil then return {} end
    if type(t)~="table" then return nil,"timer" end
    local out={}
    for k,v in pairs(t) do
        if k=="name" or k=="category" then
            local text=plain(v,40)
            if not text then return nil,k end
            out[k]=text
        elseif k=="auto" then
            if type(v)~="table" then return nil,"auto" end
            local auto={}
            for ak,av in pairs(v) do
                if ak=="idle" then
                    if type(av)~="number" or av~=math.floor(av) or av<60 or av>7200 then return nil,"auto idle" end
                    auto.idle=av
                elseif ak=="resume" then
                    if not S.TIMER_RESUME[av] then return nil,"auto resume" end
                    auto.resume=av
                elseif ak=="zone" then
                    if av~=true and av~=false then return nil,"auto zone" end
                    auto.zone=av or nil
                else return nil,"auto "..tostring(ak) end
            end
            if auto.resume and not auto.idle then return nil,"auto resume" end
            if next(auto) then out.auto=auto end
        else return nil,tostring(k) end
    end
    return out
end

-- Text input (JSON) -> {components=..., package=name?} or nil, errors.
function S.parse(text)
    local Js=ns.WorkspaceJson
    local v,why=Js.decode(type(text)=="string" and text:gsub("^%s+",""):gsub("%s+$","") or text)
    if v==nil then return nil,{{code="json",detail=why and why.msg,line=why and why.line,col=why and why.col}} end
    if type(v)~="table" then return nil,{{code="not-object"}} end
    if v.omniview==S.PACKAGE then
        for k in pairs(v) do if k~="omniview" and k~="name" and k~="components" then return nil,{{code="unknown-key",detail=tostring(k)}} end end
        if type(v.components)~="table" or #v.components==0 or #v.components>S.MAX_PACKAGE then return nil,{{code="package"}} end
        local out,ids={},{}
        for i,c in ipairs(v.components) do
            local clean,errs=S.validate(c)
            if not clean then
                for _,e in ipairs(errs) do e.index=i end
                return nil,errs
            end
            if ids[clean.id] then return nil,{{code="duplicate-id",detail=clean.id}} end
            ids[clean.id]=true
            out[#out+1]=clean
        end
        return {components=out,package=plain(v.name,S.MAX_TITLE)}
    end
    local clean,errs=S.validate(v)
    if not clean then return nil,errs end
    return {components={clean}}
end

function S.encode(def,pretty) return ns.WorkspaceJson.encode(def,pretty) end
function S.encodePackage(name,defs,pretty)
    return ns.WorkspaceJson.encode({omniview=S.PACKAGE,name=name,components=defs},pretty)
end

-- Built-in library ----------------------------------------------------------------------------------
local function sum(source,field) return {query={source=source,measure={agg="sum",field=field}}} end
local function C(id,de,en,view,body)
    local d={omniview=S.FORMAT,id=id,title=de,view=view,builtin=true,titles={de=de,en=en}}
    for k,v in pairs(body) do d[k]=v end
    return d
end
S.BUILTIN={
    C("kills","Kills","Kills","metric",{formula={query={source="kills"}}}),
    C("net-gold","Netto-Gold","Net gold","metric",{formula=sum("money","amount")}),
    C("active-time","Aktive Spielzeit","Active play time","metric",{formula={query={source="activity"}},caption="active"}),
    C("combat-time","Belegte Kampfzeit","Observed time in combat","metric",{formula={query={source="combat_time"}}}),
    C("income","Einnahmen","Income","metric",{formula=sum("money","income")}),
    C("expense","Ausgaben","Expenses","metric",{formula=sum("money","expense")}),
    C("xp","Erfahrung","Experience","metric",{formula=sum("xp","amount")}),
    C("zone-changes","Gebietswechsel","Zone changes","metric",{formula={query={source="zones"}}}),
    C("pvp-match-honor","Eigene Ehre aus Schlachtfeldergebnissen","Own honor from battleground results","metric",
        {formula={query={source="pvp_match",measure={agg="sum",field="honor"}}}}),
    C("players-distinct","Verschiedene Spieler gesehen","Distinct players seen","metric",{formula={query={source="players",measure={agg="distinct",field="guid"}}}}),
    C("deaths","Eigene Tode","Own deaths","metric",{formula={query={source="life",where={{"state","eq","dead"}}}}}),
    C("gear-changes","Verschiedene getragene Gegenstände","Distinct items worn","metric",{formula={query={source="gear",measure={agg="distinct",field="item"}}}}),
    C("pet-level","Höchste Begleiterstufe","Highest pet level","metric",{formula={query={source="pets",measure={agg="max",field="level"}}}}),
    C("fishing-catches","Angelfänge","Fishing catches","metric",{formula={query={source="fishing"}}}),
    -- R4-41 (owner 13.12.2026): only atomic values are delivered; composite ones are built in the creator
    -- (sentence builder, advanced mode with per hour and valuation, live map, added values).
    C("mob-kinds","Gegnerarten","Enemy types","metric",{formula={query={source="kills",measure={agg="distinct",field="name"}}}}),
    C("current-zone","Aktuelles Gebiet","Current zone","metric",{unit="map",formula={query={source="zones",measure={agg="latest",field="map"},range={last="session"}}}}),
    C("zones-visited","Besuchte Gebiete","Zones visited","metric",{formula={query={source="zones",measure={agg="distinct",field="zone"}}}}),
    C("subzones-visited","Besuchte Orte","Places visited","metric",{formula={query={source="zones",measure={agg="distinct",field="subzone"}}}}),
    C("loot-gold","Beutegold","Loot gold","metric",{formula={query={source="money",where={{"cause","in",{"loot","loot-model"}}},measure={agg="sum",field="income"}}}}),
    C("vendor-gold","Händlererlös","Vendor income","metric",{formula={query={source="money",where={{"cause","eq","merchant"}},measure={agg="sum",field="income"}}}}),
    C("auction-net","Auktionshaus netto","Auction house net","metric",{formula={query={source="money",where={{"cause","eq","auction"}},measure={agg="sum",field="amount"}}}}),
    C("travel-cost","Reisekosten","Travel costs","metric",{formula={query={source="money",where={{"cause","eq","taxi"}},measure={agg="sum",field="expense"}}}}),
    C("loot-gold-above","Beutegold von höherstufigen Gegnern","Loot gold from higher-level enemies","metric",{formula={query={source="money",where={{"cause","eq","loot"},{"levelDiff","gt",0}},measure={agg="sum",field="income"}}}}),
    C("crafted-sales","Erlös aus Selbstgemachtem","Income from own crafts","metric",{formula={query={source="money",where={{"crafted","eq",true}},measure={agg="sum",field="income"}}}}),
    C("kills-above","Kills über eigener Stufe","Kills above own level","metric",{formula={query={source="kills",where={{"levelDiff","gt",0}}}}}),
    -- R4-43 (owner 13.12.2026): more single values, so damage, healing, jumps and the like are there as blocks
    C("damage-done","Verursachter Schaden","Damage done","metric",{formula={query={source="combat_minutes",measure={agg="sum",field="done"}}}}),
    C("damage-taken","Erlittener Schaden","Damage taken","metric",{formula={query={source="combat_minutes",measure={agg="sum",field="taken"}}}}),
    C("healing-done","Heilung","Healing done","metric",{formula={query={source="combat_minutes",measure={agg="sum",field="healed"}}}}),
    C("loot-pieces","Beute (Stück)","Loot (pieces)","metric",{formula={query={source="loot",measure={agg="sum",field="quantity"}}}}),
    C("loot-value","Beutewert","Loot value","metric",{formula={query={source="loot",measure={agg="sum",field="value"}}}}),
    C("crafted-pieces","Hergestelltes (Stück)","Crafted (pieces)","metric",{formula={query={source="crafts",measure={agg="sum",field="count"}}}}),
    C("distance","Strecke (Yards)","Distance (yards)","metric",{formula={query={source="movement",measure={agg="sum",field="yards"}}}}),
    C("jumps","Fallphasen","Falling episodes","metric",{formula={query={source="movement",measure={agg="sum",field="jumps"}}}}),
    C("glide-time","Gleitzeit (Spielsignal)","Gliding time (client signal)","metric",{formula={query={source="movement",measure={agg="sum",field="glideSeconds"}}}}),
    C("quests-done","Abgegebene Quests","Quests turned in","metric",{formula={query={source="quests",where={{"state","eq","turned-in"}}}}}),
    C("achievements","Erfolge","Achievements","metric",{formula={query={source="achievements"}}}),
    C("achievement-points","Erfolgspunkte","Achievement points","metric",{formula={query={source="achievements",measure={agg="sum",field="points"}}}}),
    C("collection-unlocks","Sammlungszugänge","Collection unlocks","metric",{formula={query={source="collection"}}}),
    C("honor-kills","Ehrenhafte Siege (Schlachtfeld)","Honorable kills (battleground)","metric",{formula={query={source="pvp_match",measure={agg="sum",field="honorableKills"}}}}),
    C("groupmates-seen","Verschiedene Gruppenmitglieder","Distinct group members","metric",{formula={query={source="groupmates",measure={agg="distinct",field="name"}}}}),
}
-- QA-036 (owner 15.12.2026): a few ready-made evaluations, listed apart from the building blocks under
-- "Ready-made". Deliberately short: the many combinations of R4-41 are built in the creator.
local function perHour(formula) return {op="per_hour",args={formula}} end
local LOOT={"cause","in",{"loot","loot-model"}}
S.PREMADE={
    C("pre-gold-hour","Gold pro Stunde","Gold per hour","metric",{caption="per-active",formula=perHour(sum("money","amount"))}),
    C("pre-loot-hour","Beutewert pro Stunde","Loot value per hour","metric",{caption="per-active",formula=perHour(sum("loot","value"))}),
    C("pre-xp-hour","Erfahrung pro Stunde","Experience per hour","metric",{caption="per-active",formula=perHour(sum("xp","amount"))}),
    C("pre-kills-hour","Kills pro Stunde","Kills per hour","metric",{caption="per-active",formula=perHour({query={source="kills"}})}),
    C("pre-gold-kill","Beutegold je Kill","Loot gold per kill","metric",{formula={op="div",args={
        {query={source="money",where={LOOT},measure={agg="sum",field="income"}}},{query={source="kills"}}}}}),
    C("pre-gold-cause","Gold nach Anlass","Gold by cause","list",{labels="cause",query={source="money",group="cause",measure={agg="sum",field="amount"},limit=8}}),
    C("pre-gold-day","Gold je Tag","Gold per day","bar",{query={source="money",group="day",measure={agg="sum",field="amount"},sort="key",limit=14}}),
    C("pre-top-mobs","Häufigste Gegner","Most killed enemies","list",{query={source="kills",group="name",limit=8}}),
    C("pre-loot-type","Beutewert nach Warenart","Loot value by item type","pie",{query={source="loot",group="subclassName",measure={agg="sum",field="value"},limit=10}}),
    C("pre-damage-ability","Schaden je Fähigkeit","Damage by ability","table",{range={days=30},query={source="combat_damage",group="ability",measure={agg="sum",field="damage"},limit=12}}),
    C("pre-damage-time","Schaden über Zeit","Damage over time","line",{range={days=30},query={source="combat_minutes",group="day",measure={agg="sum",field="done"},sort="key",limit=31}}),
    C("pre-damage-player","Schaden je Spieler","Damage by player","table",{range={days=30},query={source="combat_group",group="player",measure={agg="sum",field="damage"},limit=12}}),
    C("pre-damage-source","Schaden je Quelle","Damage by source","table",{range={days=7},query={source="combat_events",group="sourceName",
        measure={agg="sum",field="amount"},limit=12,where={{"eventType","contains","_DAMAGE"},{"eventType","ne","SWING_DAMAGE_LANDED"}}}}),
    C("pre-damage-hits","Treffer für Treffer","Hit by hit","bar",{range={days=7},query={source="combat_events",group="eventKey",
        measure={agg="sum",field="amount"},sort="key",limit=40,where={{"eventType","contains","_DAMAGE"},{"eventType","ne","SWING_DAMAGE_LANDED"}}}}),
    -- plan block 4 (16.12.2026): keys, gathering, bag contents, ammunition, pets and dungeons
    C("pre-key-spell","Zauber je Taste","Spells by key","table",{range={days=7},query={source="key_use",group="keySpell",measure={agg="count"},limit=20}}),
    C("pre-key-count","Meistgenutzte Tasten","Most used keys","bar",{range={days=7},query={source="key_use",group="key",measure={agg="count"},limit=15}}),
    C("pre-bag-value","Wert des Tascheninhalts","Value of the bags","metric",{range={last="all"},formula={query={source="bag_value",where={{"bagPlace","eq","carried"}},measure={agg="latest",field="marketValue"}}}}),
    C("pre-bag-items","Wertvollstes in Taschen und Bank","Most valuable in bags and bank","table",{range={last="all"},query={source="bag_items",group="item",measure={agg="sum",field="marketValue"},limit=15}}),
    C("pre-wealth","Gold und Tascheninhalt zusammen","Gold and bags together","metric",{range={last="all"},formula={op="add",args={
        {query={source="wallet",measure={agg="latest",field="balance"}}},{query={source="bag_value",where={{"bagPlace","eq","carried"}},measure={agg="latest",field="marketValue"}}}}}}),
    C("pre-gather-node","Gesammelt nach Vorkommen","Gathered by node","table",{range={days=30},query={source="gather",group="node",measure={agg="count"},limit=15}}),
    C("pre-gather-map","Wo ich gesammelt habe","Where I gathered","map",{omniview=S.FORMAT2,range={days=30},mapLayers={
        {kind="points",query={source="gather",where={{"gatherKind","in",{"herb","ore"}}}},color="#66d973"}}}),
    C("pre-ammo-combat","Munition im Kampf je Stunde","Ammunition in combat per hour","metric",{caption="per-active",formula=perHour({query={source="ammo",where={{"inCombat","eq",true}},measure={agg="sum",field="spent"}}})}),
    C("pre-pet-damage","Schaden meiner Begleiter","Damage of my pets","table",{range={days=30},query={source="combat_damage",group="ability",where={{"pet","eq",true}},measure={agg="sum",field="damage"},limit=12}}),
    C("pre-dungeon-damage","Schaden je Dungeon","Damage by dungeon","table",{range={days=30},query={source="combat_minutes",group="instanceName",measure={agg="sum",field="done"},limit=12}}),
    -- R4-88: what OmniView itself costs, measured per trigger (Journal/Economy.lua, E.measure)
    C("pre-own-cost","Rechenzeit von OmniView","Computing time of OmniView","table",{range={days=7},query={source="raw:economy.performance",group="signal",
        measure={agg="sum",field="totalUs"},limit=20}}),
    C("pre-look-target","Aussehen des Ziels","Look of the target","model",{omniview=S.FORMAT2,model={who="target"}}),
    C("pre-look-latest","Zuletzt inspizierter Spieler","Last inspected player","model",{omniview=S.FORMAT2,model={who="latest"}}),
    -- QA-127/128: figures of the group, and displays that only appear when something happens
    C("pre-look-group","Meine Gruppe als Figuren","My group as figures","model",{omniview=S.FORMAT2,model={who="group",self=true}}),
    C("pre-look-kill","Besiegter Spieler (10 Sekunden)","Defeated player (10 seconds)","model",{omniview=S.FORMAT2,model={who="last-kill"},
        visible={event="player-kill",seconds=10}}),
    C("pre-loot-flash","Wertvolle Beute (10 Sekunden)","Valuable loot (10 seconds)","timeline",{omniview=S.FORMAT2,range={minutes=10},
        query={source="loot",where={{"marketValue","ge",5000}},limit=3},visible={event="loot",over=5000,seconds=10}}),
    -- E20/E21: map layers (Workspace/MapLayers.lua)
    C("pre-map-routes","Meine Wege: heute und gestern","My trails: today and yesterday","map",{omniview=S.FORMAT2,mapLayers={
        {kind="path",range={last="yesterday"},color="#4ad4f2",alpha=0.7},{kind="path",range={last="today"},color="#66d973"}}}),
    C("pre-map-speed","Weg nach Tempo","Trail by speed","map",{omniview=S.FORMAT2,range={days=7},mapLayers={{kind="path",value="speed"}}}),
    C("pre-map-kills","Kills auf der Karte","Kills on the map","map",{omniview=S.FORMAT2,range={days=30},mapLayers={
        {kind="points",query={source="kills"},color="#f26685"}}}),
    C("pre-map-encounters","Orte der Spielerbegegnungen","Places of player encounters","map",{omniview=S.FORMAT2,range={days=30},mapLayers={
        {kind="points",query={source="players"},color="#4ad4f2"}}}),
    C("pre-map-loot","Beutewert und eigener Weg","Loot value and own trail","map",{omniview=S.FORMAT2,range={days=7},mapLayers={
        {kind="cells",query={source="loot",measure={agg="sum",field="value"}},color="#ffad3b"},{kind="path",color="#f0f0f5",alpha=0.8}}}),
    C("pre-income-pie","Einnahmen nach Anlass","Income by cause","pie",{query={source="money",group="cause",where={{"income","gt",0}},measure={agg="sum",field="income"},limit=8}}),
    C("pre-xp-day","Erfahrung im Verlauf","Experience over time","line",{range={days=30},query={source="xp",group="day",measure={agg="sum",field="amount"},sort="key",limit=30}}),
    C("pre-loot-heat","Beutewert als Wärmekarte","Loot value as a heat map","heatmap",{omniview=S.FORMAT2,range={days=30},query={source="loot",measure={agg="sum",field="value"}}}),
    C("pre-death-killer","Tode nach Verursacher","Deaths by killer","table",{range={days=30},query={source="combat_deaths",group="killer",measure={agg="count"},limit=12}}),
}
-- Starter workspaces (M8, R4-26): name, range and placed library ids; filled by Workspace/Showcase.lua.
S.STARTERS={}
function S.starter(id)
    for _,s in ipairs(S.STARTERS) do if s.id==id then return s end end
end
-- Fills a (new) workspace from a starter; returns true or nil. Unknown library ids are skipped.
-- place = {library id, x, y, w, h, look?}; look: {shape?, paint?, area?}. here() gives {map,cut} of the area
-- the player stands in: such a map then starts as a cut with the outline of that area.
function S.applyStarter(ws,id,lang,here)
    local st=S.starter(id)
    if not st or type(ws)~="table" then return nil end
    ws.items={}
    for _,place in ipairs(st.items) do
        local def=S.get(place[1])
        if def and def.builtin and #ws.items<S.MAX_ITEMS then
            local item={ref=place[1],pos={x=place[2],y=place[3],w=place[4],h=place[5]}}
            local look=place[6] or {}
            item.paint=copy(look.paint)
            if look.shape and ns.WorkspaceParts then
                local parts,kind=ns.WorkspaceParts,S.cardKind(def)
                parts.reflowShape(item,kind,place[4]*30,place[5]*24-4,look.shape,def)
                if kind=="metric" and look.shape=="octagon" then
                    local x,y,w,h=parts.shapeArea(look.shape,1000,1000)
                    local function placeText(id,ox,oy,bw,bh)
                        local rect=item.parts[id]
                        rect.x,rect.y=math.floor(x+w*ox),math.floor(y+h*oy)
                        rect.w,rect.h=math.floor(w*bw),math.floor(h*bh)
                        rect.align="CENTER"
                    end
                    placeText("title",0,0,1,0.22)
                    placeText("value",0,0.23,1,0.47)
                    placeText("period",0,0.71,0.5,0.14)
                    placeText("viewType",0.5,0.71,0.5,0.14)
                    placeText("meta",0,0.86,0.5,0.14)
                    placeText("caption",0.5,0.86,0.5,0.14)
                end
            end
            local cut=look.area and here and here()
            if cut then item.mapView={map=cut.map,cut=cut.cut} end
            ws.items[#ws.items+1]=item
        end
    end
    ws.range=st.range
    ws.starter=st.id
    ws.name=ws.name or (lang=="en" and st.en or st.de)
    if ns.WorkspaceLayout then ws.grid=ns.WorkspaceLayout.GRID end
    return true
end
S.DEFAULT_ITEMS={"kills","net-gold","income","expense","xp","active-time"}
local builtinById={}
for _,list in ipairs({S.BUILTIN,S.PREMADE}) do for _,d in ipairs(list) do builtinById[d.id]=d end end
-- A ready-made component whose content carries words: one definition per language, never mixed.
local localized={}
function S.addLocalized(byLang)
    localized[#localized+1]=byLang
    builtinById[byLang.de.id]=byLang
end
local function inLanguage(d)
    if d.view then return d end
    return ns.Locale and ns.Locale.lang and ns.Locale.lang()=="en" and d.en or d.de
end

-- Player's library: OmniViewDB.nexus.library = {[id]={def=..., origin="own"|"import", at=time}}
local function workspaceState()
    local N=ns.UI and ns.UI.Standalone and ns.UI.Standalone.workspaceState
    if N then return N() end
    OmniViewDB=OmniViewDB or {}
    OmniViewDB.nexus=type(OmniViewDB.nexus)=="table" and OmniViewDB.nexus or {}
    return OmniViewDB.nexus
end
function S.library()
    local n=workspaceState()
    n.library=type(n.library)=="table" and n.library or {}
    return n.library
end
-- QA-035: one timeline per scalar journal field. Group is the label of each original row;
-- the timeline does not aggregate, merge repeated values, or replace a missing value with zero.
local rawFieldEntries,rawFieldsById,rawFieldRevision
function S.rawFields()
    local P=ns.WorkspaceProvider
    P.syncRaw()
    if rawFieldRevision==P.rawFieldRevision and rawFieldEntries then return rawFieldEntries end
    rawFieldRevision=P.rawFieldRevision
    rawFieldEntries,rawFieldsById={},{}
    local function idOf(source,field)
        local a,b=1,7
        local key=source.."|"..field
        for i=1,#key do
            local byte=key:byte(i)
            a=(a*131+byte)%2147483647
            b=(b*257+byte)%2147483629
        end
        return string.format("journal-field-%08x%08x",a,b)
    end
    for source,meta in pairs(P.sources) do
        if P.isRaw(source) then
            for field,fieldMeta in pairs(meta.fields) do
                if field~="chatName" then
                    local id=idOf(source,field)
                    local de=plain(P.fieldLabel(field,"de"),S.MAX_TITLE) or plain(field,S.MAX_TITLE) or "Feld"
                    local en=plain(P.fieldLabel(field,"en"),S.MAX_TITLE) or plain(field,S.MAX_TITLE) or "Field"
                    local def={omniview=S.FORMAT,id=id,title=de,titles={de=de,en=en},
                        builtin=true,view="timeline",query={source=source,group=field,limit=20}}
                    rawFieldsById[id]=def
                    rawFieldEntries[#rawFieldEntries+1]={id=id,def=def,origin="builtin",source=meta.label,unit=fieldMeta[2]}
                end
            end
        end
    end
    table.sort(rawFieldEntries,function(a,b)
        local x,y=a.def.query,b.def.query
        if x.source~=y.source then return x.source<y.source end
        return x.group<y.group
    end)
    return rawFieldEntries
end

-- Returns the definition for an id (own components first: they may shadow nothing, ids are unique).
function S.get(id)
    local own=S.library()[id]
    if own and type(own.def)=="table" then return own.def,own.origin end
    local b=builtinById[id]
    if b then return inLanguage(b),"builtin" end
    if type(id)=="string" and id:sub(1,14)=="journal-field-" then
        S.rawFields()
        local generated=rawFieldsById[id]
        if generated then return generated,"builtin" end
    end
end
function S.list()
    local out={}
    for _,d in ipairs(S.BUILTIN) do out[#out+1]={def=d,origin="builtin"} end
    for _,d in ipairs(S.PREMADE) do out[#out+1]={def=d,origin="builtin",premade=true} end
    for _,d in ipairs(localized) do out[#out+1]={def=inLanguage(d),origin="builtin",premade=true} end
    local own={}
    for id,e in pairs(S.library()) do if type(e)=="table" and type(e.def)=="table" then own[#own+1]={def=e.def,origin=e.origin or "own",at=e.at or 0,id=id} end end
    table.sort(own,function(a,b) return a.def.title<b.def.title end)
    for _,e in ipairs(own) do out[#out+1]=e end
    return out
end
-- A free id: the wanted one, or wanted-2, -3 ... (built-in ids are never overwritten).
function S.freeId(id)
    local base,n=id,1
    while S.get(id) do n=n+1; id=base:sub(1,36).."-"..n end
    return id
end
-- Stores a validated definition in the library. Returns the stored id or nil, err.
function S.store(def,origin)
    local clean,errs=S.validate(def)
    if not clean then return nil,errs end
    local lib=S.library()
    local count=0
    for _ in pairs(lib) do count=count+1 end
    if count>=S.MAX_LIBRARY then return nil,{{code="library-full"}} end
    clean.id=S.freeId(clean.id)
    clean.builtin,clean.titles=nil,nil
    lib[clean.id]={def=clean,origin=origin or "own",at=type(time)=="function" and time() or 0}
    return clean.id
end
-- R4-58. Edit one placement. Keep imports and other placements intact, even after
-- duplicating a workspace. The ordinary library/export path carries the edited data.
local function shared(item)
    for _,ws in ipairs(workspaceState().workspaces or {}) do
        local function contains(list)
            for _,other in ipairs(list or {}) do
                if other~=item and other.ref==item.ref then return true end
            end
        end
        if contains(ws.items) then return true end
        for _,page in ipairs(ws.pages or {}) do if contains(page.items) then return true end end
    end
    return false
end

function S.editPiece(item,index,change)
    local def=S.get(item.ref)
    local original=def and def.canvas and def.canvas.items[index]
    -- R4-98 (owner 14.12.2026): background shapes of an imported component are editable too
    if not original then return nil end
    local draft=S.export(def)
    local piece=draft.canvas.items[index]
    change(piece)
    local clean,errors=S.validate(draft)
    if not clean then return nil,errors end
    local entry=S.library()[item.ref]
    if entry and entry.canvasEdit and not shared(item) then
        entry.def=clean
    else
        local id,why=S.store(clean,"own")
        if not id then return nil,why end
        S.library()[id].canvasEdit=true
        item.ref=id
    end
    if piece.type=="table" and type(item.canvasState)=="table" and (original.query.source~=piece.query.source
        or original.query.group~=piece.query.group) then item.canvasState[index]=nil end
    return S.get(item.ref)
end

-- R4-47 stage E: whole-surface changes (add or delete a building block). Same storage rule as
-- editPiece: the first change makes an own copy, later ones change that copy.
local function storeCanvas(item,draft)
    local clean,errors=S.validate(draft)
    if not clean then return nil,errors end
    local entry=S.library()[item.ref]
    if entry and entry.canvasEdit and not shared(item) then
        entry.def=clean
    else
        local id,why=S.store(clean,"own")
        if not id then return nil,why end
        S.library()[id].canvasEdit=true
        item.ref=id
    end
    return S.get(item.ref)
end
-- a further number (parts.values) on an element that is not a free surface
function S.addValue(item,value,lang)
    local def=S.get(item.ref)
    if not def or def.canvas or type(value)~="table" then return nil end
    return S.editPlacement(item,lang,function(draft)
        draft.parts=draft.parts or {}
        draft.parts.values=draft.parts.values or {}
        draft.parts.values[#draft.parts.values+1]=copy(value)
    end)
end
-- R4-98: the surface background (shape, colour, border) of a free surface
function S.editBackground(item,change)
    local def=S.get(item.ref)
    if not (def and def.canvas) then return nil end
    local draft=S.export(def)
    draft.canvas.background=draft.canvas.background or {shape="rect"}
    change(draft.canvas.background)
    return storeCanvas(item,draft)
end
function S.addPiece(item,piece)
    local def=S.get(item.ref)
    if not (def and def.canvas and type(piece)=="table") then return nil end
    local draft=S.export(def)
    local Cv=ns.WorkspaceCanvas
    if #draft.canvas.items>=Cv.MAX_ITEMS then return nil,{"canvas:items"} end
    draft.canvas.items[#draft.canvas.items+1]=copy(piece)
    local out,errors=storeCanvas(item,draft)
    return out,errors,out and #out.canvas.items
end
-- Removes a building block; the player's places and click states of the later blocks move up one index.
function S.removePiece(item,index)
    local def=S.get(item.ref)
    local original=def and def.canvas and def.canvas.items[index]
    if not original then return nil end  -- R4-98: shapes may be deleted as well
    local draft=S.export(def)
    table.remove(draft.canvas.items,index)
    local out,errors=storeCanvas(item,draft)
    if not out then return nil,errors end
    local function shift(map)
        if type(map)~="table" then return map end
        local moved={}
        for k,v in pairs(map) do
            if type(k)=="number" then
                if k<index then moved[k]=v elseif k>index then moved[k-1]=v end
            else moved[k]=v end
        end
        return moved
    end
    if type(item.parts)=="table" then item.parts.pieces=shift(item.parts.pieces) end
    item.canvasState=shift(item.canvasState)
    return out
end

function S.remove(id)
    local lib=S.library()
    if not lib[id] then return false end
    lib[id]=nil
    return true
end
-- Definition as shared text: no library bookkeeping, the title in the current language.
function S.export(def,lang)
    local out=copy(def)
    -- an own copy keeps the name the player sees, never the German one in the English interface
    lang=lang or ns.Locale and ns.Locale.lang and ns.Locale.lang() or "de"
    if out.titles then out.title=out.titles[lang] or out.title end
    out.builtin,out.titles=nil,nil
    return out
end

-- Change only this placement. Settings travel through the normal component export.
function S.setBehavior(item,settings,lang)
    return S.editPlacement(item,lang,function(draft)
        draft.rules,draft.visible,draft.interaction=settings.rules,settings.visible,settings.interaction
    end)
end
function S.editPlacement(item,lang,change)
    local original=S.get(item.ref)
    if not original then return nil end
    local draft=S.export(original,lang)
    draft.omniview=S.FORMAT2
    change(draft)
    local clean,errors=S.validate(draft)
    if not clean then return nil,errors end
    local entry=S.library()[item.ref]
    if entry and entry.behaviorEdit and not shared(item) then
        entry.def=clean
    else
        local id,why=S.store(clean,"own")
        if not id then return nil,why end
        S.library()[id].behaviorEdit=true
        item.ref=id
    end
    return S.get(item.ref)
end

-- Exports the designed card. Extra formulas belong to the definition, even when their boxes
-- have been edited in the workspace.
function S.exportItem(def,item,lang)
    local out=S.export(def,lang)
    if item.title then out.title=item.title end
    if item.paint then
        out.style=out.style or {}
        for k,v in pairs(ns.WorkspaceLayout.paint(item.paint) or {}) do out.style[k]=v end
    end
    local ir=S.itemRange(item)
    if ir then out.range=ir end
    -- R4-32: a cut of this block travels with the export, so an AI can build on it
    local view=type(item.mapView)=="table" and item.mapView
    if out.view=="heatmap" and item.mapCells then out.omniview,out.cells=S.FORMAT2,item.mapCells end
    if (out.view=="map" or out.view=="heatmap") and view and view.map and view.cut then
        out.omniview=S.FORMAT2
        out.mapCut={map=view.map,outline=copy(view.cut)}
    end
    if item.shape or item.parts or out.omniview==S.FORMAT2 then
        out.omniview=S.FORMAT2
        out.shape=item.shape or out.shape
        local turn=ns.WorkspaceParts.turnOf(item,def)
        out.turn=turn~=0 and turn or nil
        if out.shape=="free" then out.contour=copy(ns.WorkspaceParts.contourOf(item,def)) else out.contour=nil end
        out.scope=out.liveMap and "character" or item.scope or out.scope
        if item.parts then
            local parts=ns.WorkspaceParts.validate(item.parts)
            parts.values={}
            for i,v in ipairs(out.parts and out.parts.values or {}) do
                local r=ns.WorkspaceParts.validate({value=item.parts.values and item.parts.values[i]}).value or copy(v)
                r.formula,r.unit,r.color=v.formula,v.unit,r.color or v.color
                parts.values[i]=r
            end
            out.parts=parts
        end
    end
    return out
end

-- Workspace items: ws.items = {{ref=id, title=?, range=?, scope=?}, ...}; nil = default set.
S.MAX_ITEMS=32
S.ITEM_RANGES={session={last="session"},today={last="today"},week={days=7},all={last="all"},
    -- E29 calendar periods
    yesterday={last="yesterday"},calweek={last="week"},lastweek={last="lastweek"},month={last="month"},lastmonth={last="lastmonth"},days30={days=30}}
-- R1-03: an item's period is a preset key or its own {from,to} (seconds, from<=to)
function S.customRange(r)
    if type(r)~="table" or type(r.from)~="number" or type(r.to)~="number" then return nil end
    for k in pairs(r) do if k~="from" and k~="to" then return nil end end
    if r.from<0 or r.to>=4102444800 or r.from>r.to or r.from%1~=0 or r.to%1~=0 then return nil end
    return {from=r.from,to=r.to}
end
function S.itemRange(item)
    local r=item and item.range
    if type(r)=="table" then return S.customRange(r) end
    return r and S.ITEM_RANGES[r] and copy(S.ITEM_RANGES[r]) or nil
end
-- R4-41 (owner 13.12.2026): blocks whose definition no longer exists (removed composite building blocks,
-- deleted own components) simply disappear from the workspace instead of leaving broken cards.
local function prune(items)
    for i=#items,1,-1 do
        local it=items[i]
        -- a data field of the journal is known only once its records are loaded: such an element waits (QA-073)
        if type(it)~="table" or (type(it.ref)=="string" and it.ref:sub(1,14)~="journal-field-" and not S.get(it.ref)) then table.remove(items,i) end
    end
    return items
end
S.pruneItems=prune
function S.items(ws)
    -- M4: pages after the first keep their own items (WorkspaceLayout); page 1 stays in ws.items
    local p=tonumber(ws.page)
    if p and p>1 and type(ws.pages)=="table" and type(ws.pages[p])=="table" then
        local page=ws.pages[p]
        if type(page.items)~="table" then page.items={} end
        return prune(page.items)
    end
    if type(ws.items)~="table" then
        -- a new workspace starts on the current grid (no doubling of places, WorkspaceLayout.pages)
        if type(ws.pages)~="table" then ws.grid=ns.WorkspaceLayout and ns.WorkspaceLayout.GRID or ws.grid end
        ws.items={}
        for _,id in ipairs(S.DEFAULT_ITEMS) do ws.items[#ws.items+1]={ref=id} end
    end
    return prune(ws.items)
end
function S.addItem(ws,id)
    local items=S.items(ws)
    local def=S.get(id)
    if not def or #items>=S.MAX_ITEMS then return nil end
    local item={ref=id}
    -- R4-32: a component with its own cut becomes a cut block (the block keeps it from then on)
    local cut=def.mapCut and S.mapCut(def.mapCut)
    if cut then item.mapView={map=cut.map,cut=cut.outline} end
    items[#items+1]=item
    return #items
end
function S.removeItem(ws,index)
    local items=S.items(ws)
    if not items[index] then return false end
    table.remove(items,index)
    return true
end
-- Simple builder: instance settings only (title, range, scope); the definition stays shared.
function S.setItem(ws,index,changes)
    local item=S.items(ws)[index]
    if not item then return false end
    if changes.title~=nil then item.title=changes.title~="" and plain(changes.title,S.MAX_TITLE) or nil end
    if changes.range~=nil then
        item.range=S.ITEM_RANGES[changes.range] and changes.range or S.customRange(changes.range) or nil
    end
    if changes.scope~=nil then item.scope=(changes.scope=="all" or changes.scope=="character") and changes.scope or nil end
    if changes.where~=nil then
        local list=S.checkWhere(S.get(item.ref),changes.where)
        if not list then return false end
        item.where=#list>0 and list or nil
    end
    return true
end
-- M5: own filter of one card (item.where), checked against the source of its definition. Returns the
-- copied list or nil. Metric definitions use the sources of their formula queries (first one).
local function sourceOf(node,depth)
    if type(node)~="table" or (depth or 0)>12 then return nil end
    if type(node.query)=="table" then return node.query.source end
    if node.switch then local s=sourceOf(node.default,(depth or 0)+1); if s then return s end end
    for _,a in ipairs(node.args or {}) do local s=sourceOf(a,(depth or 0)+1); if s then return s end end
end
function S.sourceOf(def)
    if not def then return nil end
    if def.liveMap then return (def.liveMap.path or def.liveMap.combat) and "movement" or "money" end
    if def.model then return "looks" end
    if def.mapLayers then return def.mapLayers[1].query and def.mapLayers[1].query.source or "movement" end
    if type(def.query)=="table" then return def.query.source end
    if def.flows and def.flows[1] then return def.flows[1].query.source end
    return sourceOf(def.formula)
end
-- R4-10 (13.12.2026): library groups. Composite = computed from more than one value: a formula with an
-- operator (rate per hour, ratio, sum), extra values, or linked sources. Everything else is a basic
-- building block (one source, one measure, optionally grouped).
local function hasOp(node,depth)
    if type(node)~="table" or (depth or 0)>12 then return false end
    if node.op then return true end
    for _,a in ipairs(node.args or {}) do if hasOp(a,(depth or 0)+1) then return true end end
    return false
end
function S.isComposite(def)
    if type(def)~="table" then return false end
    if def.liveMap and (def.liveMap.combat or (def.liveMap.gold and def.liveMap.path)) then return true end
    if def.mapLayers and #def.mapLayers>1 then return true end
    if hasOp(def.formula) or def.flows and #def.flows>1 then return true end
    if type(def.parts)=="table" and type(def.parts.values)=="table" and #def.parts.values>0 then return true end
    if type(def.query)=="table" and type(def.query.joins)=="table" and #def.query.joins>0 then return true end
    return false
end
-- entries ({def=...}) -> {{label,entries}} in the topic order of the source menu; "Sonstiges" last.
function S.topics(entries,lang)
    -- QA-090: the same main categories as the building blocks, in catalog order
    local C,Tree=ns.Catalog,ns.WorkspaceLibraryTree
    local byTop={}
    local other={label=lang=="en" and "Other" or "Sonstiges",entries={}}
    for _,e in ipairs(entries) do
        local id=Tree.top(S.sourceOf(e.def) or "")
        local t=other
        if id then
            if not byTop[id] then byTop[id]={label=C.categories[id][lang=="en" and "en" or "de"],entries={}} end
            t=byTop[id]
        end
        t.entries[#t.entries+1]=e
    end
    local out={}
    for _,id in ipairs(C.order) do if byTop[id] then out[#out+1]=byTop[id] end end
    if #other.entries>0 then out[#out+1]=other end
    return out
end
function S.checkWhere(def,list)
    if type(list)~="table" or #list>8 then return nil end
    local src=S.sourceOf(def)
    if not src then return #list==0 and {} or nil end
    if #list==0 then return {} end
    if not ns.WorkspaceQuery.checkQuery({source=src,where=list}) then return nil end
    return copy(list)
end
function S.titleOf(def,item,lang)
    if item and item.title then return item.title end
    return def.titles and def.titles[lang or "de"] or def.title
end

-- R4-01 (13.12.2026): which recorded types the player's existing components read. Walks every
-- workspace (all pages, the default set when a workspace has no own list yet) and every HUD display,
-- collects each "source" in the definitions (queries, formulas, joins, extra values) and maps the
-- sources to catalog kinds. Returns {[kind]={title,...}} (titles unique, sorted).
local function kindOf(key)
    local C=ns.Catalog
    local k=C and C.kind and C.kind(key) or (type(key)=="string" and key:match("^([^@]+)")) or nil
    return k
end
local function sourcesIn(node,out,depth)
    if type(node)~="table" or depth>16 then return end
    if type(node.source)=="string" then out[node.source]=true end
    if type(node.liveMap)=="table" then
        local m=node.liveMap
        if m.path or m.combat then out.movement=true end
        if m.combat then out.combat_intervals=true end
        if m.gold then
            out.money=true
            out["raw:item.lootposition"],out["raw:item.lootsource"],out["raw:economy.interaction"]=true,true,true
        end
    end
    if type(node.model)=="table" then out.looks=true end
    if node.kind=="path" then
        out.movement=true
        if node.value=="combat" then out.combat_intervals=true end
    end
    for _,v in pairs(node) do if type(v)=="table" then sourcesIn(v,out,depth+1) end end
end
-- With a list of items only those count, without one all workspaces and the HUD.
function S.usedKinds(lang,only)
    local P=ns.WorkspaceProvider
    local used,seen={},{}
    local function add(def,item)
        if type(def)~="table" then return end
        local title=S.titleOf(def,item,lang) or def.id or "?"
        local srcs={}
        sourcesIn(def,srcs,0)
        for id in pairs(srcs) do
            local kinds={}
            local src=P and P.sources and P.sources[id]
            if src then
                for _,key in ipairs(src.types or {}) do local k=kindOf(key); if k then kinds[#kinds+1]=k end end
                if src.raw then kinds[#kinds+1]=src.raw end
            elseif P and P.isRaw and P.isRaw(id) then
                kinds[#kinds+1]=kindOf(id:sub(#P.RAW+1))
            end
            for _,k in ipairs(kinds) do
                used[k]=used[k] or {}
                seen[k]=seen[k] or {}
                if not seen[k][title] then seen[k][title]=true; used[k][#used[k]+1]=title end
            end
        end
    end
    for _,item in ipairs(only or {}) do add((S.get(item.ref)),item) end
    if only then return used end
    local n=workspaceState()
    for _,ws in ipairs(type(n.workspaces)=="table" and n.workspaces or {}) do
        if type(ws)=="table" then
            local lists={}
            if type(ws.items)=="table" then lists[1]=ws.items
            else
                local d={}
                for _,id in ipairs(S.DEFAULT_ITEMS) do d[#d+1]={ref=id} end
                lists[1]=d
            end
            for _,page in pairs(type(ws.pages)=="table" and ws.pages or {}) do
                if type(page)=="table" and type(page.items)=="table" then lists[#lists+1]=page.items end
            end
            for _,list in ipairs(lists) do
                for _,item in ipairs(list) do
                    if type(item)=="table" then add((S.get(item.ref)),item) end
                end
            end
        end
    end
    for _,entry in ipairs(type(n.hud)=="table" and n.hud or {}) do
        if type(entry)=="table" then add(entry.def,entry.item) end
    end
    for _,list in pairs(used) do table.sort(list) end
    return used
end

-- Specification text for an AI of the player's choice --------------------------------------------------
-- R4-41 (owner 13.12.2026): one sentence in plain words that translates the definition literally (source,
-- links, filters, calculation, grouping, period, formula parts). It is a plausibility check: if the sentence
-- makes no sense the component probably makes none either, so it never smooths anything over.
local SW={
    shows={"Zeigt","Shows"},count={"Anzahl","Number of"},sum={"Summe von %s","Sum of %s"},avg={"Durchschnitt von %s","Average of %s"},
    min={"kleinster Wert von %s","Lowest %s"},max={"größter Wert von %s","Highest %s"},distinct={"Anzahl verschiedener %s","Number of distinct %s"},
    latest={"neuester Wert von %s","Latest %s"},
    median={"Median von %s","Median of %s"},percentile={"%d. Perzentil von %s","%dth percentile of %s"},
    stddev={"Standardabweichung von %s","Standard deviation of %s"},variance={"Varianz von %s","Variance of %s"},
    spread={"Spannweite von %s","Range of %s"},gap={"Abstand in Sekunden zum vorherigen Eintrag","seconds since the previous record"},
    diff={"Änderung von %s zum vorherigen Eintrag","change of %s since the previous record"},
    ofGroup={"%s, je %s","%s, per %s"},classStep={"%s in Stufen von %s","%s in steps of %s"},classBins={"%s in Klassen bis %s","%s in classes up to %s"},
    yesterday={"gestern","yesterday"},week={"diese Woche","this week"},lastweek={"letzte Woche","last week"},
    month={"dieser Monat","this month"},lastmonth={"letzter Monat","last month"},shift={"%s, %d Zeiträume davor","%s, %d periods before"},from={"aus „%s“","from \"%s\""},by={"je %s","by %s"},where={"nur wo %s","only where %s"},
    time_during={"je Zeitspanne aus „%s“%s","per time span of \"%s\"%s"},time_overlap={"mit überlappenden Einträgen aus „%s“%s","with overlapping records of \"%s\"%s"},
    time_before={"mit Einträgen aus „%s“ bis %s davor","with records of \"%s\" up to %s before"},time_after={"mit Einträgen aus „%s“ bis %s danach","with records of \"%s\" up to %s after"},
    time_asof={"mit dem letzten Eintrag aus „%s“ davor%s","with the last record of \"%s\" before%s"},asofWithin={" (höchstens %s alt)"," (at most %s old)"},
    spanIn={"nur innerhalb von %s","only inside %s"},spanMinus={"abzüglich %s","minus %s"},spanAnd={" und zugleich "," and at the same time "},spanOr={" oder "," or "},
    setOwn={"eigenen Zeitspannen","own time spans"},setCombat={"Kämpfen","fights"},setActive={"aktiver Spielzeit","active play time"},
    timer={"eine Stoppuhr mit Start, Pause, Weiter und Stopp","a stopwatch with start, pause, resume and stop"},
    andw={" und "," and "},link={"verknüpft mit „%s“ über %s","linked with \"%s\" on %s"},linkLeft={" (auch ohne Treffer)"," (also without a match)"},
    top={"die %d größten","the top %d"},firstKeys={"die ersten %d nach Schlüssel","the first %d by key"},topAll={"sortiert nach Wert","sorted by value"},
    keys={"sortiert nach Schlüssel","sorted by key"},period={"im Zeitraum %s","over %s"},
    per_hour={"%s pro aktiver Spielstunde","%s per active play hour"},div={"%s geteilt durch %s","%s divided by %s"},mul={"%s mal %s","%s times %s"},
    add={"%s plus %s","%s plus %s"},sub={"%s minus %s","%s minus %s"},minOf={"den kleineren Wert von %s und %s","the lower of %s and %s"},
    maxOf={"den größeren Wert von %s und %s","the higher of %s and %s"},neg={"minus %s","minus %s"},abs={"den Betrag von %s","the absolute value of %s"},
    round={"%s gerundet","%s rounded"},ref={"Wert „%s“","value \"%s\""},
    session={"letzte Sitzung","the last session"},today={"heute","today"},all={"gesamte Zeit","all time"},
    minutes={"letzte %d Minuten","the last %d minutes"},hours={"letzte %d Stunden","the last %d hours"},days={"letzte %d Tage","the last %d days"},
    fromTo={"%s bis %s","%s to %s"},since={"seit %s","since %s"},untilT={"bis %s","until %s"},wsRange={"Zeitraum des Workspace","the workspace period"},
    day={"Tag","day"},hour={"Stunde","hour"},minute={"Minute","minute"},weekday={"Wochentag","weekday"},sessionG={"Sitzung","session"},
    metric={"als Zahl","as a number"},list={"als Liste","as a list"},bar={"als Balken","as bars"},line={"als Linie","as a line"},
    table={"als Tabelle","as a table"},timeline={"als Zeitleiste","as a timeline"},map={"als Karte","as a map"},pie={"als Kreis","as a pie"},
    opeq={"ist","is"},opne={"ist nicht","is not"},opcontains={"enthält","contains"},oplt={"kleiner als","less than"},opgt={"größer als","greater than"},
    ople={"höchstens","at most"},opge={"mindestens","at least"},opin={"ist eins von","is one of"},
    live={"die Live-Karte des aktuellen Gebiets mit %s","the live map of the current area with %s"},livePath={"eigenem Weg","own trail"},
    control={"Steuerwert „%s“",'control "%s"'},sinceVar={"seit „%s“",'since "%s"'},
    choose={"%s, umschaltbar mit „%s“ (%s)",'%s, switchable with "%s" (%s)'},
    model_target={"eine 3D-Figur des angewählten Spielers","a 3D figure of the targeted player"},
    ["model_last-kill"]={"eine 3D-Figur des zuletzt besiegten Spielers","a 3D figure of the last defeated player"},
    model_group={"die 3D-Figuren deiner Gruppe nebeneinander","the 3D figures of your group side by side"},
    ["model_last-target"]={"eine 3D-Figur des zuletzt angewählten Spielers","a 3D figure of the last targeted player"},
    model_latest={"eine 3D-Figur des zuletzt inspizierten Spielers","a 3D figure of the last inspected player"},
    model_self={"eine 3D-Figur des eigenen Charakters","a 3D figure of the own character"},
    model_name={"eine 3D-Figur von %s in der aufgezeichneten Ausrüstung","a 3D figure of %s in the recorded gear"},
    layers={"eine Karte mit den Ebenen: %s","a map with the layers: %s"},
    liveCombat={"Kämpfen","fights"},liveGold={"Gold","gold"},route={"eine Route","a route"},layer={"eine Kartenebene mit Markierungen","a map layer with pins"},
    cut={"Ausschnitt von Karte %s","cut of map %s"},cutWhole={"ganze Karte %s","whole map %s"},character={"nur dieser Charakter","this character only"},
    allChars={"alle Charaktere","all characters"},
}
local function sw(key,i,...)
    local t=SW[key]
    local text=t and t[i] or key
    if select("#",...)>0 then return text:format(...) end
    return text
end
local sentenceRange
local function sentenceRangeBase(r,i)
    if type(r)~="table" then return nil end
    if type(r.since)=="string" then return sw("sinceVar",i,r.since) end
    for _,k in ipairs({"minutes","hours","days"}) do
        if type(r[k])=="table" then return sw(k,i,0):gsub("0","["..tostring(r[k].var).."]",1) end
    end
    if r.last=="session" or r.last=="today" or r.last=="all" or r.last=="yesterday" or r.last=="week"
        or r.last=="lastweek" or r.last=="month" or r.last=="lastmonth" then return sw(r.last,i) end
    if type(r.minutes)=="number" then return sw("minutes",i,r.minutes) end
    if type(r.hours)=="number" then return sw("hours",i,r.hours) end
    if type(r.days)=="number" then return sw("days",i,r.days) end
    local function at(t) return (date or os.date)("%d.%m.%Y %H:%M",t) end
    if type(r.from)=="number" and type(r.to)=="number" then return sw("fromTo",i,at(r.from),at(r.to)) end
    if type(r.from)=="number" then return sw("since",i,at(r.from)) end
    if type(r.to)=="number" then return sw("untilT",i,at(r.to)) end
end
function sentenceRange(r,i)
    local text=sentenceRangeBase(r,i)
    if text and type(r.shift)=="number" and r.shift>0 then return sw("shift",i,text,r.shift) end
    return text
end
local function sentenceField(field,i)
    local P=ns.WorkspaceProvider
    local n,inner=tostring(field):match("^link(%d+)%.(.+)$")
    local label=P and P.fieldLabel and P.fieldLabel(inner or field,i==2 and "en" or "de") or tostring(field)
    return n and label.." ("..n..")" or label
end
local function sentenceValue(field,v,i)
    local P=ns.WorkspaceProvider
    if type(v)=="table" then
        if v.var then return sw("control",i,tostring(v.var)) end
        local parts={}
        for k,x in ipairs(v) do if k<=6 then parts[#parts+1]=sentenceValue(field,x,i) end end
        if #v>6 then parts[#parts+1]="…" end
        return table.concat(parts,", ")
    end
    local text=P and P.keyLabel and P.keyLabel(field,v,i==2 and "en" or "de") or tostring(v)
    if type(v)=="string" or tostring(text)~=tostring(v) and not tostring(text):find("^[%+%-]?%d") then return i==2 and '"'..text..'"' or "„"..text.."“" end
    return tostring(text)
end
local function sentenceQuery(q,i)
    local P=ns.WorkspaceProvider
    if type(q)~="table" then return "?" end
    local src=P and P.sources and P.sources[q.source]
    local srcName=src and src.label and src.label[i] or tostring(q.source)
    local m=type(q.measure)=="table" and q.measure or {agg="count"}
    local function groupWord(g)
        if type(g)=="table" and #g>0 then
            local parts={}
            for k,x in ipairs(g) do parts[k]=groupWord(x) end
            return table.concat(parts,sw("andw",i))
        end
        if type(g)=="table" then
            local f=sentenceField(g.field or "?",i)
            if g.step then return sw("classStep",i,f,tostring(g.step)) end
            return sw("classBins",i,f,tostring(type(g.bins)=="table" and g.bins[#g.bins] or "?"))
        end
        return (g=="day" or g=="hour" or g=="minute" or g=="weekday") and sw(g,i) or g=="session" and sw("sessionG",i) or sentenceField(g,i)
    end
    local function measureWord(mm)
        local agg=mm.agg or "count"
        local subject
        if mm.derive=="gap" then subject=sw("gap",i)
        elseif mm.derive=="diff" then subject=sw("diff",i,sentenceField(mm.field or "?",i))
        elseif type(mm.of)=="table" then subject=sw("ofGroup",i,measureWord(mm.of),groupWord(mm.of.group))
        else subject=mm.field and sentenceField(mm.field,i) end
        if agg=="count" then
            if subject then return sw("count",i).." "..subject end
            return sw("count",i)..(i==2 and ' "'..srcName..'"' or " „"..srcName.."“")
        end
        if agg=="percentile" then return sw("percentile",i,tonumber(mm.p) or 0,subject or "?") end
        return sw(agg,i,subject or "?")
    end
    local text=measureWord(m)
    if not ((m.agg=="count" or m.agg==nil) and not m.derive and not m.of) then text=text.." "..sw("from",i,srcName) end
    local parts={text}
    if type(q.joins)=="table" then
        for _,link in ipairs(q.joins) do
            local ls=P and P.sources and P.sources[link.source]
            local keys={}
            local Q=ns.WorkspaceQuery
            for _,pair in ipairs(Q and Q.linkKeysOf and Q.linkKeysOf(link) or {}) do keys[#keys+1]=sentenceField(pair[1],i).." = "..sentenceField(pair[2],i) end
            local Q2=ns.WorkspaceQuery
            local keyList=Q2 and Q2.linkKeysOf and Q2.linkKeysOf(link) or {}
            if link.time then
                -- E04-E06: "with the last kill before", "with kills up to 10 s before"
                local name=ls and ls.label and ls.label[i] or tostring(link.source)
                local within=link.within and (link.within.." s")
                if link.time=="asof" or link.time=="during" or link.time=="overlap" then within=within and sw("asofWithin",i,within) or "" end
                local text=sw("time_"..link.time,i,name,within or "")
                if #keyList>0 then text=text.." ("..table.concat(keys,sw("andw",i))..")" end
                parts[#parts+1]=text..(link.mode=="left" and sw("linkLeft",i) or "")
            else
                parts[#parts+1]=sw("link",i,ls and ls.label and ls.label[i] or tostring(link.source),table.concat(keys,sw("andw",i)))..(link.mode=="left" and sw("linkLeft",i) or "")
            end
        end
    end
    -- E03: "only inside own time spans and at the same time fights, minus active play time"
    if type(q.span)=="table" and type(q.span.of)=="table" then
        local function setWord(set)
            if type(set)~="table" then return "?" end
            local word=set.source=="intervals" and sw("setOwn",i) or set.source=="combat_intervals" and sw("setCombat",i)
                or set.source=="activity" and sw("setActive",i) or tostring(set.source)
            if type(set.where)=="table" and set.where[1] and set.where[1][1]=="category" then word=word.." („"..tostring(set.where[1][3]).."“)" end
            return word
        end
        local list={}
        for n,set in ipairs(q.span.of) do list[n]=setWord(set) end
        local text=sw("spanIn",i,table.concat(list,q.span.mode=="intersect" and sw("spanAnd",i) or sw("spanOr",i)))
        if type(q.span.minus)=="table" and #q.span.minus>0 then
            local cut={}
            for n,set in ipairs(q.span.minus) do cut[n]=setWord(set) end
            text=text..", "..sw("spanMinus",i,table.concat(cut,sw("andw",i)))
        end
        parts[#parts+1]=text
    end
    if type(q.where)=="table" and #q.where>0 then
        local conds={}
        -- an item type is named within its class when the class is filtered too ("Kräuter", not "7/9")
        local cls
        for _,c in ipairs(q.where) do if type(c)=="table" and c[1]=="itemClass" and c[2]=="eq" and type(c[3])=="number" then cls=c[3] end end
        for _,c in ipairs(q.where) do
            if type(c)=="table" then
                local value
                if c[1]=="itemSubclass" and cls and type(c[3])=="number" and P and P.subclassLabel then value="„"..P.subclassLabel(cls,c[3],i==2 and "en" or "de").."“"
                else value=sentenceValue(c[1],c[3],i) end
                conds[#conds+1]=sentenceField(c[1],i).." "..sw("op"..tostring(c[2]),i).." "..value
            end
        end
        parts[#parts+1]=sw("where",i,table.concat(conds,sw("andw",i)))
    end
    if q.group then
        parts[#parts+1]=sw("by",i,groupWord(q.group))
        if type(q.limit)=="number" then parts[#parts+1]=q.sort=="key" and sw("firstKeys",i,q.limit) or sw("top",i,q.limit)
        elseif q.sort=="key" then parts[#parts+1]=sw("keys",i) end
    end
    local r=sentenceRange(q.range,i)
    if r then parts[#parts+1]=sw("period",i,r) end
    return table.concat(parts,", ")
end
local function sentenceFormula(node,i,depth)
    depth=(depth or 0)+1
    if type(node)~="table" or depth>12 then return "?" end
    local function inner(n)
        local t=sentenceFormula(n,i,depth)
        if type(n)=="table" and (n.op or n.query) then return "("..t..")" end
        return t
    end
    if node.query then return sentenceQuery(node.query,i) end
    if node.var then return sw("control",i,tostring(node.var)) end
    if node.switch then
        local names={}
        for k in pairs(type(node.cases)=="table" and node.cases or {}) do names[#names+1]=tostring(k) end
        table.sort(names)
        return sw("choose",i,inner(node.default),tostring(node.switch),table.concat(names,", "))
    end
    if node.const~=nil then return tostring(node.const)..(node.unit and node.unit~="number" and node.unit~="count" and " "..tostring(node.unit) or "") end
    if node.ref then return sw("ref",i,tostring(node.ref)) end
    local a=type(node.args)=="table" and node.args or {}
    if node.op=="per_hour" then
        local t=sw("per_hour",i,inner(a[1]))
        local r=sentenceRange(node.range,i)
        return r and t.." ("..sw("period",i,r)..")" or t
    end
    local map={add="add",sub="sub",mul="mul",div="div",min="minOf",max="maxOf"}
    if map[node.op] then return sw(map[node.op],i,inner(a[1]),inner(a[2])) end
    if node.op=="neg" or node.op=="abs" or node.op=="round" then return sw(node.op,i,inner(a[1])) end
    return "?"
end
function S.sentence(def,lang)
    local i=lang=="en" and 2 or 1
    if type(def)~="table" then return "" end
    local body
    if def.formula~=nil then body=sentenceFormula(def.formula,i)
    elseif def.query~=nil then body=sentenceQuery(def.query,i)
    elseif type(def.liveMap)=="table" then
        local layers={}
        if def.liveMap.path then layers[#layers+1]=sw("livePath",i) end
        if def.liveMap.combat then layers[#layers+1]=sw("liveCombat",i) end
        if def.liveMap.gold then layers[#layers+1]=sw("liveGold",i) end
        body=sw("live",i,table.concat(layers,", "))
    elseif type(def.mapLayers)=="table" then
        local layers={}
        for n,layer in ipairs(def.mapLayers) do
            local r=sentenceRange(layer.range or layer.query and layer.query.range,i)
            layers[n]=ns.WorkspaceMapLayers.label(layer,lang)..(r and " ("..r..")" or "")
        end
        body=sw("layers",i,table.concat(layers,", "))
    elseif def.view=="sankey" then
        body=i==2 and "weighted flows between categories" or "gewichtete Flüsse zwischen Kategorien"
    elseif def.view=="network" then
        body=i==2 and "weighted relationships between nodes" or "gewichtete Beziehungen zwischen Knoten"
    elseif def.view=="timer" then
        body=sw("timer",i)
    elseif def.view=="model" then
        body=sw("model_"..def.model.who,i,def.model.name)
    elseif def.view=="canvas" and type(def.canvas)=="table" then
        -- R4-47: name what lies on the surface, e.g. "a free surface with 1 checklist (3 rows), 2 tables, ..."
        local n={shape=0,text=0,value=0,chart=0,checklist=0,table=0,sheet=0,control=0}
        local rows=0
        for _,piece in ipairs(def.canvas.items or {}) do
            if n[piece.type] then n[piece.type]=n[piece.type]+1 end
            if piece.type=="checklist" and type(piece.rows)=="table" then rows=rows+#piece.rows end
        end
        local words={{"checklist","Checkliste","Checklisten","checklist","checklists"},{"table","Tabelle","Tabellen","table","tables"},{"sheet","freie Tabelle","freie Tabellen","hand-filled table","hand-filled tables"},
            {"value","Zahl","Zahlen","number","numbers"},{"chart","Diagramm","Diagramme","chart","charts"},
            {"control","Bedienelement","Bedienelemente","control","controls"},{"text","Text","Texte","text","texts"},{"shape","Form","Formen","shape","shapes"}}
        local list={}
        for _,w in ipairs(words) do
            local c=n[w[1]]
            if c>0 then
                local s=c.." "..(i==2 and (c==1 and w[4] or w[5]) or (c==1 and w[2] or w[3]))
                if w[1]=="checklist" then s=s..(i==2 and " ("..rows.." rows)" or " ("..rows.." Zeilen)") end
                list[#list+1]=s
            end
        end
        body=(i==2 and "a free surface with " or "eine Freie Fläche mit ")..(#list>0 and table.concat(list,", ") or (i==2 and "nothing" or "nichts"))
    elseif def.route~=nil then body=sw("route",i)
    elseif def.layer~=nil then body=sw("layer",i)
    else body="?" end
    local text=sw("shows",i).." "..body
    if type(def.mapCut)=="table" and def.mapCut.map then
        local P=ns.WorkspaceProvider
        local name=P and P.keyLabel and P.keyLabel("map",def.mapCut.map,i==2 and "en" or "de") or tostring(def.mapCut.map)
        text=text..", "..(def.mapCut.outline and sw("cut",i,name) or sw("cutWhole",i,name))
    end
    if def.scope=="character" then text=text..", "..sw("character",i) elseif def.scope=="all" then text=text..", "..sw("allChars",i) end
    if def.range~=nil then
        local r=sentenceRange(def.range,i)
        if r then text=text..", "..sw("period",i,r) end
    end
    if def.view and SW[def.view] then text=text.." "..sw(def.view,i) end
    if type(def.defs)=="table" then
        local names={}
        for name in pairs(def.defs) do names[#names+1]=tostring(name) end
        table.sort(names)
        for _,name in ipairs(names) do text=text..". "..sw("ref",i,name).." = "..sentenceFormula(def.defs[name],i) end
    end
    return text.."."
end

local VIEW_GUIDE={
    {"metric","Kennzahl: ein Wert, etwa Nettogold pro Stunde.","Metric: one value, such as net gold per hour."},
    {"list","Rangliste: die wichtigsten Gruppen in einer kompakten Liste.","Ranked list: the most important groups in a compact list."},
    {"bar","Balken: Beträge oder Anzahlen verschiedener Gruppen vergleichen.","Bars: compare amounts or counts across categories."},
    {"line","Linie: Verlauf einer Kennzahl über geordnete Zeitabschnitte.","Line: follow one measure across ordered time buckets."},
    {"table","Tabelle: genaue Zahlen je Gruppe ablesen; für mehrere berechnete Spalten siehe Freie Fläche.","Table: read exact values by category; for several computed columns, see free surface."},
    {"timeline","Ereignisliste: einzelne Treffer oder Buchungen in Zeitfolge nachsehen.","Timeline: inspect individual hits or transactions in time order."},
    {"map","Karte: markierte Orte, Laufwege, übereinanderliegende Ebenen oder eigener Ausschnitt.","Map: marked locations, routes, overlaid layers or a custom cut."},
    {"heatmap","Heatmap: das Kartenraster färbt sich nach der Summe oder Anzahl je Ort. Gut für Gold- oder Beuteschwerpunkte.","Heatmap: map cells are coloured by the total or count per location. Useful for gold or loot hotspots."},
    {"histogram","Histogramm: wie oft Werte in Größenklassen fallen, etwa wie häufig kleine oder große Beutel vorkommen.","Histogram: how often values fall into size bands, such as small or large coin drops."},
    {"scatter","Streudiagramm: ein Punkt je Datensatz, zwei Zahlen auf den Achsen. So sieht man Zusammenhänge und Ausreißer.","Scatter plot: one dot per record, with two numbers on the axes. It reveals patterns and outliers."},
    {"boxplot","Boxplot: typische Mitte, mittlere Hälfte und Streuung einer Messreihe, etwa der Tageserlöse.","Box plot: typical middle, middle half and spread of a series, such as daily earnings."},
    {"sankey","Sankey: Mengenflüsse zwischen Stufen. Breite Bänder stehen für mehr, etwa bei Gold aus Quellen und zu Ausgaben.","Sankey: flows between stages. Wider bands show larger amounts, such as gold flowing from sources to spending categories."},
    {"network","Beziehungsnetz: wer oder was mit wem verbunden ist. Geeignet für Beziehungen, etwa wiederholte Begegnungen.","Network: which people or categories connect to each other, such as repeated encounters."},
    {"pie","Ringdiagramm: Anteile weniger Kategorien an derselben Gesamtsumme.","Donut chart: shares of the same total across a few categories."},
    {"canvas","Freie Fläche: mehrere Werte, Diagramme, Tabellen, Texte und Bedienelemente in einer gestalteten Karte.","Free surface: combine values, charts, tables, text and controls on one designed card."},
    {"timer","Stoppuhr: Farmrunden starten, pausieren und stoppen. Die Zeitspannen sind auswertbar.","Stopwatch: start, pause and stop farm runs; query their recorded spans."},
    {"model","3D-Figur: das verfügbare oder aufgezeichnete Aussehen eines Charakters ansehen.","3D figure: inspect a character's available or recorded appearance."},
}

-- QA-135: 53,000 characters were refused by AIs without an account. part: nil = everything, "short" = what nearly
-- every wish needs (below S.FREE_LIMIT), "rest" = what the short version leaves out. short + rest = everything.
S.FREE_LIMIT=29500
S.RARE_SOURCES={action_slots=true,collection=true,key_bindings=true,key_use=true,pvp_objective=true,pvp_queue=true,pvp_week=true,
    combat_sessions=true,combat_events=true,farm_values=true,xp_kills=true,span_time=true,achievements=true,duels=true}
function S.describe(lang,part)
    local de=lang~="en"
    local P=ns.WorkspaceProvider
    local out={}
    local function add(s) if part~="rest" then out[#out+1]=s end end
    local function more(s) if part~="short" then out[#out+1]=s end end
    if part=="rest" then
        more(de and "# OmniView Component Specification · Zusatz zur Kurzfassung\nErgänzt die Kurzfassung, die der Nutzer dir schon gegeben hat. Alle Regeln von dort gelten weiter."
            or "# OmniView Component Specification · supplement to the short version\nAdds to the short version the player already gave you. All its rules still apply.")
    end
    add("# OmniView Component Specification · component/1 and component/2")
    -- QA-135: without this sentence Gemini once refused the bare list of rules (17.12.2026)
    add(de and "Ich spiele World of Warcraft und nutze das Add-on OmniView, das meine Spieldaten anzeigt. Ich möchte, dass du mir dafür ein Anzeige-Element als JSON baust. Unten steht, wie das Format aussieht, ganz am Ende mein Wunsch."
        or "I play World of Warcraft and use the add-on OmniView, which displays my game data. I want you to build a display element for it as JSON. The format is described below, my wish is at the very end.")
    add(de and "Hilf zuerst zu klären, was der Nutzer aus seinen Spieldaten erfahren will. Bestimme sinnvolle Quelle, Messwert, Zeitraum und Vergleich. Sage bei Bedarf, was aufgezeichnet sein muss, was nur geschätzt ist und was OmniView mit diesen Daten nicht beantworten kann."
        or "First understand what the player wants to learn from their game data. Identify the source, measure, period and comparison. When relevant, explain the required recorded data, any estimates and what OmniView cannot answer with the available fields.")
    add(de and "Wenn der Nutzer eine Darstellung nennt, behalte sie bei, sofern sie passt. Ist der Wunsch offen, empfehle eine passende Darstellung und erkläre in Alltagssprache kurz, was man darin erkennt. Biete bei einer sinnvollen Alternative höchstens zwei Optionen und den Unterschied an. Frage nur nach, wenn die Wahl oder eine unklare Messgröße das Ergebnis wesentlich ändert. Eine ausdrückliche Bitte um reines JSON hat Vorrang."
        or "Honour an explicitly requested view when it fits. For an open request, recommend a suitable view and explain what the player can see in plain language. Offer at most two meaningful alternatives and explain the trade-off. Ask only when the choice or an ambiguous measure materially changes the result. An explicit request for JSON only takes precedence.")
    add(de and "Sobald die Wahl klar ist, liefere genau EIN gültiges JSON-Objekt, eine Komponente, ein Paket oder einen ganzen Workspace. Nach einer kurzen Beratung kommt das JSON allein in einen eigenen Codeblock. Ohne Erklärung oder bei „nur JSON“ steht es allein in der Antwort. Keine Kommentare, Platzhalter oder null im Import. Nutze nur dokumentierte Schlüssel, Quellen und Felder. Einfügen unter Workspace → Bibliothek → Importieren."
        or "Once the choice is clear, return exactly ONE valid JSON object, a component, a package or a complete workspace. After any explanation, put the JSON alone in its own code block. For a JSON-only request, return only the object. No comments, placeholders or null in the import. Use only documented keys, sources and fields. Paste under Workspace → Library → Import.")
    if part=="short" then
        add(de and "Das ist die Kurzfassung. Sie reicht für fast alle Wünsche. Nicht enthalten: Rohquellen (raw:…), die Ansichten network, sankey und boxplot, ganze Workspaces, Kartenausschnitte, Bedienelemente (controls), Zeitmengen. Braucht der Wunsch davon etwas, erfinde nichts, sondern bitte den Nutzer, im selben Fenster von OmniView „Zusatzteil“ zu wählen, den Text zu kopieren und hier einzufügen."
            or "This is the short version. It is enough for nearly every wish. Not included: raw sources (raw:…), the views network, sankey and boxplot, complete workspaces, map cuts, controls, time sets. If the wish needs one of these, invent nothing and ask the player to pick \"Supplement\" in the same OmniView window, copy the text and paste it here.")
    end
    add("")
    add(de and "## Welche Darstellung beantwortet die Frage?" or "## Which view answers the question?")
    for _,view in ipairs(VIEW_GUIDE) do
        add("- "..view[1].." · "..view[de and 2 or 3])
    end
    add("")
    add("## Component")
    add('{"omniview":"component/1","id":"<a-z0-9-_, max 40>","title":"<max 40, no pipe character>","view":"metric|list|bar|line|table|timeline|map|pie",')
    add(' "formula":FORMULA (metric only), "defs":{"name":FORMULA} (optional, metric only),')
    add(' "query":QUERY with "group" (list/bar/line/table/pie; pie = ring chart of the largest 6 groups plus "other"; timeline: group optional, names each event, limit sets page size 1..500 (default 60), mouse wheel pages and Ctrl+wheel zooms), "unit":UNIT (optional), "labels":"cause" (optional, money by cause),')
    add(' map = location of kills (query source kills; optional where and range) or a component/2 static route (route.version=1, ordered segments with map and integer points [x,y] in 0..100000). Routes contain geometry only.')
    add(' A component/2 map can instead use "liveMap":{"path":true,"combat":true,"gold":true} for the current character and area. Set at least one layer true. Omit query, route and layer. Use "range":{"last":"session"} for this session. This shares settings only.')
    more(' Map cut (component/2, map only): "mapCut":{"map":UIMAPID} shows only that map, fixed (e.g. Durotar = its zone map). Add "box":[x1,y1,x2,y2] with the game\'s map coordinates 0..100 (as shown by /way or coordinate add-ons, x to the right, y down) to show only that rectangle, e.g. a district of a city; or "outline":[x1,y1,x2,y2,...] with 3 to 160 points in 0..1 for any shape. Without a frame and header, only the cut is drawn; with liveMap the trail, fights and gold of that map appear inside it. UIMAPID is the numeric uiMapID of the game (Durotar 1411, Orgrimmar 1454, The Barrens 1413, Elwynn Forest 1429, Stormwind City 1453); if unsure, ask the user. An exported cut block already contains its mapCut: keep map and outline unchanged when the user asks to show something else on it.')
    add(' A component/2 map can instead use "mapLayers":[LAYER,...] (1..6, drawn in order, all maps with data, legend with on/off). Omit query, route and liveMap. LAYER = {"kind":"path"|"points"|"cells", "label":"<max 40>", "color":"#rrggbb", "alpha":0.1..1, "hidden":true (starts switched off), "range":RANGE (own period, otherwise the component period)}.')
    add('  kind path = own recorded trail of the selected character(s). Optional "size":1..24 (line width), "value": "speed" (percent of normal running speed) | "combat" | {"source":SOURCE,"field":NUMERIC FIELD,"mode":"last" (value known at that moment, at most "within" seconds old, default 300) | "rate" (amount per hour in a window of "within" seconds, default 120),"where":CONDITIONS}: colours the trail from blue (low) to red (high). Example gold production: {"source":"money","field":"amount","mode":"rate"}.')
    add('  kind points = each record as a marker. Needs "query" with only source, where, range, measure; the source must have the fields map, x and y. "display":"each" (single markers) or "cluster" (default; groups split when zooming in), "size":4..24, "show":FIELD (name in the tooltip). kind cells = the same query added up in a grid: "cells":5..60 per side (default 20), "numbers":true writes the value into each cell. Example for farm routes of two days: two path layers with "range":{"last":"today"} and {"last":"yesterday"} in different colours.')
    add('  Positions are places of the own character. For source players say "place of the encounter", never "position of the other player".')
    more(' Combat marks use the first recorded position during each completed fight. Gold is confirmed money at loot windows, grouped by display proximity. Unknown positions and modelled gains are excluded.')
    more(' Text rectangles, icons and arrows accept optional integer "rot" from 0 to 359 degrees counterclockwise relative to their original orientation.')
    more(' Manual map marks in component/2: "layer":{"version":1,"map":UIMAPID,"pins":[{"x":10000,"y":25000,"shape":"diamond","color":"amber","label":"Start"}],"edges":[]}. Coordinates are integers 0..100000. Pin shapes square/diamond/cross; colours amber/cyan/rose/white. Edges {"from":1,"to":2,"arrow":true} use 1-based pin indices; max 60 pins and 100 edges. A layer can overlay a kill query or a route.')
    add(' line = values over time (group minute/hour/day, sort key); table = key, value, count, share; timeline = individual events on a time axis, paged (default 60 per page).')
    add(' "range":RANGE (optional, fixed period; otherwise the workspace period), "caption":"<max 200>", "description":"<max 200>", "style":STYLE (optional)}')
    add("## STYLE")
    add(de and 'Alle Angaben optional, Farben als "#rrggbb". Übersetze Wünsche des Nutzers wie „Balken schmaler“, „grüne Balken“, „jeder Balken eine andere Farbe“, „dickere Linie“, „Werte an die Balken“, „dunkler Hintergrund“ in diese Felder.'
        or 'All optional, colours as "#rrggbb". Translate the user\'s wishes such as "thinner bars", "green bars", "each bar its own colour", "thicker line", "values on the bars", "darker background" into these fields.')
    add('{"accent":"#rrggbb" (main colour: bars, line, points, metric value), "colors":["#rrggbb",...] (1-12, bars and pie slices take them in turn),')
    add(' "border":"#rrggbb", "borderWidth":1-8, "cornerRadius":0-24 (rectangles, pixels),')
    more(' "outline":[[0,0],[1000,200],[850,1000],[0,900]] (optional custom unfilled outline instead of shape, 3-16 points in per mille, closes automatically, omit cornerRadius),')
    add(' "barWidth":2-48 (max bar width in pixels, default 48), "barGap":0-20 (pixels between bars), "lineWidth":1-6 (line chart, default 2),')
    add(' "valueLabels":true/false (bar labels), "durationClock":true/false (display seconds as H:MM:SS), "text":"#rrggbb" (title colour), "background":"#rrggbb" (card background)}')
    add(de and 'Unbekannte Stilfelder werden abgelehnt. Was hier nicht steht (Schriftfamilie, Verläufe), geht nicht; sag das dem Nutzer statt es zu erfinden.'
        or 'Unknown style keys are rejected. Anything not listed (font families, gradients) is not possible; tell the user instead of inventing keys.')
    add("## component/2")
    add('Same fields as component/1, plus optional "shape": "rect", "round", "diamond", "triangle", "hexagon", "octagon", "pentagon", "star", "shield", "none", "free". With "free" add "contour":[x1,y1,x2,y2,...], 3..160 points in 0..1 of the element (x right, y down, closes by itself). "turn":0..359 turns the whole element clockwise with its contents. Frame, mouse area and grips follow the shape.')
    add([=[Component v2 optional "visible":CONDITION, "rules":[{"when":CONDITION,"style":{"background":"#ff8800","alpha":80,"caption":"Warning"}}]. Up to 8 rules, later matching styles win. Style keys background, border, text, accent (#rrggbb), alpha (0..100), caption, icon (part icon ID), hide:true. Hidden HUD cards disappear, workspace cards stay editable.]=])
    add([=[CONDITION: {"state":"combat","is":true}, {"event":"loot","over":5000,"seconds":10}, {"target":"Name"}, {"timer":true} or timer ID, {"value":"self","between":[10,20]} (upper exclusive), {"value":{"game":"powerPct"},"op":"lt","to":25}, or value=FORMULA. Ops lt/le/gt/ge/eq/ne. Combine via {"all":[...]}, {"any":[...]}, {"not":CONDITION}. Depth 6, 16 children. Compare raw units (gold in copper).]=])
    more([=[Optional rule style "parts":{"value":{"color":"#ff8800"},"label1":{"hide":true}} affects individual title, meta, value, caption, label1..8 and value1..6. Each accepts color and/or hide (boolean).]=])
    add("Events (something just happened; counts for \"seconds\" 1-"..ns.WorkspaceTriggers.MAX_SECONDS..", without seconds for the rest of the session): "..table.concat(ns.WorkspaceTriggers.EVENTS,", ")..'. "over" only with loot: worth at least this many copper. Use them in "visible" for displays that pop up, e.g. "visible":{"any":[{"state":"battleground"},{"event":"player-kill","seconds":10}]}. city = capital, world = outdoors, dungeon/raidinstance/battleground/arena = inside one. player-kill = own or pet kill outdoors, or a duel won.')
    add("States: "..table.concat(ns.WorkspaceConditions.STATE_ORDER,", ")..". Game values: healthPct, powerPct, level, money, freeBagSlots, targetHealthPct.")
    more([=[Component v2 "interaction":{"send":"mob"} on a single-field grouped chart/table publishes its clicked key. A second click clears it. Add "interaction":{"listen":"mob","field":"npc"} to receivers. Optional "toggle":"detail" adds a workspace switch. Use {"variable":"detail"} or {"variable":"mob","equals":123} as CONDITION. Variable names start with letter or underscore, then letters/digits/_/-, max 32. Values stay in the current workspace session.]=])
    add('Optional "scope": "character" or "all". If absent the instance uses the workspace character filter.')
    add('Optional "parts": title, meta, value (metric), chart (list/bar/line/table/timeline/map), axis (bar/line/timeline), caption, menu; each uses RECT.')
    add('RECT = {"x":0,"y":0,"w":1000,"h":1000,"align":"LEFT/CENTER/RIGHT","hide":false}.')
    add('Coordinates are per mille of the block; origin top left. x/y/w/h are required. Omitted built-in parts use the default layout.')
    add('Text and icon rectangles can set "color" and "bg" as "#rrggbb". Chart and axis boxes support "bg".')
    add('parts.labels: up to '..ns.WorkspaceParts.MAX_LABELS..' RECTs with "text" (max '..ns.WorkspaceParts.MAX_LABEL_TEXT..' bytes) and optional "color":"#rrggbb".')
    add('A label may use "icon" instead of "text". Allowed icons: '..table.concat(ns.WorkspaceLayout.ICONS,", ")..'. No paths.')
    add('Text rectangles (title, meta, value, caption, labels and values) may set integer "fontSize" 6 to 96. Text shrinks to fit. Omit for automatic size.')
    add('parts.values: up to '..ns.WorkspaceParts.MAX_VALUES..' RECTs with "formula":FORMULA and optional "unit", "color". Same period and character filter as the card.')
    add('parts.arrows: up to '..ns.WorkspaceParts.MAX_ARROWS..' RECTs with "direction":"right/left/up/down" and optional "color".')
    add('{"omniview":"component/2","id":"loot-overview","title":"Loot overview","view":"bar","query":{"source":"kills","group":"name"},"parts":{"chart":{"x":30,"y":220,"w":940,"h":500},"axis":{"x":30,"y":220,"w":940,"h":500},"values":[{"x":30,"y":750,"w":940,"h":200,"formula":{"query":{"source":"money","measure":{"agg":"sum","field":"income"}}}}]}}')
    add("## Package")
    add('{"omniview":"package/1","name":"<max 40>","components":[COMPONENT, ...]} (max '..S.MAX_PACKAGE..")")
    more(de and "## Ganzer Workspace" or "## Complete workspace")
    more(de and 'Nutze "workspace/2", wenn der Nutzer ausdrücklich ein neues Dashboard mit festem Layout, mehreren Seiten oder Notizen will. Für mehrere einzelne Bausteine im bestehenden Workspace genügt "package/1". Der gleiche Import legt bei workspace/2 einen neuen Workspace an.'
        or 'Use "workspace/2" when the player asks for a new dashboard with a fixed layout, multiple pages or notes. Use "package/1" for several individual components in an existing workspace. The same importer creates a new workspace for workspace/2.')
    more('Workspace name max 24; range is "session", "today", "week", "all" or {from,to} in epoch seconds; scope is "all" or "character". Pages (1..'..ns.WorkspaceLayout.MAX_PAGES..') have name, layout (grid or canvas), items and optional notes. The item ref must match a bundled component id or a known built-in. In grid layout, pos={x,y,w,h} uses integer grid cells across '..ns.WorkspaceLayout.COLS..' columns, origin top left. For custom notes or free placement, keep the geometry of the player’s workspace export. HUD placement is done in the client.')
    more('{"omniview":"workspace/2","name":"Farm overview","range":"today","pages":[{"name":"Today","layout":"grid","items":[{"ref":"qa-farm-kills","pos":{"x":0,"y":0,"w":8,"h":5}}]}],"components":[{"omniview":"component/2","id":"qa-farm-kills","title":"Kills today","view":"metric","formula":{"query":{"source":"kills"}}}]}')
    add("## QUERY")
    add('{"source":SOURCE,"where":[[FIELD,OP,VALUE],...] (max 16),"group":FIELD|"day"|"hour"|"minute"|"weekday"|"session",')
    add(' "measure":{"agg":"count|sum|avg|min|max|distinct|latest|median|percentile|stddev|variance|spread","field":FIELD} (default count; activity and combat_time: sum; latest = most recent value, e.g. current ammunition quantity),"sort":"value|key","limit":1-'..ns.WorkspaceQuery.MAX_LIMIT..',"range":RANGE}')
    -- Paket 3 (E07-E11, E29): the calculation core, described for the AI with one example each
    add('Statistics: "median", "percentile" with "p":1-99 (e.g. {"agg":"percentile","p":90,"field":"amount"}), "stddev"/"variance" (sample), "spread" = highest minus lowest. They need a numeric field.')
    more('Previous record: "derive":"gap" = seconds since the previous matching record (no field), "derive":"diff" = change of FIELD since the previous record; "agg" then runs over these values, within each group. E.g. median time between kills {"agg":"median","derive":"gap"}; largest gold drop {"agg":"min","derive":"diff","field":"amount"}.')
    add('Aggregate of aggregates: "of":{"agg":INNER,"field":FIELD?,"group":GROUP} computes INNER per GROUP first, then "agg" over those values. E.g. average gold per day {"agg":"avg","of":{"agg":"sum","field":"amount","group":"day"}}; best day {"agg":"max","of":{...}}. Not together with "derive".')
    add('GROUP may be a list of up to '..ns.WorkspaceQuery.MAX_GROUP_PARTS..' parts ("group":["zone","name"], key "Zone · Name") and a part may be a value class {"field":FIELD,"step":N} or {"field":FIELD,"bins":[0,100,1000]} (up to '..ns.WorkspaceQuery.MAX_BINS..' rising limits, keys "< 0", "0–100", "≥ 1000"). Classes and time groups are sorted in their own order.')
    more(de and 'Für das 2D-Netz nutze view "network" in component/2 mit flows in stage 1. Das Netz fasst Richtungen desselben Paars zusammen. network kann size (weight|degree|uniform), strength (weight|uniform), color (weight|uniform) und labels (auto|always|hover) festlegen.'
        or 'Use view "network" in component/2 for a 2D graph with flows in stage 1. The graph combines opposite directions of a pair. network can set size (weight|degree|uniform), strength (weight|uniform), color (weight|uniform), and labels (auto|always|hover).')
    more(de and 'Für Sankey nutze view "sankey" in component/2. flows enthält bis zu sechs Flüsse mit stage (1 oder 2), from, to und query. from und to sind Feldnamen oder feste Knoten wie {"label":"Goldbestand"}. Ein Fluss verbindet seine Stufe mit der folgenden Spalte. Alle Abfragen verwenden dieselbe Einheit. Nutze Anzahl, Summe oder letzten Wert für nichtnegative Gewichte.'
        or 'Use view "sankey" in component/2. Set flows to up to six flows with stage (1 or 2), from, to, and query. Endpoints are field names or fixed nodes like {"label":"Wallet"}. Each flow runs from its stage to the next column. Queries share a unit and use count, sum, or latest over nonnegative weights.')
    more(de and 'Für einen Boxplot nutze view "boxplot" in component/2. query.measure ist {"agg":"median","field":FIELD} oder nutzt of für einen Wert je Gruppe, etwa den Goldbetrag je Farmrun. Die Box zeigt das untere Quartil, den Median und das obere Quartil. Die Linien enden beim letzten Wert innerhalb von 1,5 Quartilsabständen.'
        or 'Use view "boxplot" in component/2. Set query.measure to {"agg":"median","field":FIELD} or use of for one value per group, such as total gold per farm run. The box shows the lower quartile, median and upper quartile. Whiskers end at the last observation within 1.5 interquartile ranges.')
    add(de and 'Für ein Streudiagramm nutze view "scatter" in component/2. axes benennt zwei numerische Felder aus query, zum Beispiel {"x":"t","y":"amount"}. Felder aus einer Verknüpfung sind ebenfalls möglich. Zeilen ohne beide Messwerte erscheinen nicht als Punkt.'
        or 'Use view "scatter" in component/2. In axes choose two numeric fields from query, for example {"x":"t","y":"amount"}. Joined fields work too. Rows that lack either measurement do not become points.')
    add(de and 'Für ein Histogramm nutze view "histogram" in component/2 mit query.group wie {"field":"amount","bins":[0,100,200,300]}. measure ist {"agg":"count"}. Aus 0,100,200 werden die Klassen unter 0, 0 bis 100, über 100 bis 200 und über 200. Für eine feste Klassenbreite nutze step anstelle von bins.'
        or 'Use view "histogram" in component/2 with query.group such as {"field":"amount","bins":[0,100,200,300]} and measure {"agg":"count"}. Limits 0,100,200 yield below 0, 0 through 100, above 100 through 200, and above 200. Use step in place of bins for a fixed class width.')
    add(de and 'Für eine Heatmap nutze view "heatmap" in component/2. query braucht eine Quelle mit normalisierten Positionsfeldern map, x und y. Nutze count oder sum, avg, min, max, latest für ein numerisches Feld. Die Gruppierung ist das Kartenraster. Zeitraum, Filter und Beutebewertung gehören in query. "cells":5..60 legt die Felder je Kartenseite fest (Standard 20, 40 = fein).'
        or 'Use view "heatmap" in component/2 with a query whose source has normalized map, x and y fields. Use count, or sum, avg, min, max or latest over a numeric field. The map grid supplies the grouping. Set range, filters and loot valuation in query. "cells":5..60 sets the cells per map side (default 20, 40 = fine).')
    add(de and 'Das Positionsfeld map identifiziert die Spielkarte. Die Werte x und y liegen zwischen 0 und 1. Bei Beute, Angeln und zugeordnetem Beutegold bezeichnen sie den Standort des Spielers beim Öffnen der Beute. Bei einer Begegnung zeigen sie den Standort des beobachtenden Spielers. Fehlende Koordinaten bleiben leer.'
        or 'The map field identifies the game map. The x and y values range from 0 to 1. Loot, fishing and attributed gold carry the player position when the loot window opened. An encounter carries the observer position. Missing coordinates stay empty.')
    add(de and 'Quellen verbinden: "joins":[{"source":"kills","left":"killSeq","right":"seq"}]. Aufeinanderfolgende Verknüpfungen erlauben link1.Feld, link2.Feld usw. als linke Schlüssel. Verbundene Felder lassen sich in Filter, Gruppe und Berechnung verwenden.'
        or 'Join sources: "joins":[{"source":"kills","left":"killSeq","right":"seq"}]. Successive joins may use link1.field, link2.field, and so on as left keys. Use joined fields in filters, grouping and measures.')
    more(de and 'Jede Kombination gleicher, typkompatibler Schlüssel zählt. Nutze distinct(seq), um Datensätze der Hauptquelle nur einmal zu zählen. Zeitraum und Zeitgruppen beziehen sich auf die Hauptquelle. Maximal '..ns.WorkspaceQuery.MAX_JOINS..' Verknüpfungen pro Abfrage.'
        or 'Each combination of equal keys of compatible types counts. Use distinct(seq) to count records from the main source once. The date range and time grouping refer to the main source. Up to '..ns.WorkspaceQuery.MAX_JOINS..' joins per query.')
    more(de and 'Mehrere Schlüssel: {"source":"kills","on":[["killSeq","seq"],["actor","actor"]]}. Alle Feldpaare müssen übereinstimmen. Bis zu drei Feldpaare pro Verknüpfung.'
        or 'Multiple keys: {"source":"kills","on":[["killSeq","seq"],["actor","actor"]]}. Every pair must match. Up to three field pairs per join.')
    more(de and 'Mit "mode":"left" bleiben Zeilen ohne Treffer erhalten. link1.matched ist genau dann wahr, wenn die erste Quelle einen Treffer hat. Filter auf verbundene Felder werden auch bei fehlendem Treffer angewendet.'
        or 'Use "mode":"left" to keep records with no match. link1.matched is true when the first join has a matching record. Filters on joined fields still apply when a match is missing.')
    -- Paket 4 (E01-E06): time spans and links by time
    add('Time links: a join with "time" instead of (or in addition to) keys. "during" = the record lies in a span of the joined span source (intervals, combat_intervals; pauses of own spans excluded); "overlap" = two span sources overlap; "before"/"after" with "within":SECONDS (1-86400) = records up to N seconds before/after; "asof" = the last joined record up to the record (optional "within" as maximum age). Records of different characters never link. linkN.offset = seconds between them (overlap: overlapping seconds). E.g. own casts 5 s before each death {"source":"life","where":[["state","eq","dead"]],"joins":[{"source":"raw:player.cast","time":"before","within":5}],"group":"link1.spell"}; gold per run {"source":"money","joins":[{"source":"intervals","time":"during"}],"group":"link1.name","measure":{"agg":"sum","field":"amount"}}; median of runs {"agg":"median","of":{"agg":"sum","field":"amount","group":"link1.id"}}.')
    more('Time sets: "span":{"of":[SET,...],"mode":"union|intersect","minus":[SET,...]} keeps only records whose time lies in the set (up to '..ns.WorkspaceQuery.MAX_SPAN_SETS..' sets each). SET = {"source":"intervals|combat_intervals|activity","where":[...]?}. Source "span_time" measures the length of the set in seconds (needs "span"; group only by time). E.g. clean farm time {"source":"span_time","span":{"of":[{"source":"intervals","where":[["category","eq","Farmen"]]}],"minus":[{"source":"combat_intervals"}]}}; gold per clean farm hour = sum(money.amount) with the same span divided by it, times 3600.')
    more('Derived spans of a row source work with time joins, span sets and as a source. The separator is U+007C (vertical bar), written as a Unicode escape in JSON below. An empty BY keeps all rows together. A span never crosses a session; an open span ends with its session. Fields: first record fields plus start, seconds, count, open.')
    more([=[From each record to the next with the same BY: "spans\u007cnext\u007cSOURCE\u007cBY". Example equipment states: "spans\u007cnext\u007cgear\u007c". From FIELD=START to FIELD=STOP: "spans\u007cpair\u007cSOURCE\u007cBY\u007cFIELD\u007cSTART\u007cSTOP". Group consecutive records no more than SECONDS apart: "spans\u007cgap\u007cSOURCE\u007cBY\u007cSECONDS".]=])
    more([=[Unique pairs: time join "unique":FIELD keeps only matches that sort after the record's own field (no self-pairs or reversed duplicates). For players seen together, query "spans\u007cpair\u007craw:combat.presence\u007cguid\u007cstage\u007cappeared\u007cremoved", join the same source with "time":"overlap","unique":"guid", group by ["guid","link1.guid"], and sum "link1.offset".]=])
    add('3D figure of a player in recorded gear: {"omniview":"component/2","view":"model","model":{"who":"target"|"last-target"|"latest"|"self"|"last-kill"|"group"|"name","name":"PLAYER" (only with who name),"self":true (only with who group: own figure too)}, "id":..., "title":...}. No query or formula. target = current target, last-target = last targeted player, latest = last inspected player, last-kill = last player defeated in world PvP or a duel, group = up to five figures of the party side by side, growing and shrinking with it. The player can turn, zoom, pick another recorded player and step through older snapshots on the card. Source "looks" counts these snapshots.')
    add('Source "intervals" = own time spans from stopwatch components (id, name, category, start, seconds = active, paused, total, running). A stopwatch component: {"omniview":"component/2","view":"timer","timer":{"category":"Farmen","auto":{"idle":300,"resume":"activity|combat","zone":true}}} (all optional; idle in seconds 60-7200, resume needs idle). Its buttons start, pause, resume and stop a span; recording runs on independently.')
    add('OP: eq ne lt le gt ge in contains ("in" takes an array of up to 64 values). sum/avg/min/max need a numeric field.')
    add('RANGE: {"last":"session|today|yesterday|week|lastweek|month|lastmonth|all"} | {"minutes":N} | {"hours":N} | {"days":N} | {"from":EPOCH,"to":EPOCH}; weeks start Monday 00:00. "shift":N moves the window back by N of its own lengths: {"days":7,"shift":1} = the 7 days before the last 7, {"last":"week","shift":1} = last week. Compare periods with a formula, e.g. {"op":"sub","args":[{"query":{...,"range":{"last":"week"}}},{"query":{...,"range":{"last":"week","shift":1}}}]}. Every QUERY may have its own "range" (a sub-formula over another period than the card); {"op":"per_hour","range":RANGE,...} divides by the active time of that period, e.g. the pace of the last 10 minutes next to the whole session.')
    add('Duration: give "unit":"seconds" (shown as "1 h 20 min"). Time left = stock / use per hour * 3600, e.g. {"op":"mul","args":[{"op":"div","args":[STOCK,{"op":"per_hour","range":{"minutes":10},"args":[USE]}]},{"const":3600}]} with "unit":"seconds"; STOCK can be {"measure":{"agg":"latest","field":...}}. Raw sources "raw:<type>" (see sources) give every recorded field, e.g. the ammunition slot quantity or every Auto Shot.')
    add(de and 'Zeitachse pro Minute: "group":"minute","sort":"key","limit":N mit "range":{"hours":1} (N=60). Minuten ohne Eintrag zählen als 0 (bei count und sum), es bleiben die neuesten N Minuten. Für Stunden/Tage group "hour"/"day". Gruppiere nie nach dem Zeitstempel "t": das ergibt einen Balken je Eintrag.'
        or 'Time axis per minute: "group":"minute","sort":"key","limit":N with "range":{"hours":1} (N=60). Minutes without records count as 0 (count and sum); the newest N minutes are kept. For hours/days use group "hour"/"day". Never group by the timestamp "t": that gives one bar per record.')
    more(de and 'Verfolgte Quest: Verwende ["trackedQuest","eq",true] in money oder loot. Die Auswahl folgt der aktuell hervorgehobenen Quest des eigenen Charakters. lootQuest und lootQuestName sind aus einem Monster-Zielzuwachs abgeleitet und können fehlen.'
        or 'Tracked quest: Use ["trackedQuest","eq",true] on money or loot. It follows the current character\'s focused quest. lootQuest and lootQuestName are inferred from monster objective progress and can be missing.')
    more(de and 'Nutze für Gold und Gegenstände eine Liste für loot, gruppiert nach variantRef, mit sum(quantity), und einen dynamischen Wert in parts.values für sum(money.income). Setze den Quest-Filter in beiden Abfragen.'
        or 'For gold and items, use a loot list grouped by variantRef with sum(quantity) and a dynamic value in parts.values for sum(money.income). Set the quest filter in both queries.')
    more(de and 'Im erweiterten Editor: Goldabfrage als eigene Kennzahl speichern, dann im Listenbaustein unter + Kennzahl auswählen.'
        or 'In the advanced editor, save the gold query as a custom metric, then select it under + Value in the list component.')
    add("## FORMULA")
    add('{"query":QUERY without group} | {"const":N} | {"ref":"name"} | {"op":"add|sub|mul|div|min|max","args":[A,B]} | {"op":"neg|abs|round","args":[A]} | {"op":"per_hour","args":[A]} (per active play hour)')
    add("add/sub/min/max need equal units. div of equal units gives ratio. Division by zero or no data shows a dash, never 0.")
    add("## SOURCES")
    if part=="rest" then more("## SOURCES") end
    if part=="short" then
        add(de and "Quellen mit * haben zusätzlich die Felder actor, seq, session und t (Zeitpunkt), alle int." or "Sources marked * also have the fields actor, seq, session and t (time), all int.")
    end
    local ids,raws={},{}
    if P.syncRaw then P.syncRaw() end
    for id in pairs(P.sources) do
        if P.isRaw(id) then raws[#raws+1]=id elseif not P.sources[id].derived then ids[#ids+1]=id end
    end
    table.sort(ids)
    table.sort(raws)
    for _,id in ipairs(ids) do
        local s=P.sources[id]
        local fields={}
        local names,sourceFields={},ns.WorkspaceQuery.sourceFields(id)
        for f in pairs(sourceFields) do names[#names+1]=f end
        table.sort(names)
        local common=part=="short" and sourceFields.actor and sourceFields.seq and sourceFields.session and sourceFields.t
        for _,f in ipairs(names) do
            local m=sourceFields[f]
            if not (common and (f=="actor" or f=="seq" or f=="session" or f=="t")) then fields[#fields+1]=f..":"..m[1]..(m[2] and "("..m[2]..")" or "") end
        end
        local put=S.RARE_SOURCES[id] and more or add
        put("- "..id..(common and "*" or "").." ("..(de and s.label[1] or s.label[2]).."): "..(#fields>0 and table.concat(fields,", ") or (de and "keine Felder, misst Sekunden" or "no fields, measures seconds")))
    end
    -- Include known schemas even when there are no indexed rows yet.
    more("## RAW SOURCES")
    more(de and 'Rohquellen haben eine Zeile je Journalzeile. Alle hier bekannten Schemata sind aufgeführt, auch ohne bisher indexierte Zeilen. Die Anzahl ist ein Indexhinweis, kein Nachweis vollständiger Historie. Gemeinsame Felder sind t, seq, session und actor. Listenfelder sind keine einzelnen Abfragefelder. Dynamische Rohfelder werden bekannt, sobald passende Ereignisse oder Clientwerte im Index auftauchen.'
        or 'Raw sources have one row per journal row. The known schemas are listed even without indexed rows. The count describes the index, not complete history. Common fields are t, seq, session and actor. List-valued fields are not scalar query fields. Dynamic raw fields become known once matching events or client values appear in the index.')
    for _,id in ipairs(raws) do
        local n=P.rawCount and P.rawCount(id) or 0
        local source=P.sources[id]
        local names={}
        for f,m in pairs(source.fields) do names[#names+1]=f..":"..m[1]..(m[2] and "("..m[2]..")" or "") end
        table.sort(names)
        more("- "..id.." ("..(de and source.label[1] or source.label[2])..", "..n.."): "..table.concat(names,", "))
    end
    more(de and 'key_bindings zeigt beobachtete Tastenzuordnungen. complete=false steht für alte Teildaten, complete=true für Änderungen aus einer vollständigen Belegung, einschließlich bound=false beim Lösen. action_slots zeigt aufgezeichnete Slots und ihre Aktionen. Das belegt die Konfiguration. key_use leitet daraus je eigenem Zauber die damals erreichbare Taste ab: keyState one = genau eine Taste, several = mehrere möglich (key nennt alle), none = keine (Mausklick, Makro). Ein Tastendruck ist damit nicht bewiesen, sage das dem Nutzer. Beispiel {"source":"key_use","group":"key","measure":{"agg":"count"},"limit":12}.'
        or 'key_bindings shows observed key bindings. complete=false marks older observations, complete=true marks changes from a full snapshot, including bound=false when a key is unbound. action_slots lists observed bar slots and actions. These sources document configuration; key_use derives the key each own cast could be reached by at that time: keyState one = exactly one key, several = more than one possible (key lists all), none = no key (mouse click, macro). This does not prove a key press; tell the user. Example {"source":"key_use","group":"key","measure":{"agg":"count"},"limit":12}.')
    more(de and 'combat_damage enthält eigenen Fähigkeitsschaden aus abgeschlossenen Kampflogs, pro Minute und Charakter. damage ist Schaden abzüglich des Überschusses beim tödlichen Treffer, pet=true sind Treffer des eigenen Begleiters. Gruppiere nach ability für eine Rangliste. combat_group enthält Schaden und Heilung der eigenen Gruppe je Minute, gruppiere nach player. Die Daten aktualisieren sich nach der Companion-Verarbeitung beim nächsten Spielstart. Für einzelne Treffer gibt es combat_events.'
        or 'combat_damage contains own ability damage from completed combat logs, grouped by minute and character. damage excludes overkill, pet=true marks hits of the own pet. Group by ability for a leaderboard. combat_group contains damage and healing of the own group per minute, group by player. Data refreshes on the next launch after Companion processing. Use combat_events for individual hits.')
    more('combat_events = single lines of completed combat logs, loaded for the range of the component (newest 25,000 matching rows). Keep the range short and filter eventType. Each row is ONE original event across characters. Group by eventKey to keep identical ticks separate. stamp includes fractions, elapsed is seconds from file start, logFile/logLine identify the original. SWING_DAMAGE_LANDED is retained separately. Do not sum blindly. Example {"source":"combat_events","group":"eventKey","measure":{"agg":"latest","field":"amount"},"sort":"key","limit":40}.')
    more(de and 'ammo: spent = verschossen, inCombat=true zählt nur Schüsse eines Kampfes samt Eröffnungsschuss. gather: eine Zeile je Pflanze, Ader (gatherKind herb, ore), gekürschnerter Kreatur (skin) und geöffneter Truhe (open); node ist der Name, nodeId genau dieses eine Vorkommen, t der Abbauzeitpunkt. bag_value: Wert je Aufbewahrung (bagPlace carried, bank, warband) nach jeder Änderung, für den jetzigen Wert agg latest mit einem bagPlace und range {"last":"all"}. bag_items: der jetzige Inhalt, eine Zeile je Gegenstand, range {"last":"all"}. combat_minutes, combat_group, combat_damage und combat_deaths haben map, zone und instanceName (nur in Dungeon, Schlachtzug und Schlachtfeld gefüllt). combat_group.petDamage ist der Anteil der Begleiter.'
        or 'ammo: spent = shot, inCombat=true counts only shots of a fight including the opening shot. gather: one row per plant, vein (gatherKind herb, ore), skinned creature (skin) and opened chest (open); node is the name, nodeId exactly this one node, t the moment of gathering. bag_value: value per storage (bagPlace carried, bank, warband) after every change, for the present value use agg latest with one bagPlace and range {"last":"all"}. bag_items: the present contents, one row per item, range {"last":"all"}. combat_minutes, combat_group, combat_damage and combat_deaths have map, zone and instanceName (filled only in dungeons, raids and battlegrounds). combat_group.petDamage is the share of the pets.')
    more(de and 'farm_values enthält den damaligen Marktwert (historicalMarket) und den später belegten Nettoerlös (observedNet) je Beutecharge. Zeitraum und Kartenposition beziehen sich auf die Beute. Der Companion übergibt die Werte nach einem vollständigen SQLite-Export. Fehlende Preise, Erlöse und Positionen bleiben leer.'
        or 'farm_values contains the market value when acquired (historicalMarket) and later confirmed net proceeds (observedNet) for each loot lot. Time and position refer to the acquisition. The Companion prepares the data after a full SQLite export. Missing prices, proceeds and positions stay empty.')
    more('combat_deaths, combat_sessions, combat_minutes come from the official combat log of PAST sessions (the Companion prepares them after the game; the current session appears after the next start). combat_minutes: one row per minute with combat, t = start of the minute; group "minute"/"hour"/"day" for damage over time, e.g. {"source":"combat_minutes","group":"day","measure":{"agg":"sum","field":"done"},"range":{"days":30}}.')
    add('money.cause values: merchant auction mail trade trainer taxi quest loot loot-model early unknown. Amounts are copper (1 gold = 10000).')
    add('loot: one row per looted item stack (also items without coin value). sourceKind creature (corpse, skinning) | object (herb, ore, chest; objectId = node) | item (container).')
    add('loot.vendorValue = vendor price x quantity; auctionValue = last known price from Auctionator or TSM x quantity, empty without a price add-on; marketValue = auctionValue, else vendorValue (priceSource names which).')
    add('loot.itemClass/itemSubclass are language-independent client IDs: 7/9 herb, 7/7 metal and stone, 7/6 leather, 7/5 cloth, 7/8 meat, 7/12 enchanting, 0 consumable, 15 miscellaneous. className/subclassName hold the client names.')
    add('loot.value follows the query key "valuation" (only for source loot): {"default":MODE,"quality":{"0".."7":MODE},"items":{"ITEMID":MODE},"auctionCut":0-20,"boundVendor":true}; MODE vendor|auction (else vendor)|max|none (counts 0). Item beats quality beats default; bound items count at the vendor. Without valuation: auction, else vendor. The player can pick a price per item in the game (right click on an item row of a loot table grouped by item); that choice beats every rule.')
    add('Value of loot per hour (coins + items): {"op":"per_hour","args":[{"op":"add","args":[COIN_LOOT,{"query":{"source":"loot","measure":{"agg":"sum","field":"marketValue"}}}]}]}; "add" treats one empty part as 0.')
    -- R4-47: the free surface (notepad, checklists, tables with switches)
    if ns.WorkspaceCanvas then 
        local basic,extra=ns.WorkspaceCanvas.describe(lang)
        add(basic); more(extra)
    end
    if ns.WorkspaceControls then more(ns.WorkspaceControls.describe()) end
    add("## UNIT")
    local units={}
    for u in pairs(S.UNITS) do units[#units+1]=u end
    table.sort(units)
    add(table.concat(units," "))
    add("## LIMITS")
    add("JSON max "..ns.WorkspaceJson.MAX_BYTES.." bytes, depth "..ns.WorkspaceJson.MAX_DEPTH..", formula nodes "..ns.WorkspaceQuery.MAX_NODES..", formula depth "..ns.WorkspaceQuery.MAX_DEPTH..".")
    add("## EXAMPLES")
    add(de and 'Wo habe ich am meisten Beutegold eingesammelt? Summiere die gefundenen Münzen je Kartenfeld. Nur Positionen mit belegtem Beutegold fließen ein. Händler- oder Auktionserlöse haben meist keinen Beuteort. Für geschätzten Warenwert nutze loot.value; für später belegten Erlös am Ort des Fundes farm_values.observedNet.'
        or 'Where did I collect the most loot gold? Sum collected coins per map cell. Only documented loot gold with a known position counts. Vendor or auction proceeds typically lack a loot location. Use loot.value for estimated goods value or farm_values.observedNet to place confirmed later proceeds at the acquisition location.')
    add('{"omniview":"component/2","id":"loot-gold-map","title":"Loot gold by location","view":"heatmap","query":{"source":"money","where":[["cause","eq","loot"],["income","gt",0]],"measure":{"agg":"sum","field":"income"}}}')
    more(de and 'Wie hängen Trefferzahl und Schaden in einzelnen Minuten zusammen? Ein Punkt je Fähigkeit und Minute, Treffer auf X und Schaden auf Y.'
        or 'How do hit count and damage relate in individual minutes? One point per ability and minute, hits on X and damage on Y.')
    more('{"omniview":"component/2","id":"damage-vs-hits","title":"Damage and hits","view":"scatter","query":{"source":"combat_damage","where":[["pet","eq",false]]},"axes":{"x":"hits","y":"damage"}}')
    more(de and 'Woher kommt mein Gold und wofür gebe ich es aus? Zwei Stufen zeigen Einnahmen zum Goldbeutel und Ausgaben vom Goldbeutel. Der Beutel steht hier für die Mitte des Diagramms; die beiden Summen dürfen verschieden sein.'
        or 'Where does my gold come from and where does it go? Two stages show inflows to the wallet and outflows to spending. The wallet is the central node; the two totals can differ.')
    more('{"omniview":"component/2","id":"gold-flows","title":"Gold flows","view":"sankey","flows":[{"stage":1,"from":"cause","to":{"label":"Wallet"},"query":{"source":"money","where":[["income","gt",0]],"measure":{"agg":"sum","field":"income"}}},{"stage":2,"from":{"label":"Wallet"},"to":"cause","query":{"source":"money","where":[["expense","gt",0]],"measure":{"agg":"sum","field":"expense"}}}]}')
    -- R4-41: examples are built like the sentence builder does (composite blocks are no longer delivered)
    local Simple=ns.WorkspaceSimple
    for _,e in ipairs({{"gold","per_hour","metric"},{"gold","cause","list"},{"kills","hour","bar"},{"xp","minute","bar"}}) do
        local body=Simple and Simple.build(e[1],e[2],e[3])
        if body then
            body.omniview,body.id,body.title=S.FORMAT,e[1].."-"..e[2],Simple.title(e[1],e[2],lang=="en" and "en" or "de")
            local put=e[1]=="xp" and more or add
            put(S.encode(body))
        end
    end
    add('{"omniview":"component/1","id":"xp-minutes-green","title":"XP per minute","view":"bar","range":{"hours":1},"query":{"source":"xp","group":"minute","measure":{"agg":"sum","field":"amount"},"sort":"key","limit":60},"style":{"accent":"#4caf50","barWidth":6,"barGap":1,"valueLabels":false}}')
    if ns.WorkspaceCanvas then
        more(S.encode({omniview=S.FORMAT2,id="notepad",title=lang=="en" and "Notepad" or "Notizblock",view="canvas",canvas=ns.WorkspaceCanvas.example(lang)}))
    end
    add('{"omniview":"component/1","id":"wolf-kills","title":"Wolf kills today","view":"metric","range":{"last":"today"},"formula":{"query":{"source":"kills","where":[["name","contains","Wolf"]]}}}')
    out[#out+1]=part=="rest" and (de and "## ENDE DES ZUSATZES\nMein Wunsch noch einmal:" or "## END OF THE SUPPLEMENT\nMy wish once more:")
        or (de and "## ENDE DER BESCHREIBUNG\nMein Wunsch:" or "## END OF THE DESCRIPTION\nMy wish:")
    -- no pipe characters: the client reads "|x" in an edit box as an escape code and then shows
    -- nothing at all (ingame report enhanced.52); alternatives are written as " / "
    return (table.concat(out,"\n"):gsub("%s*|%s*"," / "))
end
