local _,ns=...
-- Nexus M3 - Dossier Component Specification v1. A component is a declarative definition (JSON text
-- or the same table in Lua): title, view, and either a formula (one value) or a grouped query (rows).
-- Definitions come from the built-in library, the player's own library or an import (for example
-- written by an AI from S.describe()). Every definition passes S.validate before it is stored or shown:
-- whitelisted keys only, plain text without escape codes, formulas and queries checked by NexusQuery
-- (fields, operators, units, size, depth, cycles). Nothing in a definition is ever executed.
--
--   {"dossier": "component/1", "id": "gold-per-hour", "title": "Gold/h", "view": "metric",
--    "formula": {"op": "per_hour", "args": [{"query": {"source": "money",
--                "measure": {"agg": "sum", "field": "amount"}}}]}}
--   {"dossier": "package/1", "name": "...", "components": [ ...components... ]}
local S={FORMAT="component/1",FORMAT2="component/2",PACKAGE="package/1",MAX_TITLE=40,MAX_TEXT=200,MAX_PACKAGE=24,MAX_LIBRARY=200}
-- M4e component/2 = component/1 plus "shape" and "parts": the arrangement of the block's elements in
-- per mille, own labels and up to NexusParts.MAX_VALUES further values with their own formula (owner 11.12.2026:
-- the rules should allow any block, several labels and values, a chart, arrows). component/1 stays valid.
ns.NexusSpec=S

S.VIEWS={metric=true,list=true,bar=true,line=true,table=true,timeline=true,map=true}
-- M5: card kind of a view (UI/NexusPages.lua builds one frame type per kind)
S.CARD_KINDS={metric="metric",list="rows",bar="bars",line="line",table="table",timeline="timeline",map="map"}
function S.cardKind(def) return def and S.CARD_KINDS[def.view] or "metric" end
S.UNITS={count=true,number=true,ratio=true,copper=true,["copper/h"]=true,["copper/count"]=true,xp=true,["xp/count"]=true,["xp/h"]=true,seconds=true,["count/h"]=true}
S.LABELS={cause=true}
local KEYS={dossier=true,id=true,title=true,view=true,formula=true,defs=true,query=true,unit=true,
    caption=true,range=true,labels=true,description=true,style=true}
local KEYS2={parts=true,shape=true,scope=true,route=true,layer=true}
local STYLE={accent=true}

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

-- Validates one component. Returns a clean copy, or nil and a list of {code, detail}.
function S.validate(def)
    local errors={}
    local function err(code,detail) errors[#errors+1]={code=code,detail=detail} end
    if type(def)~="table" then return nil,{{code="not-object"}} end
    local v2=def.dossier==S.FORMAT2
    for k in pairs(def) do if not (KEYS[k] or (v2 and KEYS2[k])) then err("unknown-key",tostring(k)) end end
    if def.dossier~=S.FORMAT and not v2 then err("format",tostring(def.dossier)) end
    if type(def.id)~="string" or not def.id:find("^[a-z0-9][a-z0-9_%-]*$") or #def.id>40 then err("id",tostring(def.id)) end
    local title=plain(def.title,S.MAX_TITLE)
    if not title then err("title") end
    if not S.VIEWS[def.view] then err("view",tostring(def.view)) end
    for _,k in ipairs({"caption","description"}) do
        if def[k]~=nil and not plain(def[k],S.MAX_TEXT) then err("text",k) end
    end
    if def.unit~=nil and not S.UNITS[def.unit] then err("unit",tostring(def.unit)) end
    if def.labels~=nil and not S.LABELS[def.labels] then err("labels",tostring(def.labels)) end
    local Q=ns.NexusQuery
    if def.range~=nil then
        local ok,why=Q.checkRange(def.range)
        if not ok then err("range",why) end
    end
    if def.style~=nil then
        if type(def.style)~="table" then err("style") else
            for k,v in pairs(def.style) do
                if not STYLE[k] then err("style",tostring(k))
                elseif k=="accent" and not (ns.NexusTheme and ns.NexusTheme.valid(v)) then err("style","accent") end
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
    elseif def.view=="map" then
        if def.formula~=nil or def.defs~=nil then err("rows-formula") end
        local q=def.query
        if def.route~=nil then
            if not (v2 and ns.NexusRoute and ns.NexusRoute.validate(def.route)) then err("route") end
            if q~=nil then err("query","static route") end
        elseif q~=nil or def.layer==nil then
            if not Q.checkQuery(q) or q.source~="kills" or q.group or q.measure or q.limit or q.sort then
                err("query","kills map")
            end
        end
        if def.layer~=nil and not (v2 and ns.NexusPinLayer and ns.NexusPinLayer.validate(def.layer)) then err("layer") end
        unit="count"
    elseif def.view=="list" or def.view=="bar" or def.view=="line" or def.view=="table" or def.view=="timeline" then
        if def.formula~=nil or def.defs~=nil then err("rows-formula") end
        if def.query==nil then err("query","missing") else
            local u,why=Q.checkQuery(def.query)
            if not u then err("query",why)
            elseif def.query.group==nil and def.view~="timeline" then err("query","group") end
            if u and not S.UNITS[u] and def.unit==nil then err("unit",u) end
            unit=u
        end
    end
    if def.route~=nil and def.view~="map" then err("route") end
    if def.layer~=nil and def.view~="map" then err("layer") end
    local parts,shape
    if v2 then
        if def.scope~=nil and def.scope~="character" and def.scope~="all" then err("scope",tostring(def.scope)) end
        local Pt=ns.NexusParts
        if def.shape~=nil then
            shape=Pt.validShape(def.shape)
            if not shape then err("shape",tostring(def.shape)) end
        end
        if def.parts~=nil then
            if type(def.parts)~="table" then err("parts") else
                for k in pairs(def.parts) do
                    if not (k=="title" or k=="meta" or k=="value" or k=="chart" or k=="axis" or k=="caption" or k=="menu" or k=="labels" or k=="values" or k=="arrows") then err("parts",tostring(k)) end
                end
                parts=Pt.validate(def.parts)
                for _,key in ipairs({"title","meta","value","chart","axis","caption","menu"}) do
                    if def.parts[key]~=nil and not parts[key] then err("parts",key) end
                end
                for _,key in ipairs({"labels","arrows"}) do
                    local list=def.parts[key]
                    if list~=nil and (not isList(list) or #parts[key]~=#list) then err("parts",key) end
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
                                r.color=ns.NexusLayout and ns.NexusLayout.hex(v.color) or nil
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
    if v2 then clean.parts,clean.shape=parts,shape end
    return clean
end

-- Text input (JSON) -> {components=..., package=name?} or nil, errors.
function S.parse(text)
    local Js=ns.NexusJson
    local v,why=Js.decode(type(text)=="string" and text:gsub("^%s+",""):gsub("%s+$","") or text)
    if v==nil then return nil,{{code="json",detail=why and why.msg,line=why and why.line,col=why and why.col}} end
    if type(v)~="table" then return nil,{{code="not-object"}} end
    if v.dossier==S.PACKAGE then
        for k in pairs(v) do if k~="dossier" and k~="name" and k~="components" then return nil,{{code="unknown-key",detail=tostring(k)}} end end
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

function S.encode(def,pretty) return ns.NexusJson.encode(def,pretty) end
function S.encodePackage(name,defs,pretty)
    return ns.NexusJson.encode({dossier=S.PACKAGE,name=name,components=defs},pretty)
end

-- Built-in library ----------------------------------------------------------------------------------
local function sum(source,field) return {query={source=source,measure={agg="sum",field=field}}} end
local function C(id,de,en,view,body)
    local d={dossier=S.FORMAT,id=id,title=de,view=view,builtin=true,titles={de=de,en=en}}
    for k,v in pairs(body) do d[k]=v end
    return d
end
S.BUILTIN={
    C("kills","Kills","Kills","metric",{formula={query={source="kills"}}}),
    C("net-gold","Netto-Gold","Net gold","metric",{formula=sum("money","amount")}),
    C("gold-per-hour","Gold/h","Gold/h","metric",{formula={op="per_hour",args={sum("money","amount")}},caption="per-active"}),
    C("xp-per-hour","Erfahrung/h","Experience/h","metric",{formula={op="per_hour",args={sum("xp","amount")}},caption="per-active"}),
    C("active-time","Aktive Spielzeit","Active play time","metric",{formula={query={source="activity"}},caption="active"}),
    C("income","Einnahmen","Income","metric",{formula=sum("money","income")}),
    C("expense","Ausgaben","Expenses","metric",{formula=sum("money","expense")}),
    C("xp","Erfahrung","Experience","metric",{formula=sum("xp","amount")}),
    C("kills-per-hour","Kills/h","Kills/h","metric",{formula={op="per_hour",args={{query={source="kills"}}}},caption="per-active"}),
    C("gold-per-kill","Beutegold je Kill","Loot gold per kill","metric",{formula={op="div",args={{query={source="money",
        where={{"cause","in",{"loot","loot-model"}}},measure={agg="sum",field="income"}}},{query={source="kills"}}}}}),
    C("zone-changes","Gebietswechsel","Zone changes","metric",{formula={query={source="zones"}}}),
    C("top-mobs","Häufigste Gegner","Most killed","list",{query={source="kills",group="name",limit=6}}),
    C("gold-by-cause","Gold nach Anlass","Gold by cause","list",{query={source="money",group="cause",measure={agg="sum",field="amount"},limit=6},labels="cause"}),
    C("top-zones","Häufigste Gebiete","Most visited zones","list",{query={source="zones",group="zone",limit=6}}),
    C("kills-by-hour","Kills nach Stunde","Kills by hour","bar",{query={source="kills",group="hour",sort="key",limit=24}}),
    C("gold-by-day","Gold je Tag","Gold per day","bar",{query={source="money",group="day",measure={agg="sum",field="amount"},sort="key",limit=14}}),
    C("xp-by-day","Erfahrung je Tag","Experience per day","bar",{query={source="xp",group="day",measure={agg="sum",field="amount"},sort="key",limit=14}}),
    -- M5: line, table and timeline
    C("gold-trend","Goldverlauf je Stunde","Gold trend per hour","line",{query={source="money",group="hour",measure={agg="sum",field="amount"},sort="key",limit=48}}),
    C("xp-trend","Erfahrungsverlauf je Stunde","Experience trend per hour","line",{query={source="xp",group="hour",measure={agg="sum",field="amount"},sort="key",limit=48}}),
    C("kills-trend","Kills je Stunde (Linie)","Kills per hour (line)","line",{query={source="kills",group="hour",sort="key",limit=48}}),
    C("mob-table","Gegner-Tabelle","Enemy table","table",{query={source="kills",group="name",limit=12}}),
    C("zone-table","Gebiets-Tabelle","Zone table","table",{query={source="zones",group="zone",limit=12}}),
    C("gold-table","Gold nach Anlass (Tabelle)","Gold by cause (table)","table",{query={source="money",group="cause",measure={agg="sum",field="amount"},limit=12},labels="cause"}),
    C("kill-map","Karte der Kills","Kill map","map",{query={source="kills"}}),
    C("kill-timeline","Kill-Zeitleiste","Kill timeline","timeline",{query={source="kills",group="name"}}),
    C("gold-timeline","Gold-Zeitleiste","Gold timeline","timeline",{query={source="money",group="cause",measure={agg="sum",field="amount"}},labels="cause"}),
    C("zone-timeline","Gebiets-Zeitleiste","Zone timeline","timeline",{query={source="zones",group="zone"}}),
    C("pvp-week-timeline","Wochenehre (Messpunkte)","Weekly honor snapshots","timeline",
        {query={source="pvp_week",measure={agg="max",field="thisHonor"}}}),
    C("pvp-queue-timeline","Schlachtfeld-Warteschlange","Battleground queue","timeline",
        {query={source="pvp_queue",group="status",measure={agg="max",field="waited"}}}),
    C("pvp-match-table","Schlachtfelder nach Anzahl","Battlegrounds by count","table",
        {query={source="pvp_match",group="name"}}),
    C("pvp-match-honor","Eigene Ehre aus Schlachtfeldergebnissen","Own honor from battleground results","metric",
        {formula={query={source="pvp_match",measure={agg="sum",field="honor"}}}}),
    C("players-met","Häufig getroffene Spieler","Players met most often","list",{query={source="players",group="name",limit=6}}),
    C("players-distinct","Verschiedene Spieler gesehen","Distinct players seen","metric",{formula={query={source="players",measure={agg="distinct",field="guid"}}}}),
    C("deaths","Eigene Tode","Own deaths","metric",{formula={query={source="life",where={{"state","eq","dead"}}}}}),
    C("death-timeline","Tode und Wiederbelebungen","Deaths and revivals","timeline",{query={source="life",group="state"}}),
    C("groupmates","Häufige Gruppenmitglieder","Frequent group members","list",{query={source="groupmates",group="name",limit=6}}),
    C("aura-top","Häufigste eigene Auren","Most frequent own auras","list",{query={source="auras",group="spell",limit=6}}),
    C("gear-changes","Verschiedene getragene Gegenstände","Distinct items worn","metric",{formula={query={source="gear",measure={agg="distinct",field="item"}}}}),
    C("pet-level","Höchste Begleiterstufe","Highest pet level","metric",{formula={query={source="pets",measure={agg="max",field="level"}}}}),
    C("fishing-catches","Angelfänge","Fishing catches","metric",{formula={query={source="fishing"}}}),
    C("fishing-maps","Angeln nach Karte","Fishing by map","list",{query={source="fishing",group="map",limit=6}}),
    C("crafted-items","Am häufigsten hergestellt","Most crafted","list",{query={source="crafts",group="item",limit=6}}),
    C("pvp-objective-timeline","Schlachtfeldverlauf","Battleground course","timeline",{query={source="pvp_objective",group="text"}}),
    C("player-timeline","Spielerbegegnungen (Zeitleiste)","Player encounters (timeline)","timeline",{query={source="players",group="name"}}),
    C("duel-results","Duellergebnisse","Duel results","table",{query={source="duels",group="result"}}),
    C("duel-opponents","Duelle nach Gegner","Duels by opponent","list",{query={source="duels",group="opponent",limit=6}}),
    -- enhanced.59: more building blocks for the starter workspaces (ANFORDERUNGSKATALOG A02, A03, A09, A11, A22, A24)
    C("mob-kinds","Gegnerarten","Enemy types","metric",{formula={query={source="kills",measure={agg="distinct",field="name"}}}}),
    C("zones-visited","Besuchte Gebiete","Zones visited","metric",{formula={query={source="zones",measure={agg="distinct",field="zone"}}}}),
    C("subzones-visited","Besuchte Orte","Places visited","metric",{formula={query={source="zones",measure={agg="distinct",field="subzone"}}}}),
    C("xp-per-kill","Erfahrung je Kill","Experience per kill","metric",{formula={op="div",args={sum("xp","amount"),{query={source="kills"}}}}}),
    C("income-per-hour","Einnahmen/h","Income/h","metric",{formula={op="per_hour",args={sum("money","income")}},caption="per-active"}),
    C("expense-per-hour","Ausgaben/h","Expenses/h","metric",{formula={op="per_hour",args={sum("money","expense")}},caption="per-active"}),
    C("loot-gold","Beutegold","Loot gold","metric",{formula={query={source="money",where={{"cause","in",{"loot","loot-model"}}},measure={agg="sum",field="income"}}}}),
    C("vendor-gold","Händlererlös","Vendor income","metric",{formula={query={source="money",where={{"cause","eq","merchant"}},measure={agg="sum",field="income"}}}}),
    C("auction-net","Auktionshaus netto","Auction house net","metric",{formula={query={source="money",where={{"cause","eq","auction"}},measure={agg="sum",field="amount"}}}}),
    C("travel-cost","Reisekosten","Travel costs","metric",{formula={query={source="money",where={{"cause","eq","taxi"}},measure={agg="sum",field="expense"}}}}),
    C("income-by-cause","Einnahmen nach Anlass","Income by cause","list",{query={source="money",group="cause",measure={agg="sum",field="income"},limit=6},labels="cause"}),
    C("expense-by-cause","Ausgaben nach Anlass","Expenses by cause","list",{query={source="money",group="cause",measure={agg="sum",field="expense"},limit=6},labels="cause"}),
    C("xp-by-level","Erfahrung je Stufe","Experience per level","table",{query={source="xp",group="level",measure={agg="sum",field="amount"},sort="key",limit=60}}),
    C("place-table","Orte-Tabelle","Place table","table",{query={source="zones",group="subzone",limit=12}}),
    C("play-by-day","Spielzeit je Tag","Play time per day","bar",{query={source="activity",group="day",sort="key",limit=14}}),
    C("play-by-weekday","Spielzeit je Wochentag","Play time per weekday","bar",{query={source="activity",group="weekday",limit=7}}),
    C("kills-by-weekday","Kills je Wochentag","Kills per weekday","bar",{query={source="kills",group="weekday",limit=7}}),
    C("gold-by-weekday","Gold je Wochentag","Gold per weekday","bar",{query={source="money",group="weekday",measure={agg="sum",field="amount"},limit=7}}),
}
-- Starter workspaces (M8, owner 12.12.2026: farmer, trader, PvE, traveller, collector). Each is a name,
-- a range and a list of library ids; places come from NexusLayout (auto placement).
S.STARTERS={
    {id="farmer",de="Farmer",en="Farmer",range="session",items={"gold-per-hour","kills-per-hour","loot-gold","gold-per-kill","gold-trend","top-mobs","kill-timeline","mob-kinds"}},
    {id="trader",de="Händler",en="Trader",range="week",items={"net-gold","income","expense","auction-net","vendor-gold","income-by-cause","expense-by-cause","gold-by-day","gold-timeline"}},
    {id="pve",de="PvE und Leveln",en="PvE and levelling",range="session",items={"kills","xp-per-hour","xp-per-kill","kills-per-hour","xp-trend","mob-table","kills-by-hour","xp-by-level"}},
    {id="traveller",de="Reisender",en="Traveller",range="all",items={"zones-visited","subzones-visited","zone-changes","travel-cost","active-time","zone-table","place-table","zone-timeline"}},
    {id="collector",de="Sammler",en="Collector",range="all",items={"mob-kinds","zones-visited","subzones-visited","loot-gold","expense","mob-table","zone-table","play-by-day"}},
}
function S.starter(id)
    for _,s in ipairs(S.STARTERS) do if s.id==id then return s end end
end
-- Fills a (new) workspace from a starter; returns true or nil. Unknown library ids are skipped.
function S.applyStarter(ws,id,lang)
    local st=S.starter(id)
    if not st or type(ws)~="table" then return nil end
    ws.items={}
    for _,ref in ipairs(st.items) do
        local def=S.get(ref)
        if def and def.builtin and #ws.items<S.MAX_ITEMS then ws.items[#ws.items+1]={ref=ref} end
    end
    ws.range=st.range
    ws.starter=st.id
    ws.name=ws.name or (lang=="en" and st.en or st.de)
    if ns.NexusLayout then ws.grid=ns.NexusLayout.GRID end
    return true
end
S.DEFAULT_ITEMS={"kills","net-gold","gold-per-hour","xp-per-hour","active-time","income","top-mobs","gold-by-cause"}
local builtinById={}
for _,d in ipairs(S.BUILTIN) do builtinById[d.id]=d end

-- Player's library: DossierDB.nexus.library = {[id]={def=..., origin="own"|"import", at=time}}
local function nexus()
    local N=ns.UI and ns.UI.Standalone and ns.UI.Standalone.nexus
    if N then return N() end
    DossierDB=DossierDB or {}
    DossierDB.nexus=type(DossierDB.nexus)=="table" and DossierDB.nexus or {}
    return DossierDB.nexus
end
function S.library()
    local n=nexus()
    n.library=type(n.library)=="table" and n.library or {}
    return n.library
end
-- Returns the definition for an id (own components first: they may shadow nothing, ids are unique).
function S.get(id)
    local own=S.library()[id]
    if own and type(own.def)=="table" then return own.def,own.origin end
    local b=builtinById[id]
    if b then return b,"builtin" end
end
function S.list()
    local out={}
    for _,d in ipairs(S.BUILTIN) do out[#out+1]={def=d,origin="builtin"} end
    local own={}
    for id,e in pairs(S.library()) do if type(e)=="table" and type(e.def)=="table" then own[#own+1]={def=e.def,origin=e.origin or "own",at=e.at or 0,id=id} end end
    table.sort(own,function(a,b) return a.def.title<b.def.title end)
    for _,e in ipairs(own) do out[#out+1]=e end
    return out
end
-- A free id: the wanted one, or wanted-2, -3 ... (built-in ids are never overwritten).
function S.freeId(id)
    local base,n=id,1
    while builtinById[id] or S.library()[id] do n=n+1; id=base:sub(1,36).."-"..n end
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
function S.remove(id)
    local lib=S.library()
    if not lib[id] then return false end
    lib[id]=nil
    return true
end
-- Definition as shared text: no library bookkeeping, the title in the current language.
function S.export(def,lang)
    local out=copy(def)
    if out.titles then out.title=out.titles[lang or "de"] or out.title end
    out.builtin,out.titles=nil,nil
    return out
end

-- Exports the designed card. Extra formulas belong to the definition, even when their boxes
-- have been edited in the workspace.
function S.exportItem(def,item,lang)
    local out=S.export(def,lang)
    if item.title then out.title=item.title end
    if item.range then out.range=copy(S.ITEM_RANGES[item.range]) end
    if item.shape or item.parts or out.dossier==S.FORMAT2 then
        out.dossier=S.FORMAT2
        out.shape=item.shape or out.shape
        out.scope=item.scope or out.scope
        if item.parts then
            local parts=ns.NexusParts.validate(item.parts)
            parts.values={}
            for i,v in ipairs(out.parts and out.parts.values or {}) do
                local r=ns.NexusParts.validate({value=item.parts.values and item.parts.values[i]}).value or copy(v)
                r.formula,r.unit,r.color=v.formula,v.unit,v.color
                parts.values[i]=r
            end
            out.parts=parts
        end
    end
    return out
end

-- Workspace items: ws.items = {{ref=id, title=?, range=?, scope=?}, ...}; nil = default set.
S.MAX_ITEMS=32
S.ITEM_RANGES={session={last="session"},today={last="today"},week={days=7},all={last="all"}}
function S.items(ws)
    -- M4: pages after the first keep their own items (NexusLayout); page 1 stays in ws.items
    local p=tonumber(ws.page)
    if p and p>1 and type(ws.pages)=="table" and type(ws.pages[p])=="table" then
        local page=ws.pages[p]
        if type(page.items)~="table" then page.items={} end
        return page.items
    end
    if type(ws.items)~="table" then
        -- a new workspace starts on the current grid (no doubling of places, NexusLayout.pages)
        if type(ws.pages)~="table" then ws.grid=ns.NexusLayout and ns.NexusLayout.GRID or ws.grid end
        ws.items={}
        for _,id in ipairs(S.DEFAULT_ITEMS) do ws.items[#ws.items+1]={ref=id} end
    end
    return ws.items
end
function S.addItem(ws,id)
    local items=S.items(ws)
    if not S.get(id) or #items>=S.MAX_ITEMS then return nil end
    items[#items+1]={ref=id}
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
    if changes.range~=nil then item.range=S.ITEM_RANGES[changes.range] and changes.range or nil end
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
    for _,a in ipairs(node.args or {}) do local s=sourceOf(a,(depth or 0)+1); if s then return s end end
end
function S.sourceOf(def)
    if not def then return nil end
    if type(def.query)=="table" then return def.query.source end
    return sourceOf(def.formula)
end
function S.checkWhere(def,list)
    if type(list)~="table" or #list>8 then return nil end
    local src=S.sourceOf(def)
    if not src then return #list==0 and {} or nil end
    if #list==0 then return {} end
    if not ns.NexusQuery.checkQuery({source=src,where=list}) then return nil end
    return copy(list)
end
function S.titleOf(def,item,lang)
    if item and item.title then return item.title end
    return def.titles and def.titles[lang or "de"] or def.title
end

-- Specification text for an AI of the player's choice --------------------------------------------------
function S.describe(lang)
    local de=lang~="en"
    local P=ns.NexusProvider
    local out={}
    local function add(s) out[#out+1]=s end
    add("# Dossier Component Specification · component/1 and component/2")
    add(de and "Antworte mit genau EINEM JSON-Objekt (Komponente oder Paket), ohne Erklärtext, ohne Kommentare, ohne null. Der Nutzer fügt es in Dossier unter Workspace → Bibliothek → Importieren ein."
        or "Answer with exactly ONE JSON object (component or package), no prose, no comments, no null. The user pastes it in Dossier under Workspace → Library → Import.")
    add("")
    add("## Component")
    add('{"dossier":"component/1","id":"<a-z0-9-_, max 40>","title":"<max 40, no pipe character>","view":"metric|list|bar|line|table|timeline|map",')
    add(' "formula":FORMULA (metric only), "defs":{"name":FORMULA} (optional, metric only),')
    add(' "query":QUERY with "group" (list/bar/line/table; timeline: group optional, names each event), "unit":UNIT (optional), "labels":"cause" (optional, money by cause),')
    add(' map = location of kills (query source kills; optional where and range) or a component/2 static route (route.version=1, ordered segments with map and integer points [x,y] in 0..100000). Routes contain geometry only.')
    add(' A component/2 map supports an optional layer version 1 (map ID, pins and edges). A layer can overlay a kill query or a route.')
    add(' line = values over time (group hour/day, sort key); table = key, value, count, share; timeline = each single record on a time axis (newest 60).')
    add(' "range":RANGE (optional, fixed period; otherwise the workspace period), "caption":"<max 200>", "description":"<max 200>", "style":{"accent":"#rrggbb"}}')
    add("## component/2")
    add('Same fields as component/1, plus optional "shape": "rect", "round", "diamond", "triangle", "none".')
    add('Optional "scope": "character" or "all". If absent the instance uses the workspace character filter.')
    add('Optional "parts": title, meta, value (metric), chart (list/bar/line/table/timeline/map), axis (bar/line/timeline), caption, menu; each uses RECT.')
    add('RECT = {"x":0,"y":0,"w":1000,"h":1000,"align":"LEFT/CENTER/RIGHT","hide":false}.')
    add('Coordinates are per mille of the block; origin top left. x/y/w/h are required. Omitted built-in parts use the default layout.')
    add('parts.labels: up to '..ns.NexusParts.MAX_LABELS..' RECTs with "text" (max '..ns.NexusParts.MAX_LABEL_TEXT..' bytes) and optional "color":"#rrggbb".')
    add('parts.values: up to '..ns.NexusParts.MAX_VALUES..' RECTs with "formula":FORMULA and optional "unit", "color". Same period and character filter as the card.')
    add('parts.arrows: up to '..ns.NexusParts.MAX_ARROWS..' RECTs with "direction":"right/left/up/down" and optional "color".')
    add('{"dossier":"component/2","id":"loot-overview","title":"Loot overview","view":"bar","query":{"source":"kills","group":"name"},"parts":{"chart":{"x":30,"y":220,"w":940,"h":500},"axis":{"x":30,"y":220,"w":940,"h":500},"values":[{"x":30,"y":750,"w":940,"h":200,"formula":{"query":{"source":"money","measure":{"agg":"sum","field":"income"}}}}]}}')
    add("## Package")
    add('{"dossier":"package/1","name":"<max 40>","components":[COMPONENT, ...]} (max '..S.MAX_PACKAGE..")")
    add("## QUERY")
    add('{"source":SOURCE,"where":[[FIELD,OP,VALUE],...] (max 16),"group":FIELD|"day"|"hour"|"weekday"|"session",')
    add(' "measure":{"agg":"count|sum|avg|min|max|distinct","field":FIELD} (default count; activity: sum),"sort":"value|key","limit":1-'..ns.NexusQuery.MAX_LIMIT..',"range":RANGE}')
    add('OP: eq ne lt le gt ge in contains ("in" takes an array of up to 64 values). sum/avg/min/max need a numeric field.')
    add('RANGE: {"last":"session|today|all"} | {"hours":N} | {"days":N} | {"from":EPOCH,"to":EPOCH}')
    add("## FORMULA")
    add('{"query":QUERY without group} | {"const":N} | {"ref":"name"} | {"op":"add|sub|mul|div|min|max","args":[A,B]} | {"op":"neg|abs|round","args":[A]} | {"op":"per_hour","args":[A]} (per active play hour)')
    add("add/sub/min/max need equal units. div of equal units gives ratio. Division by zero or no data shows a dash, never 0.")
    add("## SOURCES")
    local ids={}
    for id in pairs(P.sources) do ids[#ids+1]=id end
    table.sort(ids)
    for _,id in ipairs(ids) do
        local s=P.sources[id]
        local fields={}
        local names={}
        for f in pairs(s.fields) do names[#names+1]=f end
        table.sort(names)
        for _,f in ipairs(names) do
            local m=s.fields[f]
            fields[#fields+1]=f..":"..m[1]..(m[2] and "("..m[2]..")" or "")
        end
        add("- "..id.." ("..(de and s.label[1] or s.label[2]).."): "..(#fields>0 and table.concat(fields,", ") or (de and "keine Felder, misst Sekunden" or "no fields, measures seconds")))
    end
    add('money.cause values: merchant auction mail trade trainer taxi quest loot loot-model early unknown. Amounts are copper (1 gold = 10000).')
    add("## UNIT")
    local units={}
    for u in pairs(S.UNITS) do units[#units+1]=u end
    table.sort(units)
    add(table.concat(units," "))
    add("## LIMITS")
    add("JSON max "..ns.NexusJson.MAX_BYTES.." bytes, depth "..ns.NexusJson.MAX_DEPTH..", formula nodes "..ns.NexusQuery.MAX_NODES..", formula depth "..ns.NexusQuery.MAX_DEPTH..".")
    add("## EXAMPLES")
    for _,id in ipairs({"gold-per-hour","gold-by-cause","kills-by-hour"}) do add(S.encode(S.export(builtinById[id],lang))) end
    add('{"dossier":"component/1","id":"wolf-kills","title":"Wolf kills today","view":"metric","range":{"last":"today"},"formula":{"query":{"source":"kills","where":[["name","contains","Wolf"]]}}}')
    -- no pipe characters: the client reads "|x" in an edit box as an escape code and then shows
    -- nothing at all (ingame report enhanced.52); alternatives are written as " / "
    return (table.concat(out,"\n"):gsub("%s*|%s*"," / "))
end
