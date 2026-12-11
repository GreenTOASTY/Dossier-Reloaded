local _,ns=...
-- Nexus M1 - Pages of the Nexus frame: workspace (first data view from the query engine), HUD
-- (follows in M6) and options (colours, language, classic view). The workspace tiles are plain
-- definitions (title, formula, format) so the component library (M3) can take them over unchanged.
local S=ns.UI.Standalone
local L=ns.Locale
local function T(key,...) return L.get(key,...) end

local TEXT={
    de={NAV_WORKSPACE="Workspace",NAV_HUD="HUD",NAV_OPTIONS="Optionen",WS_DEFAULT="Übersicht",WS_NUMBER="Workspace %d",
        WS_RENAME="Workspace umbenennen",WS_REMOVE="Entfernen",CANCEL="Abbrechen",
        ORB_MAIN="Hauptfarbe: Hintergrund, Flächen und Linien",ORB_ACCENT="Akzentfarbe: Auswahl, Aktionen und Hervorhebungen",
        REC_OFF="Aufzeichnung aus",
        RANGE_SESSION="Sitzung",RANGE_TODAY="Heute",RANGE_WEEK="7 Tage",RANGE_ALL="Alles",
        SCOPE_CHAR="Dieser Charakter",SCOPE_ALL="Alle Charaktere",
        K_KILLS="Kills",K_NET="Netto-Gold",K_GOLD_H="Gold pro Stunde",K_XP_H="Erfahrung pro Stunde",K_ACTIVE="Aktive Spielzeit",
        K_INCOME="Einnahmen",K_TOP_MOBS="Häufigste Gegner",K_MONEY_BY="Gold nach Anlass",
        C_INDEXING="Daten werden aufgebaut …",C_PARTIAL="Unvollständig: ältere Daten sind archiviert",
        C_PARTIAL_OFF="Unvollständig: teilweise nicht aufgezeichnet",C_ARCHIVED="Zeitraum liegt im Archiv",
        C_OFF="Wird nicht aufgezeichnet",C_NODATA="Noch keine Daten",C_PER_ACTIVE="je aktiver Stunde",
        C_ACTIVE="Pausen über 5 min zählen nicht",C_EMPTY_LIST="Noch keine Einträge.",XP_UNIT="EP",
        WS_NOTE="Erste Ausbaustufe: feste Kennzahlen aus deinen echten Daten. Frei platzierbare Komponenten, Bibliothek und Karten folgen.",
        HUD_TITLE="HUD",HUD_TEXT="Hier verwaltest du bald Anzeigen, die du aus einem Workspace auf den Bildschirm ziehst: frei platzierbar, im Kampf sichtbar, ohne das Fenster offen zu halten.",
        OPT_LOOK="Erscheinungsbild",OPT_MAIN="Hauptfarbe wählen",OPT_ACCENT="Akzentfarbe wählen",OPT_MAIN_RESET="Hauptfarbe des Presets",
        OPT_LOOK_HINT="Presets setzen Haupt- und Akzentfarbe. Die Kugeln oben rechts öffnen denselben Farbwähler.",
        OPT_VIEW="Sprache und Ansicht",OPT_CLASSIC_HINT="Die alte Ansicht bleibt erreichbar, bis Nexus alles abdeckt.",
        CAUSE_merchant="Händler",CAUSE_auction="Auktionshaus",CAUSE_mail="Post",CAUSE_trade="Handel",
        CAUSE_trainer="Lehrer",CAUSE_taxi="Flugmeister",CAUSE_loot="Beute",CAUSE_other="Sonstiges (z. B. Quests)"},
    en={NAV_WORKSPACE="Workspace",NAV_HUD="HUD",NAV_OPTIONS="Options",WS_DEFAULT="Overview",WS_NUMBER="Workspace %d",
        WS_RENAME="Rename workspace",WS_REMOVE="Remove",CANCEL="Cancel",
        ORB_MAIN="Main colour: background, surfaces and lines",ORB_ACCENT="Accent colour: selection, actions and highlights",
        REC_OFF="Recording off",
        RANGE_SESSION="Session",RANGE_TODAY="Today",RANGE_WEEK="7 days",RANGE_ALL="All",
        SCOPE_CHAR="This character",SCOPE_ALL="All characters",
        K_KILLS="Kills",K_NET="Net gold",K_GOLD_H="Gold per hour",K_XP_H="Experience per hour",K_ACTIVE="Active play time",
        K_INCOME="Income",K_TOP_MOBS="Most killed",K_MONEY_BY="Gold by cause",
        C_INDEXING="Building data …",C_PARTIAL="Incomplete: older data is archived",
        C_PARTIAL_OFF="Incomplete: partly not recorded",C_ARCHIVED="Period lies in the archive",
        C_OFF="Not recorded",C_NODATA="No data yet",C_PER_ACTIVE="per active hour",
        C_ACTIVE="Breaks over 5 min do not count",C_EMPTY_LIST="No entries yet.",XP_UNIT="XP",
        WS_NOTE="First stage: fixed figures from your real data. Freely placed components, library and maps follow.",
        HUD_TITLE="HUD",HUD_TEXT="Soon you manage displays here that you drag from a workspace onto the screen: freely placed, visible in combat, without keeping the window open.",
        OPT_LOOK="Appearance",OPT_MAIN="Choose main colour",OPT_ACCENT="Choose accent colour",OPT_MAIN_RESET="Preset main colour",
        OPT_LOOK_HINT="Presets set main and accent colour. The orbs at the top right open the same colour picker.",
        OPT_VIEW="Language and view",OPT_CLASSIC_HINT="The classic view stays available until Nexus covers everything.",
        CAUSE_merchant="Merchant",CAUSE_auction="Auction house",CAUSE_mail="Mail",CAUSE_trade="Trade",
        CAUSE_trainer="Trainer",CAUSE_taxi="Flight master",CAUSE_loot="Loot",CAUSE_other="Other (e.g. quests)"},
}
for lang,t in pairs(TEXT) do for k,v in pairs(t) do L.TEXT[lang][k]=v end end

-- Formatting --------------------------------------------------------------------------------------
local COIN={"Interface\\MoneyFrame\\UI-GoldIcon","Interface\\MoneyFrame\\UI-SilverIcon","Interface\\MoneyFrame\\UI-CopperIcon"}
local function money(copper)
    if copper==nil then return "–" end
    local sign=copper<0 and "-" or ""
    copper=math.floor(math.abs(copper)+0.5)
    local g,s,c=math.floor(copper/10000),math.floor(copper%10000/100),copper%100
    local function part(v,i) return v.."|T"..COIN[i]..":0:0:2:0|t" end
    if g>0 then return sign..L.number(g).."|T"..COIN[1]..":0:0:2:0|t "..part(s,2) end
    if s>0 then return sign..part(s,2).." "..part(c,3) end
    return sign..part(c,3)
end
local FORMAT={
    count=function(v) return v and L.number(v) or "–" end,
    copper=money,
    ["copper/h"]=function(v) return v and money(v).." /h" or "–" end,
    ["xp/h"]=function(v) return v and L.number(v).." "..T("XP_UNIT").."/h" or "–" end,
    seconds=function(v) return v and L.duration(v) or "–" end,
}
local function format(unit,v) return (FORMAT[unit] or FORMAT.count)(v) end

local COVERAGE={indexing="C_INDEXING",archived="C_ARCHIVED",off="C_OFF",["no-data"]="C_NODATA",empty="C_NODATA"}
local function caption(status,default)
    if status=="partial" then return T("C_PARTIAL") end
    return COVERAGE[status] and T(COVERAGE[status]) or default or ""
end

-- Workspace -----------------------------------------------------------------------------------------
local RANGES={{"session",{last="session"},"RANGE_SESSION"},{"today",{last="today"},"RANGE_TODAY"},
    {"week",{days=7},"RANGE_WEEK"},{"all",{last="all"},"RANGE_ALL"}}
local function money_sum(field) return {query={source="money",measure={agg="sum",field=field}}} end
-- Tile definitions: title, formula, unit format, caption when the value is fine.
S.TILES={
    {key="K_KILLS",formula={query={source="kills"}}},
    {key="K_NET",formula=money_sum("amount")},
    {key="K_GOLD_H",formula={op="per_hour",args={money_sum("amount")}},hint="C_PER_ACTIVE"},
    {key="K_XP_H",formula={op="per_hour",args={{query={source="xp",measure={agg="sum",field="amount"}}}}},hint="C_PER_ACTIVE",unit="xp/h"},
    {key="K_ACTIVE",formula={query={source="activity"}},hint="C_ACTIVE"},
    {key="K_INCOME",formula=money_sum("income")},
}
S.LISTS={
    {key="K_TOP_MOBS",query={source="kills",group="name",limit=6},unit="count"},
    {key="K_MONEY_BY",query={source="money",group="cause",measure={agg="sum",field="amount"},limit=6},unit="copper",label="CAUSE_"},
}

local function workspaceSettings()
    local ws=S.activeWorkspace()
    if ws.range==nil then ws.range="session" end
    if ws.scope~="all" then ws.scope="character" end
    return ws
end
local function rangeOf(ws)
    for _,r in ipairs(RANGES) do if r[1]==ws.range then return r[2] end end
    return RANGES[1][2]
end

local function chip(parent,label,onClick)
    local b=ns.Theme.CreateButton(parent,label,96,22,"default",onClick)
    function b:SetActive(on)
        self.active=on
        ns.Theme.SetBorderColor(self,on and "accent" or "border")
        self.label:SetTextColor(ns.Theme.Color(on and "accent" or "text"))
    end
    b:HookScript("OnLeave",function(self) if self.active then self:SetActive(true) end end)
    return b
end

local function workspaceBuild(view)
    local Theme=ns.Theme
    view.ranges={}
    local x=0
    for i,r in ipairs(RANGES) do
        local b=chip(view,T(r[3]),function() workspaceSettings().range=r[1]; S.pages.workspace.refresh(view) end)
        b:SetPoint("TOPLEFT",x,0)
        x=x+100
        view.ranges[i]=b
    end
    view.scope=chip(view,"",function()
        local ws=workspaceSettings()
        ws.scope=ws.scope=="all" and "character" or "all"
        S.pages.workspace.refresh(view)
    end)
    view.scope:SetWidth(140)
    view.scope:SetPoint("TOPRIGHT",0,0)
    view.tiles={}
    local cols,gap,h=3,10,92
    for i,def in ipairs(S.TILES) do
        local card=Theme.CreateCard(view,T(def.key))
        local c,r=(i-1)%cols,math.floor((i-1)/cols)
        card:SetPoint("TOPLEFT",view,"TOPLEFT",0,-34-r*(h+gap))
        card:SetHeight(h)
        card.col,card.row=c,r
        card.value=Theme.CreateText(card,"GameFontNormalHuge","text")
        card.value:SetPoint("TOPLEFT",10,-28)
        card.caption=Theme.CreateText(card,"GameFontHighlightSmall","muted")
        card.caption:SetPoint("BOTTOMLEFT",10,10); card.caption:SetPoint("RIGHT",-10,0)
        card.caption:SetWordWrap(false)
        view.tiles[i]=card
    end
    view.lists={}
    local top=-34-2*(h+gap)
    for i,def in ipairs(S.LISTS) do
        local card=Theme.CreateCard(view,T(def.key))
        card:SetPoint("TOPLEFT",view,"TOPLEFT",0,top)
        card:SetPoint("BOTTOM",view,"BOTTOM",0,26)
        card.col=i-1
        card.lines={}
        for n=1,6 do
            local name=Theme.CreateText(card,"GameFontHighlight","text")
            name:SetPoint("TOPLEFT",10,-28-(n-1)*20); name:SetWordWrap(false)
            local value=Theme.CreateText(card,"GameFontHighlight","muted")
            value:SetPoint("TOPRIGHT",-10,-28-(n-1)*20); value:SetJustifyH("RIGHT")
            name:SetPoint("RIGHT",value,"LEFT",-8,0)
            card.lines[n]={name=name,value=value}
        end
        card.caption=Theme.CreateText(card,"GameFontHighlightSmall","muted")
        card.caption:SetPoint("BOTTOMLEFT",10,8)
        view.lists[i]=card
    end
    view.note=Theme.CreateText(view,"GameFontHighlightSmall","muted")
    view.note:SetPoint("BOTTOMLEFT",0,4); view.note:SetPoint("RIGHT",0,0)
    view.note:SetText(T("WS_NOTE"))
    -- column widths follow the view width (the window may be resized later)
    local function layout()
        local w=view:GetWidth() or 740
        local tw=(w-2*gap)/cols
        for _,card in ipairs(view.tiles) do
            card:SetWidth(tw); card:ClearAllPoints()
            card:SetPoint("TOPLEFT",view,"TOPLEFT",card.col*(tw+gap),-34-card.row*(h+gap))
        end
        local lw=(w-gap)/2
        for _,card in ipairs(view.lists) do card:SetWidth(lw); card:ClearAllPoints()
            card:SetPoint("TOPLEFT",view,"TOPLEFT",card.col*(lw+gap),top); card:SetPoint("BOTTOM",view,"BOTTOM",0,26) end
    end
    view.layout=layout
    view:SetScript("OnSizeChanged",layout)
    -- live: refresh every 2 s while visible (queries are cached until the journal grows)
    local elapsed=0
    view:SetScript("OnUpdate",function(self,dt)
        elapsed=elapsed+(tonumber(dt) or 0)
        if elapsed<2 then return end
        elapsed=0
        S.pages.workspace.refresh(self)
    end)
end

local function workspaceRefresh(view)
    local Q=ns.NexusQuery
    local ws=workspaceSettings()
    for i,r in ipairs(RANGES) do view.ranges[i]:SetActive(r[1]==ws.range) end
    view.scope:SetLabel(T(ws.scope=="all" and "SCOPE_ALL" or "SCOPE_CHAR"))
    view.scope:SetActive(ws.scope=="character")
    if view.layout then view.layout() end
    if not Q then return end
    local range=rangeOf(ws)
    local J=ns.ReloadedJournal
    local scope=ws.scope=="character" and J and J.actor and {actor=J.actor} or nil
    for i,def in ipairs(S.TILES) do
        local card=view.tiles[i]
        local r=Q.evaluate(def.formula,nil,range,scope)
        card.value:SetText(format(def.unit or r.unit,r.value))
        card.caption:SetText(caption(r.status,def.hint and T(def.hint) or ""))
    end
    for i,def in ipairs(S.LISTS) do
        local card=view.lists[i]
        local r=Q.run(def.query,range,scope)
        local rows=r.rows or {}
        for n,line in ipairs(card.lines) do
            local row=rows[n]
            line.name:SetText(row and (def.label and T(def.label..tostring(row.key)) or tostring(row.key)) or "")
            line.value:SetText(row and format(def.unit,row.value) or "")
        end
        local status=r.coverage and r.coverage.status
        card.caption:SetText(#rows==0 and (caption(status,T("C_EMPTY_LIST"))) or caption(status=="ok" and "" or status,""))
    end
end
S.RegisterPage("workspace","NAV_WORKSPACE",workspaceBuild,workspaceRefresh)

-- HUD (M6) ----------------------------------------------------------------------------------------
S.RegisterPage("hud","NAV_HUD",function(view)
    local Theme=ns.Theme
    local card=Theme.CreateCard(view,T("HUD_TITLE"))
    card:SetPoint("TOPLEFT"); card:SetPoint("RIGHT"); card:SetHeight(90)
    local text=Theme.CreateText(card,"GameFontHighlight","muted")
    text:SetPoint("TOPLEFT",12,-30); text:SetPoint("RIGHT",-12,0)
    text:SetText(T("HUD_TEXT"))
    view.text=text
end)

-- Options -------------------------------------------------------------------------------------------
local function optionsBuild(view)
    local Theme,N=ns.Theme,ns.NexusTheme
    local look=Theme.CreateCard(view,T("OPT_LOOK"))
    look:SetPoint("TOPLEFT"); look:SetPoint("RIGHT"); look:SetHeight(150)
    view.presets={}
    for i,p in ipairs(N.PRESETS) do
        local b=chip(look,N.presetName(p.id),function() N.choosePreset(p.id); S.Rebuild() end)
        b:SetWidth(160)
        b:SetPoint("TOPLEFT",12+(i-1)*168,-30)
        local swatch=b:CreateTexture(nil,"OVERLAY")
        swatch:SetTexture("Interface\\Buttons\\WHITE8x8"); swatch:SetSize(8,8); swatch:SetPoint("LEFT",8,0)
        swatch:SetVertexColor(N.rgb(p.id))
        b.id=p.id
        view.presets[i]=b
    end
    view.main=Theme.CreateButton(look,T("OPT_MAIN"),160,24,"default",function() S.header.mainOrb:Click() end)
    view.main:SetPoint("TOPLEFT",12,-64)
    view.accent=Theme.CreateButton(look,T("OPT_ACCENT"),160,24,"default",function() S.header.accentOrb:Click() end)
    view.accent:SetPoint("LEFT",view.main,"RIGHT",8,0)
    view.reset=Theme.CreateButton(look,T("OPT_MAIN_RESET"),160,24,"default",function() N.setMain(nil); S.Rebuild() end)
    view.reset:SetPoint("LEFT",view.accent,"RIGHT",8,0)
    local hint=Theme.CreateText(look,"GameFontHighlightSmall","muted")
    hint:SetPoint("TOPLEFT",12,-100); hint:SetPoint("RIGHT",-12,0)
    hint:SetText(T("OPT_LOOK_HINT"))
    local lv=Theme.CreateCard(view,T("OPT_VIEW"))
    lv:SetPoint("TOPLEFT",look,"BOTTOMLEFT",0,-12); lv:SetPoint("RIGHT"); lv:SetHeight(100)
    view.lang=Theme.CreateButton(lv,"",180,24,"default",function() L.cycle(); S.Rebuild() end)
    view.lang:SetPoint("TOPLEFT",12,-30)
    view.classic=Theme.CreateButton(lv,T("CLASSIC"),180,24,"default",function() S.UseClassic() end)
    view.classic:SetPoint("LEFT",view.lang,"RIGHT",8,0)
    local ch=Theme.CreateText(lv,"GameFontHighlightSmall","muted")
    ch:SetPoint("TOPLEFT",12,-64); ch:SetPoint("RIGHT",-12,0)
    ch:SetText(T("OPT_CLASSIC_HINT"))
end
local function optionsRefresh(view)
    local N=ns.NexusTheme
    local t=N.settings()
    for _,b in ipairs(view.presets) do b:SetActive(b.id==t.preset and t.accent==t.preset and t.main==nil) end
    view.reset:SetEnabled(t.main~=nil)
    view.lang:SetLabel(T("LANGUAGE",T("LANG_"..L.choice())))
end
S.RegisterPage("options","NAV_OPTIONS",optionsBuild,optionsRefresh)
