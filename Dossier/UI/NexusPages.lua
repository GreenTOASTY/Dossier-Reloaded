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
        WS_NOTE="Rechtsklick auf eine Karte: bearbeiten, exportieren, verschieben, entfernen. „Bibliothek“ fügt Komponenten hinzu oder importiert eigene.",
        WS_EMPTY="Dieser Workspace ist leer. Öffne die Bibliothek, um Komponenten hinzuzufügen.",WS_MISSING="Komponente fehlt",
        WS_MISSING_HINT="Die Definition wurde aus der Bibliothek entfernt.",
        LIB_OPEN="Bibliothek",LIB_SUB="Hinzufügen · teilen · importieren",LIB_ALL="Alle",LIB_STD="Standard",LIB_OWN="Eigene",LIB_SHARE_PACKAGE="Komponenten teilen",LIB_SHARE="Workspace teilen",FILTER="Filter",PILL_LIVE="Live · alle 2 s",FOOT_TIP="Tipp: Layout bearbeiten, dann Ecken ziehen",LIB_TITLE="Komponentenbibliothek",LIB_IMPORT="Importieren",LIB_SPEC="Spezifikation für KI",LIB_PACKAGE="Komponenten dieses Workspace als Paket exportieren",EXPORT_PACKAGE_TITLE="Komponentenpaket als Text (zum Teilen oder Importieren)",
        LIB_SPEC_TITLE="Dossier Component Specification (für ChatGPT, Claude usw.)",
        LIB_HINT="„+“ fügt die Komponente dem Workspace hinzu. Eigene Komponenten: Spezifikation kopieren, deiner KI beschreiben, was du willst, Antwort importieren.",
        LIB_CREATE="+ Komponente erstellen",CREATE_TEMPLATE="Vorlage",CREATE_VALUES="Weitere Kennzahlen",CREATE_ADD_VALUE="+ Kennzahl",CREATE_CLEAR="Leeren",
        CREATE_CARD_MENU="Als eigene Komponente speichern",CREATE_DONE="„%s“ gespeichert.",CREATE_BAD="Komponente konnte nicht gespeichert werden.",
        ORIGIN_builtin="eingebaut",ORIGIN_own="eigene",ORIGIN_import="importiert",
        V_METRIC="Kennzahl",V_LIST="Liste",V_BAR="Balken",
        MENU_EDIT="Bearbeiten",MENU_EXPORT="Als Text exportieren",MENU_LEFT="Nach vorn",MENU_RIGHT="Nach hinten",MENU_REMOVE="Aus Workspace entfernen",
        EXPORT_TITLE="Komponente als Text (zum Teilen oder Importieren)",
        B_TITLE="Komponente bearbeiten",B_NAME="Titel",B_PERIOD="Zeitraum",B_SCOPE="Charaktere",B_RANGE_WS="Wie Workspace",
        B_SAVE="Übernehmen",B_HINT="Gilt nur für diese Karte; die Definition in der Bibliothek bleibt unverändert.",
        IMP_TITLE="Komponente importieren",IMP_HINT="Definition (JSON) einfügen, z. B. die Antwort deiner KI. Erst prüfen, dann speichern. Es wird nichts ausgeführt.",
        IMP_CHECK="Prüfen",IMP_SAVE="Speichern und hinzufügen",IMP_DONE="%d Komponente(n) gespeichert und hinzugefügt.",
        IMP_PACKAGE="Paket „%s“ mit %d Komponente(n):",IMP_ROWS="%d Zeilen",
        E_IN_PACKAGE="Komponente %d",E_JSON_AT="Zeile %d, Spalte %d: %s",E_NOT_OBJECT="Kein JSON-Objekt",
        E_UNKNOWN_KEY="Unbekannter Schlüssel",E_FORMAT="„dossier“ muss „component/1“, „component/2“ oder „package/1“ sein",
        E_ID="Ungültige id (a–z, 0–9, - und _, höchstens 40)",E_TITLE="Titel fehlt, ist zu lang oder enthält „|“",
        E_VIEW="Unbekannte Ansicht (metric, list, bar)",E_TEXT="Text zu lang oder mit „|“",E_UNIT="Unbekannte Einheit",
        E_LABELS="Unbekannte Beschriftung",E_RANGE="Ungültiger Zeitraum",E_STYLE="Ungültiger Stil",
        E_METRIC_QUERY="Kennzahl braucht „formula“, nicht „query“",E_DEFS="Ungültige „defs“",E_FORMULA="Formel ungültig",
        E_ROWS_FORMULA="Liste und Balken brauchen „query“, keine Formel",E_QUERY="Abfrage ungültig",E_PACKAGE="Paket ohne gültige Komponentenliste",
        E_DUPLICATE_ID="Doppelte id im Paket",E_LIBRARY_FULL="Bibliothek voll",E_PARTS="Ungültige Elemente",E_SHAPE="Ungültige Form",E_VALUE="Ungültige Kennzahl",
        J_UNTERMINATED_STRING="Text ohne schließendes Anführungszeichen",J_BAD_ESCAPE="Ungültiges Escape",J_CONTROL_CHARACTER="Steuerzeichen im Text",
        J_TOO_DEEP="Zu tief verschachtelt",J_TOO_MANY_VALUES="Zu viele Werte",J_EXPECTED_KEY="Schlüssel in Anführungszeichen erwartet",
        J_DUPLICATE_KEY="Schlüssel doppelt",J_EXPECTED_COLON="Doppelpunkt erwartet",J_EXPECTED_COMMA="Komma oder Klammer erwartet",
        J_NULL="null ist nicht erlaubt",J_UNEXPECTED="Unerwartetes Zeichen",J_BAD_NUMBER="Ungültige Zahl",J_TRAILING_TEXT="Text nach dem Ende",
        J_TOO_LARGE="Zu groß",
        HUD_TITLE="HUD",HUD_TEXT="Ziehe im Bearbeitungsmodus eine Karte aus dem Dossier-Fenster oder wähle im Kartenmenü „Auf HUD anzeigen“.",
        HUD_ADD="Auf HUD anzeigen",HUD_EMPTY="Keine Anzeigen auf dem HUD.",HUD_LOCK="Position fixieren",HUD_UNLOCK="Position bearbeiten",
        HUD_REMOVE="Vom HUD entfernen",HUD_STATE_LOCKED="fixiert",HUD_STATE_FREE="verschiebbar",HUD_MAX="Das HUD enthält bereits %d Anzeigen.",
        OPT_LOOK="Erscheinungsbild",OPT_MAIN="Hauptfarbe wählen",OPT_ACCENT="Akzentfarbe wählen",WS_DUP="Duplizieren",WS_COPY="%s · Kopie",WS_DELETE="Workspace löschen?",WS_PACKAGE="Komponenten exportieren",
        OPT_LOOK_HINT="Presets setzen Haupt- und Akzentfarbe. Die Kugeln oben rechts öffnen denselben Farbwähler.",
        OPT_VIEW="Sprache und Ansicht",OPT_CLASSIC_HINT="Die alte Ansicht bleibt erreichbar, bis Nexus alles abdeckt.",
        REP_TITLE="Fehler melden oder Vorschlag machen",REP_HINT="Was ist passiert? (optional, kurz)",
        REP_TEXT="Der Bericht enthält das Protokoll der letzten Aktionen und Fehler von Dossier, Versionen und Speicherzustand, ohne Namen. Der Companion legt einen Ausschnitt deines Journals bei (pseudonymisiert) und öffnet auf Wunsch die Meldeseite.",
        REP_COPY="Bericht kopieren",REP_QUEUE="An Companion übergeben",REP_QUEUE_RELOAD="Übergeben und neu laden",
        REP_STATE="Protokoll: %d Einträge, davon %d Fehler und %d Warnungen.",REP_DONE="Bericht %s angelegt. Nach dem Neuladen findet ihn der Companion unter „Fehlerberichte“.",
        REP_WINDOW="Dossier Fehlerbericht",
        CAUSE_merchant="Händler",CAUSE_auction="Auktionshaus",CAUSE_mail="Post",CAUSE_trade="Handel",
        CAUSE_trainer="Lehrer",CAUSE_taxi="Flugmeister",CAUSE_loot="Beute",CAUSE_quest="Questbelohnung",
        ["CAUSE_loot-model"]="Beute (aus Muster erschlossen)",CAUSE_early="Ältere Aufzeichnung ohne Beleg",CAUSE_unknown="Unbekannt (bitte melden)"},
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
        WS_NOTE="Right click on a card: edit, export, move, remove. \"Library\" adds components or imports your own.",
        WS_EMPTY="This workspace is empty. Open the library to add components.",WS_MISSING="Component missing",
        WS_MISSING_HINT="The definition was removed from the library.",
        LIB_OPEN="Library",LIB_SUB="Add · share · import",LIB_ALL="All",LIB_STD="Standard",LIB_OWN="Own",LIB_SHARE_PACKAGE="Share components",LIB_SHARE="Share workspace",FILTER="Filter",PILL_LIVE="Live · every 2 s",FOOT_TIP="Tip: edit the layout, then drag the corners",LIB_TITLE="Component library",LIB_IMPORT="Import",LIB_SPEC="Specification for AI",LIB_PACKAGE="Export this workspace's components as a package",EXPORT_PACKAGE_TITLE="Component package as text (to share or import)",
        LIB_SPEC_TITLE="Dossier Component Specification (for ChatGPT, Claude etc.)",
        LIB_HINT="\"+\" adds the component to the workspace. Your own: copy the specification, tell your AI what you want, import the answer.",
        LIB_CREATE="+ Create component",CREATE_TEMPLATE="Template",CREATE_VALUES="Additional values",CREATE_ADD_VALUE="+ Value",CREATE_CLEAR="Clear",
        CREATE_CARD_MENU="Save as own component",CREATE_DONE="Saved “%s”.",CREATE_BAD="Could not save component.",
        ORIGIN_builtin="built-in",ORIGIN_own="own",ORIGIN_import="imported",
        V_METRIC="Figure",V_LIST="List",V_BAR="Bars",
        MENU_EDIT="Edit",MENU_EXPORT="Export as text",MENU_LEFT="Move forward",MENU_RIGHT="Move back",MENU_REMOVE="Remove from workspace",
        EXPORT_TITLE="Component as text (to share or import)",
        B_TITLE="Edit component",B_NAME="Title",B_PERIOD="Period",B_SCOPE="Characters",B_RANGE_WS="As workspace",
        B_SAVE="Apply",B_HINT="Applies to this card only; the definition in the library stays as it is.",
        IMP_TITLE="Import component",IMP_HINT="Paste a definition (JSON), for example your AI's answer. Check first, then save. Nothing is executed.",
        IMP_CHECK="Check",IMP_SAVE="Save and add",IMP_DONE="%d component(s) saved and added.",
        IMP_PACKAGE="Package \"%s\" with %d component(s):",IMP_ROWS="%d rows",
        E_IN_PACKAGE="Component %d",E_JSON_AT="Line %d, column %d: %s",E_NOT_OBJECT="Not a JSON object",
        E_UNKNOWN_KEY="Unknown key",E_FORMAT="\"dossier\" must be \"component/1\", \"component/2\" or \"package/1\"",
        E_ID="Invalid id (a-z, 0-9, - and _, at most 40)",E_TITLE="Title missing, too long or containing \"|\"",
        E_VIEW="Unknown view (metric, list, bar)",E_TEXT="Text too long or containing \"|\"",E_UNIT="Unknown unit",
        E_LABELS="Unknown labels",E_RANGE="Invalid period",E_STYLE="Invalid style",
        E_METRIC_QUERY="A figure needs \"formula\", not \"query\"",E_DEFS="Invalid \"defs\"",E_FORMULA="Invalid formula",
        E_ROWS_FORMULA="Lists and bars need \"query\", no formula",E_QUERY="Invalid query",E_PACKAGE="Package without a valid component list",
        E_DUPLICATE_ID="Duplicate id in package",E_LIBRARY_FULL="Library full",E_PARTS="Invalid parts",E_SHAPE="Invalid shape",E_VALUE="Invalid value",
        J_UNTERMINATED_STRING="Text without closing quote",J_BAD_ESCAPE="Invalid escape",J_CONTROL_CHARACTER="Control character in text",
        J_TOO_DEEP="Nested too deeply",J_TOO_MANY_VALUES="Too many values",J_EXPECTED_KEY="Key in quotes expected",
        J_DUPLICATE_KEY="Duplicate key",J_EXPECTED_COLON="Colon expected",J_EXPECTED_COMMA="Comma or bracket expected",
        J_NULL="null is not allowed",J_UNEXPECTED="Unexpected character",J_BAD_NUMBER="Invalid number",J_TRAILING_TEXT="Text after the end",
        J_TOO_LARGE="Too large",
        HUD_TITLE="HUD",HUD_TEXT="In layout edit mode, drag a card out of the Dossier window or choose “Show on HUD” from its menu.",
        HUD_ADD="Show on HUD",HUD_EMPTY="No displays on the HUD.",HUD_LOCK="Lock position",HUD_UNLOCK="Edit position",
        HUD_REMOVE="Remove from HUD",HUD_STATE_LOCKED="locked",HUD_STATE_FREE="movable",HUD_MAX="The HUD already has %d displays.",
        OPT_LOOK="Appearance",OPT_MAIN="Choose main colour",OPT_ACCENT="Choose accent colour",WS_DUP="Duplicate",WS_COPY="%s · Copy",WS_DELETE="Delete workspace?",WS_PACKAGE="Export components",
        OPT_LOOK_HINT="Presets set main and accent colour. The orbs at the top right open the same colour picker.",
        OPT_VIEW="Language and view",OPT_CLASSIC_HINT="The classic view stays available until Nexus covers everything.",
        REP_TITLE="Report a problem or suggest something",REP_HINT="What happened? (optional, short)",
        REP_TEXT="The report holds Dossier's log of recent actions and errors, versions and storage state, without names. The Companion adds an excerpt of your journal (pseudonymized) and opens the report page if you want.",
        REP_COPY="Copy report",REP_QUEUE="Hand to Companion",REP_QUEUE_RELOAD="Hand over and reload",
        REP_STATE="Log: %d entries, %d errors and %d warnings.",REP_DONE="Report %s created. After the reload the Companion finds it under \"Error reports\".",
        REP_WINDOW="Dossier error report",
        CAUSE_merchant="Merchant",CAUSE_auction="Auction house",CAUSE_mail="Mail",CAUSE_trade="Trade",
        CAUSE_trainer="Trainer",CAUSE_taxi="Flight master",CAUSE_loot="Loot",CAUSE_quest="Quest reward",
        ["CAUSE_loot-model"]="Loot (inferred from pattern)",CAUSE_early="Older recording without evidence",CAUSE_unknown="Unknown (please report)"},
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
    number=function(v) return v and L.number(math.floor(v*100+0.5)/100) or "–" end,
    xp=function(v) return v and L.number(v).." "..T("XP_UNIT") or "–" end,
    ratio=function(v) return v and L.number(math.floor(v*1000+0.5)/10).." %" or "–" end,
    ["count/h"]=function(v) return v and L.number(math.floor(v*10+0.5)/10).." /h" or "–" end,
    ["copper/count"]=money,
}
local function format(unit,v) return (FORMAT[unit] or FORMAT.count)(v) end

local COVERAGE={indexing="C_INDEXING",archived="C_ARCHIVED",off="C_OFF",["no-data"]="C_NODATA",empty="C_NODATA"}
local function caption(status,default)
    if status=="partial" then return T("C_PARTIAL") end
    return COVERAGE[status] and T(COVERAGE[status]) or default or ""
end

-- Workspace -----------------------------------------------------------------------------------------
-- M3: the workspace shows the components listed in ws.items (definitions from the library, see
-- Nexus/Spec.lua). Right click on a card: edit (title, period, characters), export, move, remove.
-- "Library" opens the side bar with built-in, own and imported components and the import dialog.
local RANGES={{"session",{last="session"},"RANGE_SESSION"},{"today",{last="today"},"RANGE_TODAY"},
    {"week",{days=7},"RANGE_WEEK"},{"all",{last="all"},"RANGE_ALL"}}

local VIEW_NAMES={metric="V_METRIC",list="V_LIST",bar="V_BAR"}
function S.RangeLabel(id)
    for _,r in ipairs(RANGES) do if r[1]==id then return T(r[3]) end end
    return T("RANGE_ALL")
end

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
local function lang() return L.lang and L.lang() or "de" end

local function chip(parent,label,onClick,width)
    -- also used by UI/NexusBoard.lua (S.Chip)
    local b=ns.Theme.CreateButton(parent,label,width or 96,22,"default",onClick)
    function b:SetActive(on)
        self.active=on
        ns.Theme.SetBorderColor(self,on and "accent" or "border")
        self.label:SetTextColor(ns.Theme.Color(on and "accent" or "text"))
    end
    b:HookScript("OnLeave",function(self) if self.active then self:SetActive(true) end end)
    return b
end

S.Chip=chip

local CAPTIONS={["per-active"]="C_PER_ACTIVE",active="C_ACTIVE"}
local function defCaption(def)
    local c=def.caption
    if not c then return "" end
    return CAPTIONS[c] and T(CAPTIONS[c]) or c
end

-- Evaluates one item: {kind="metric", value, unit, status} or {kind="rows", rows, unit, status}.
function S.evaluateItem(item,ws,definition)
    local Spec,Q=ns.NexusSpec,ns.NexusQuery
    local def=definition or Spec.get(item.ref)
    if not def then return {missing=true} end
    local range=item.range and Spec.ITEM_RANGES[item.range] or def.range or rangeOf(ws)
    local J=ns.ReloadedJournal
    local scopeId=item.scope or ws.scope
    local scope=scopeId=="character" and J and J.actor and {actor=J.actor} or nil
    local values={}
    for i,part in ipairs(def.parts and def.parts.values or {}) do
        local r=Q.evaluate(part.formula,def.defs,range,scope)
        values[i]={value=r.value,unit=part.unit or r.unit,status=r.status}
    end
    if def.view=="metric" then
        local r=Q.evaluate(def.formula,def.defs,range,scope)
        return {def=def,kind="metric",values=values,value=r.value,unit=def.unit or r.unit,status=r.status}
    end
    local r=Q.run(def.query,range,scope)
    return {def=def,kind="rows",values=values,rows=r.rows or {},unit=def.unit or r.unit,status=r.coverage and r.coverage.status or r.status}
end

local ROWS,BARS=6,24
-- M4d/M4e: card of the prototype. Every element (title, meta line, value or chart, caption, own texts)
-- sits in its own box, so the player can move, resize, hide and align it (Nexus/Parts.lua, edited in
-- UI/NexusBoard.lua). The menu dots stay in the top right corner.
local FLAT="Interface\\Buttons\\WHITE8x8"
local function box(card)
    local b=CreateFrame("Frame",nil,card)
    b:SetSize(10,10)
    return b
end
local function boxText(card,b,key,color)
    local t=ns.NexusChrome.text(b,key,color)
    t:SetAllPoints(b); t:SetJustifyV("MIDDLE"); t:SetWordWrap(false)
    return t
end
local function newCard(content,kind)
    local Theme,C=ns.Theme,ns.NexusChrome
    local card=Theme.CreatePanel(content,"card","border")
    card.kind=kind
    card:EnableMouse(true)
    card.box={}
    -- shape layer (round, diamond, triangle) under the content; the rectangle is the backdrop itself
    card.shape=card:CreateTexture(nil,"BACKGROUND")
    card.shape:SetTexture(FLAT); card.shape:Hide()
    card.edges={}
    for _,id in ipairs({"title","meta","caption"}) do card.box[id]=box(card) end
    card.title=boxText(card,card.box.title,"title","text")
    card.meta=boxText(card,card.box.meta,"meta","muted")
    card.caption=boxText(card,card.box.caption,"meta","muted")
    card.menu=CreateFrame("Button",nil,card)
    card.menu:SetSize(22,16); card.menu:SetPoint("TOPRIGHT",-5,-6)
    card.menu.glyph=C.glyph(card.menu,"dots",16); card.menu.glyph:SetPoint("CENTER")
    card.menu:SetScript("OnClick",function() if S.OpenItemMenu then S.OpenItemMenu(card) end end)
    card.menu:SetScript("OnEnter",function(self) self.glyph:SetColor("text") end)
    card.menu:SetScript("OnLeave",function(self) self.glyph:SetColor("muted") end)
    if kind=="metric" then
        card.box.value=box(card)
        card.value=boxText(card,card.box.value,"value","accent")
    else
        card.box.chart=box(card)
    end
    local chart=card.box.chart
    if kind=="rows" then
        card.lines={}
        for n=1,ROWS do
            local name=C.text(chart,"small","text")
            name:SetWordWrap(false)
            local value=C.text(chart,"small","muted")
            value:SetJustifyH("RIGHT")
            card.lines[n]={name=name,value=value}
        end
    elseif kind=="bars" then
        -- column chart: one thin column per row (up to BARS), value on hover, first and last key below
        card.columns={}
        for n=1,BARS do
            local col=CreateFrame("Frame",nil,chart)
            col:EnableMouse(true)
            col.fill=col:CreateTexture(nil,"ARTWORK")
            col.fill:SetPoint("BOTTOMLEFT"); col.fill:SetPoint("BOTTOMRIGHT")
            col.fill:SetColorTexture(Theme.Color("accent"))
            col:SetScript("OnEnter",function(self)
                if not self.key or not GameTooltip then return end
                GameTooltip:SetOwner(self,"ANCHOR_TOP")
                GameTooltip:SetText(self.key,1,1,1)
                GameTooltip:AddLine(self.label or "",0.8,0.8,0.8)
                GameTooltip:Show()
            end)
            col:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
            col:SetScript("OnMouseUp",function(_,button) if button=="RightButton" and S.OpenItemMenu then S.OpenItemMenu(card) end end)
            col:Hide()
            card.columns[n]=col
        end
        local axis=box(card)
        card.box.axis=axis
        card.top=C.text(axis,"meta","muted")
        card.top:SetPoint("CENTER",0,0)
        card.first=C.text(axis,"meta","muted")
        card.first:SetPoint("BOTTOMLEFT",0,0)
        card.last=C.text(axis,"meta","muted")
        card.last:SetPoint("BOTTOMRIGHT",0,0)
    end
    card.labels,card.extraValues,card.arrows={},{},{}
    card:SetScript("OnMouseUp",function(self,button)
        if button=="RightButton" and S.OpenItemMenu then S.OpenItemMenu(self) end
    end)
    return card
end

-- M4: places come from Nexus/Layout.lua (grid or canvas), drawn by UI/NexusBoard.lua.
local function layoutCards(view) S.LayoutBoard(view) end

-- Builds the cards for the active workspace's items (frames are pooled per kind, never freed).
local function syncCards(view)
    local Spec=ns.NexusSpec
    local ws=workspaceSettings()
    local items=Spec.items(ws)
    -- rawget: unset fields of a frame are nil in the client, but not on every test stub
    view.pool=rawget(view,"pool") or {metric={},rows={},bars={}}
    local used={metric=0,rows=0,bars=0}
    for _,card in ipairs(view.cards or {}) do card:Hide() end
    view.cards,view.tiles,view.lists={},{},{}
    for index,item in ipairs(items) do
        local def=Spec.get(item.ref)
        local kind=(not def or def.view=="metric") and "metric" or def.view=="bar" and "bars" or "rows"
        used[kind]=used[kind]+1
        local card=view.pool[kind][used[kind]]
        if not card then card=newCard(view.content,kind); view.pool[kind][used[kind]]=card end
        card.index,card.item,card.def=index,item,def
        card.title:SetText(def and Spec.titleOf(def,item,lang()) or T("WS_MISSING"))
        card.meta:SetText(def and (S.RangeLabel(item.range or ws.range).." · "..T(VIEW_NAMES[def.view] or "V_METRIC")) or "")
        card:Show()
        view.cards[#view.cards+1]=card
        if kind=="metric" then view.tiles[#view.tiles+1]=card else view.lists[#view.lists+1]=card end
    end
    view.signature=#items..":"..tostring(ws.page or 1)
    layoutCards(view)
end

-- Draws the shape of a card: the rectangle is the backdrop, other shapes a texture (round: masked,
-- diamond: a rotated square) or three lines (triangle); "none" shows only the content.
local function applyShape(card,shape,w,h)
    local Theme=ns.Theme
    local t=card.shape
    for _,l in ipairs(card.edges) do l:Hide() end
    local mask=rawget(card,"roundMask")
    if shape~="round" and mask and rawget(card,"roundMasked") then
        t:RemoveMaskTexture(mask)
        card.roundMasked=false
    end
    if shape=="rect" then
        Theme.SetBackdropAlpha(card,"card","border",1)
        t:Hide()
        return
    end
    Theme.SetBackdropAlpha(card,"card","border",0)
    t:ClearAllPoints()
    if t.SetRotation then t:SetRotation(0) end
    if shape=="round" then
        t:SetAllPoints(card)
        if not rawget(card,"roundMask") and card.CreateMaskTexture and t.AddMaskTexture then
            local m=card:CreateMaskTexture()
            m:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            m:SetAllPoints(card)
            card.roundMask=m
        end
        if rawget(card,"roundMask") and not rawget(card,"roundMasked") then
            t:AddMaskTexture(card.roundMask)
            card.roundMasked=true
        end
        t:SetVertexColor(Theme.Color("card")); t:Show()
    elseif shape=="diamond" then
        local side=math.min(w,h)/math.sqrt(2)
        t:SetSize(side,side); t:SetPoint("CENTER",card,"CENTER",0,0)
        if t.SetRotation then t:SetRotation(math.pi/4) end
        t:SetVertexColor(Theme.Color("card")); t:Show()
    elseif shape=="triangle" then
        t:Hide()
        if #card.edges==0 and card.CreateLine then
            for i=1,3 do card.edges[i]=card:CreateLine(nil,"BORDER") end
        end
        local pts={{w/2,0},{w,-h},{0,-h}}
        for i,l in ipairs(card.edges) do
            local a,b=pts[i],pts[i%3+1]
            l:SetThickness(2)
            l:SetColorTexture(Theme.Color("edge"))
            l:SetStartPoint("TOPLEFT",card,a[1],a[2]); l:SetEndPoint("TOPLEFT",card,b[1],b[2])
            l:Show()
        end
    else
        t:Hide()
    end
end

local function textPart(card,pool,i,style,color)
    local l=pool[i]
    if l then return l end
    l=box(card)
    l.text=boxText(card,l,style,color)
    pool[i]=l
    return l
end

local function placePart(frame,card,e)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT",card,"TOPLEFT",e.x,-e.y)
    frame:SetSize(math.max(1,e.w),math.max(1,e.h))
    frame:Show()
end
local ARROW_POINTS={right={0,0.5,1,0.5},left={1,0.5,0,0.5},up={0.5,1,0.5,0},down={0.5,0,0.5,1}}
local function drawCardArrow(card,i,e)
    local lines=card.arrows[i]
    if not lines then
        if not card.CreateLine then return end
        lines={}
        for n=1,3 do lines[n]=card:CreateLine(nil,"ARTWORK") end
        card.arrows[i]=lines
    end
    local points=ARROW_POINTS[e.direction]
    local x1,y1=e.x+e.w*points[1],e.y+e.h*points[2]
    local x2,y2=e.x+e.w*points[3],e.y+e.h*points[4]
    local dx,dy=points[3]-points[1],points[4]-points[2]
    local length=math.max(e.w*math.abs(dx),e.h*math.abs(dy))
    local head=math.min(10,length*0.4)
    local spread=math.min(head*0.6,(dx==0 and e.w or e.h)*0.45)
    local r,g,b=ns.Theme.Color("accent")
    if e.color then r,g,b=ns.NexusTheme.rgb(e.color) end
    local function line(n,x,y,u,v)
        local l=lines[n]
        l:SetStartPoint("TOPLEFT",card,x,-y)
        l:SetEndPoint("TOPLEFT",card,u,-v)
        l:SetColorTexture(r,g,b,1)
        l:SetThickness(math.max(1,math.min(4,spread/2)))
        l:Show()
    end
    line(1,x1,y1,x2,y2)
    line(2,x2,y2,x2-dx*head+dy*spread,y2-dy*head-dx*spread)
    line(3,x2,y2,x2-dx*head-dy*spread,y2-dy*head+dx*spread)
end

-- Places the elements of a card for its size w x h (default or the player's own arrangement).
function S.AdaptCard(card,w,h)
    local P,C=ns.NexusParts,ns.NexusChrome
    -- place() also positions notes and the drop preview, which are no cards
    if not (P and rawget(card,"box")) then return end
    local item=rawget(card,"item")
    local def=rawget(card,"def")
    local r,own=P.resolve(item,card.kind,w,h,def)
    local shown=0
    for _,id in ipairs(P.KINDS[card.kind] or P.KINDS.metric) do
        local b,e=card.box[id],r[id]
        if b then
            if e and not e.hide then
                placePart(b,card,e)
                shown=shown+1
                local fs=P.TEXT[id] and card[id]
                if fs then
                    if fs.SetFont then fs:SetFont(id=="value" and C.FONT_HEAD or C.FONT_TEXT,P.fontSize(id,e.h),"") end
                    fs:SetJustifyH(e.align or "LEFT")
                end
                if id=="axis" then
                    for _,label in ipairs({card.top,card.first,card.last}) do
                        if label.SetFont then label:SetFont(C.FONT_TEXT,P.fontSize("axis",e.h),"") end
                    end
                end
            else b:Hide() end
        end
    end
    for i=1,math.max(#r.labels,#card.labels) do
        local e=r.labels[i]
        if e then
            local l=textPart(card,card.labels,i,"body","text")
            placePart(l,card,e)
            if l.text.SetFont then l.text:SetFont(C.FONT_TEXT,P.fontSize("label",e.h),"") end
            l.text:SetJustifyH(e.align or "CENTER")
            l.text:SetText(e.text or "")
            if e.color then l.text:SetTextColor(ns.NexusTheme.rgb(e.color)) else l.text:SetTextColor(ns.Theme.Color("text")) end
            l:Show()
        elseif card.labels[i] then card.labels[i]:Hide() end
    end
    for i=1,math.max(#r.values,#card.extraValues) do
        local e=r.values[i]
        if e and not e.hide then
            local l=textPart(card,card.extraValues,i,"value","accent")
            placePart(l,card,e)
            if l.text.SetFont then l.text:SetFont(C.FONT_HEAD,P.fontSize("value",e.h),"") end
            l.text:SetJustifyH(e.align)
            if e.color then l.text:SetTextColor(ns.NexusTheme.rgb(e.color))
            else l.text:SetTextColor(ns.Theme.Color("accent")) end
        elseif card.extraValues[i] then card.extraValues[i]:Hide() end
    end
    for i=1,math.max(#r.arrows,#card.arrows) do
        if r.arrows[i] then drawCardArrow(card,i,r.arrows[i])
        elseif card.arrows[i] then for _,line in ipairs(card.arrows[i]) do line:Hide() end end
    end
    card.bare=card.kind=="metric" and shown==1 and r.value and not r.value.hide and #r.labels==0 and #r.values==0 and #r.arrows==0 or false
    card.own=own
    if not rawget(card,"projection") and w>=60 and h>=28 then card.menu:Show() else card.menu:Hide() end
    applyShape(card,P.shapeOf(item,def),w,h)
    if r.chart then card.chartW,card.chartH=r.chart.w,r.chart.h end
end

local function fillCard(card,ws)
    local r=S.evaluateItem(card.item,ws,rawget(card,"def"))
    if r.missing then
        if card.kind=="metric" then card.value:SetText("–")
        elseif card.kind=="rows" then
            for _,line in ipairs(card.lines) do line.name:SetText(""); line.value:SetText("") end
        elseif card.kind=="bars" then
            for _,col in ipairs(card.columns) do col.key=nil; col:Hide() end
            card.top:SetText(""); card.first:SetText(""); card.last:SetText("")
        end
        card.caption:SetText(T("WS_MISSING_HINT"))
        return
    end
    for i,extra in ipairs(card.extraValues) do
        local v=r.values[i]
        extra.text:SetText(v and format(v.unit,v.value) or "")
    end
    if r.kind=="metric" then
        card.value:SetText(format(r.unit,r.value))
        card.caption:SetText(caption(r.status,defCaption(r.def)))
        return
    end
    local rows,max=r.rows,0
    for _,row in ipairs(rows) do if type(row.value)=="number" and math.abs(row.value)>max then max=math.abs(row.value) end end
    local function keyText(row) return r.def.labels=="cause" and T("CAUSE_"..tostring(row.key)) or tostring(row.key) end
    if card.kind=="bars" then
        local n=math.min(#rows,BARS)
        local w=rawget(card,"chartW") or (card:GetWidth() or 300)-20
        local h=math.max(1,rawget(card,"chartH") or (card:GetHeight() or 200)-70)
        local gap=n>0 and math.min(2,w/(n*3)) or 0
        local cw=n>0 and (w-(n-1)*gap)/n or 0
        for i,col in ipairs(card.columns) do
            local row=rows[i]
            if row and i<=n and type(row.value)=="number" and max>0 then
                col:ClearAllPoints()
                col:SetPoint("BOTTOMLEFT",card.box.chart,"BOTTOMLEFT",(i-1)*(cw+gap),0)
                col:SetSize(cw,h)
                col.fill:SetHeight(math.max(1,h*math.abs(row.value)/max))
                col.key,col.label=keyText(row),format(r.unit,row.value)
                col:Show()
            else col.key=nil; col:Hide() end
        end
        card.top:SetText(n>0 and max>0 and format(r.unit,max) or "")
        card.first:SetText(rows[1] and keyText(rows[1]) or "")
        card.last:SetText(n>1 and keyText(rows[n]) or "")
        card.caption:SetText(#rows==0 and caption(r.status,T("C_EMPTY_LIST")) or caption(r.status=="ok" and "" or r.status,defCaption(r.def)))
        return
    end
    local ch=rawget(card,"chartH") or (card:GetHeight() or ROWS*20+70)-70
    local pitch=math.max(10,math.min(20,ch/math.max(1,math.min(#rows,ROWS))))
    local fit=math.floor(ch/pitch)
    for n,line in ipairs(card.lines) do
        local row=n<=fit and rows[n] or nil
        line.name:ClearAllPoints(); line.value:ClearAllPoints()
        line.name:SetPoint("TOPLEFT",card.box.chart,"TOPLEFT",0,-(n-1)*pitch)
        line.value:SetPoint("TOPRIGHT",card.box.chart,"TOPRIGHT",0,-(n-1)*pitch)
        line.name:SetPoint("RIGHT",line.value,"LEFT",-8,0)
        line.name:SetText(row and keyText(row) or "")
        line.value:SetText(row and format(r.unit,row.value) or "")
    end
    local status=r.status
    card.caption:SetText(#rows==0 and caption(status,T("C_EMPTY_LIST")) or caption(status=="ok" and "" or status,defCaption(r.def)))
end

function S.SetWorkspaceRange(id)
    workspaceSettings().range=id
    S.pages.workspace.refresh(S.views.workspace)
end
function S.SetWorkspaceScope(scope)
    workspaceSettings().scope=scope=="all" and "all" or "character"
    S.pages.workspace.refresh(S.views.workspace)
end

-- M4d: layout of the prototype: toolbar (eyebrow, title, page, Grid/Canvas, edit, library), filter bar,
-- board; the library docks on the right and narrows everything else instead of covering it.
local function workspaceBuild(view)
    local Theme,C=ns.Theme,ns.NexusChrome
    local main=CreateFrame("Frame",nil,view)
    main:SetPoint("TOPLEFT"); main:SetPoint("BOTTOMRIGHT")
    view.main=main
    view.eyebrow=C.text(main,"eyebrow","muted")
    view.eyebrow:SetPoint("TOPLEFT",16,-14)
    view.heading=C.text(main,"h1","text")
    view.heading:SetPoint("TOPLEFT",16,-28); view.heading:SetWordWrap(false)
    view.filterLabel=C.eyebrow(main,T("FILTER"))
    view.filterLabel:SetPoint("TOPLEFT",16,-72)
    view.rangeDrop=C.dropdown(main,150,function(self)
        local entries={}
        for _,r in ipairs(RANGES) do entries[#entries+1]={T(r[3]),function() S.SetWorkspaceRange(r[1]) end} end
        S.BoardPopup(self,entries)
    end)
    view.rangeDrop:SetPoint("TOPLEFT",62,-65)
    view.scopeDrop=C.dropdown(main,150,function(self)
        S.BoardPopup(self,{{T("SCOPE_ALL"),function() S.SetWorkspaceScope("all") end},
            {T("SCOPE_CHAR"),function() S.SetWorkspaceScope("character") end}})
    end)
    view.scopeDrop:SetPoint("LEFT",view.rangeDrop,"RIGHT",6,0)
    view.pill=C.pill(main)
    view.pill:SetPoint("LEFT",view.scopeDrop,"RIGHT",10,0)
    view.pill:SetText(T("PILL_LIVE"))
    local scroll=CreateFrame("ScrollFrame",nil,main,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",14,-100); scroll:SetPoint("BOTTOMRIGHT",-34,10)
    local content=CreateFrame("Frame",nil,scroll)
    content:SetSize(1,1)
    scroll:SetScrollChild(content)
    view.scroll,view.content=scroll,content
    view.empty=C.text(content,"body","muted")
    view.empty:SetPoint("TOPLEFT",4,-8)
    view.empty:SetText(T("WS_EMPTY"))
    view.cards={}
    view.editing=false
    view:SetScript("OnHide",function(self) S.CancelBoardDrag(self) end)
    S.BuildBoardBar(view)
    syncCards(view)
    view.workspace=workspaceSettings()
    view.layout=function() layoutCards(view) end
    -- the board area changes with the window and when the library docks (sizes resolve a frame later)
    main:SetScript("OnSizeChanged",view.layout)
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
    local ws=workspaceSettings()
    local _,index=S.activeWorkspace()
    local name=S.workspaceName(ws,index)
    view.rangeDrop:SetLabel(S.RangeLabel(ws.range))
    view.scopeDrop:SetLabel(T(ws.scope=="all" and "SCOPE_ALL" or "SCOPE_CHAR"))
    view.heading:SetText(name)
    view.eyebrow:SetText(string.upper(name.." / "..(S.PageName and S.PageName(ws,ws.page) or "")))
    -- another workspace or changed items: rebuild the cards
    local items=ns.NexusSpec.items(ws)
    if rawget(view,"workspace")~=ws or rawget(view,"signature")~=#items..":"..tostring(ws.page or 1) or rawget(view,"dirty") then
        view.workspace,view.dirty=ws,nil
        syncCards(view)
    end
    if view.layout then view.layout() end
    if not ns.NexusQuery then return end
    for _,card in ipairs(view.cards) do fillCard(card,ws) end
end
S.RegisterPage("workspace","NAV_WORKSPACE",workspaceBuild,workspaceRefresh)
S.pages.workspace.full=true

local function refreshWorkspace()
    local view=S.views and S.views.workspace
    if not view then return end
    view.dirty=true
    S.pages.workspace.refresh(view)
end

-- Dialog frame ----------------------------------------------------------------------------------------
local function dialog(title,width,height)
    local Theme=ns.Theme
    local f=CreateFrame("Frame",nil,S.frame or UIParent,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(f,"panel","accent")
    f:SetSize(width,height)
    f:SetPoint("CENTER",S.frame or UIParent,"CENTER")
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f:SetToplevel(true)
    f.titleText=Theme.CreateText(f,"GameFontNormal","accent")
    f.titleText:SetPoint("TOPLEFT",14,-12)
    f.titleText:SetText(title)
    f.close=Theme.CreateCloseButton(f,function() f:Hide() end)
    f.close:SetPoint("TOPRIGHT",-6,-6)
    f:Hide()
    return f
end

S.Dialog=dialog

-- Context menu of a card ---------------------------------------------------------------------------------
local MENU={{"MENU_EDIT",function(c) S.OpenBuilder(c.index) end},
    {"PARTS_EDIT",function(c) S.EditParts(c) end},
    {"MENU_EXPORT",function(c) S.ExportItem(c.index) end},
    {"CREATE_CARD_MENU",function(c) S.SaveCardComponent(c) end},
    {"HUD_ADD",function(c) S.AddHUDCard(c.item,workspaceSettings(),c:GetWidth(),c:GetHeight()) end},
    {"MENU_REMOVE",function(c) ns.NexusSpec.removeItem(workspaceSettings(),c.index); refreshWorkspace() end},
    {"CANCEL",function() end}}
function S.OpenItemMenu(card)
    local Theme=ns.Theme
    local menu=S.itemMenu
    if not menu then
        menu=CreateFrame("Frame",nil,S.frame or UIParent,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(menu,"panel","accent")
        menu:SetFrameStrata("DIALOG"); menu:EnableMouse(true); menu:SetSize(180,8+#MENU*26)
        menu.buttons={}
        for i,a in ipairs(MENU) do
            local b=Theme.CreateButton(menu,T(a[1]),164,22,"default",function()
                menu:Hide()
                a[2](menu.card)
            end)
            b:SetPoint("TOPLEFT",8,-4-(i-1)*26)
            menu.buttons[a[1]]=b
        end
        S.itemMenu=menu
    end
    menu.card=card
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT",card,"TOPLEFT",20,-20)
    menu:Show()
    return menu
end

-- Export of one item (the definition, with the instance title and period) --------------------------------
function S.ExportItem(index)
    local Spec=ns.NexusSpec
    local item=Spec.items(workspaceSettings())[index]
    local def=item and Spec.get(item.ref)
    if not def then return nil end
    local out=Spec.exportItem(def,item,lang())
    local text=Spec.encode(out,true)
    if ns.UI.ExportFrame and ns.UI.ExportFrame.ShowText then ns.UI.ExportFrame:ShowText(text,T("EXPORT_TITLE")) end
    return text
end

-- The active workspace's components as one package (definitions only, no recorded data).
function S.ExportWorkspace(ws)
    local Spec=ns.NexusSpec
    ws=ws or workspaceSettings()
    local defs,seen={},{}
    for _,item in ipairs(Spec.items(ws)) do
        local def=Spec.get(item.ref)
        if def and not seen[def.id] then
            seen[def.id]=true
            defs[#defs+1]=Spec.export(def,lang())
            if #defs>=Spec.MAX_PACKAGE then break end
        end
    end
    if #defs==0 then return nil end
    local index=1
    for i,w in ipairs(S.nexus().workspaces) do if w==ws then index=i end end
    local text=Spec.encodePackage(S.workspaceName(ws,index),defs,true)
    if ns.UI.ExportFrame and ns.UI.ExportFrame.ShowText then ns.UI.ExportFrame:ShowText(text,T("EXPORT_PACKAGE_TITLE")) end
    return text
end

-- Builder Simple: title, period, characters of one item ----------------------------------------------
local BUILDER_RANGES={{false,"B_RANGE_WS"},{"session","RANGE_SESSION"},{"today","RANGE_TODAY"},{"week","RANGE_WEEK"},{"all","RANGE_ALL"}}
local BUILDER_SCOPES={{false,"B_RANGE_WS"},{"character","SCOPE_CHAR"},{"all","SCOPE_ALL"}}
function S.OpenBuilder(index)
    local Theme,Spec=ns.Theme,ns.NexusSpec
    local item=Spec.items(workspaceSettings())[index]
    if not item then return nil end
    local b=S.builder
    if not b then
        b=dialog(T("B_TITLE"),520,250)
        local label=Theme.CreateText(b,"GameFontHighlightSmall","muted")
        label:SetPoint("TOPLEFT",14,-40); label:SetText(T("B_NAME"))
        local box=CreateFrame("EditBox",nil,b,Theme.BACKDROP_TEMPLATE)
        box:SetPoint("TOPLEFT",14,-58); box:SetPoint("RIGHT",-14,0); box:SetHeight(24)
        Theme.ApplyBackdrop(box,"dark","border")
        box:SetFontObject("GameFontHighlightSmall"); box:SetTextInsets(8,8,0,0); box:SetAutoFocus(false)
        box:SetMaxLetters(Spec.MAX_TITLE)
        box:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        box:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
        b.name=box
        local function row(y,labelKey,list,field)
            local l=Theme.CreateText(b,"GameFontHighlightSmall","muted")
            l:SetPoint("TOPLEFT",14,y); l:SetText(T(labelKey))
            local chips={}
            for i,e in ipairs(list) do
                local c=chip(b,T(e[2]),function()
                    b[field]=e[1]
                    for j,o in ipairs(chips) do o:SetActive(list[j][1]==b[field]) end
                end,92)
                c:SetPoint("TOPLEFT",14+(i-1)*98,y-16)
                chips[i]=c
            end
            b[field.."Chips"]=chips
        end
        row(-92,"B_PERIOD",BUILDER_RANGES,"range")
        row(-140,"B_SCOPE",BUILDER_SCOPES,"scope")
        b.save=Theme.CreateButton(b,T("B_SAVE"),140,24,"primary",function()
            local ws=workspaceSettings()
            Spec.setItem(ws,b.index,{title=b.name:GetText() or ""})
            local it=Spec.items(ws)[b.index]
            if it then
                it.range=b.range and Spec.ITEM_RANGES[b.range] and b.range or nil
                it.scope=b.scope or nil
            end
            b:Hide()
            refreshWorkspace()
        end)
        b.save:SetPoint("BOTTOMRIGHT",-14,12)
        b.cancel=Theme.CreateButton(b,T("CANCEL"),110,24,"default",function() b:Hide() end)
        b.cancel:SetPoint("RIGHT",b.save,"LEFT",-8,0)
        b.hint=Theme.CreateText(b,"GameFontHighlightSmall","muted")
        b.hint:SetPoint("BOTTOMLEFT",14,18); b.hint:SetPoint("RIGHT",b.cancel,"LEFT",-8,0)
        b.hint:SetText(T("B_HINT"))
        S.builder=b
    end
    local def=Spec.get(item.ref)
    b.index,b.range,b.scope=index,item.range or false,item.scope or false
    b.name:SetText(item.title or (def and Spec.titleOf(def,nil,lang())) or "")
    for j,o in ipairs(b.rangeChips) do o:SetActive(BUILDER_RANGES[j][1]==b.range) end
    for j,o in ipairs(b.scopeChips) do o:SetActive(BUILDER_SCOPES[j][1]==b.scope) end
    b:Show()
    return b
end

local function showOwnComponent(id)
    local lib=S.libraryPanel or S.ToggleLibrary(true)
    lib.filter="own"
    S.ToggleLibrary(true)
    refreshWorkspace()
    S.SetFooter(T("CREATE_DONE",ns.NexusSpec.get(id).title))
end

function S.SaveCardComponent(card)
    local Spec=ns.NexusSpec
    local def=Spec.get(card.item.ref)
    if not def then return end
    local out=Spec.exportItem(def,card.item,lang())
    local id,errors=Spec.store(out,"own")
    if id then showOwnComponent(id)
    else S.SetFooter(S.errorText(errors[1])) end
    return id
end

function S.OpenComponentBuilder()
    local Spec,Theme,C=ns.NexusSpec,ns.Theme,ns.NexusChrome
    local b=S.componentBuilder
    if not b then
        b=dialog(T("LIB_CREATE"),490,260)
        local function label(key,y)
            local f=C.text(b,"small","muted")
            f:SetPoint("TOPLEFT",14,y)
            f:SetText(T(key))
        end
        label("B_NAME",-38)
        b.name=CreateFrame("EditBox",nil,b,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(b.name,"dark","border")
        b.name:SetPoint("TOPLEFT",14,-55); b.name:SetPoint("RIGHT",-14,0); b.name:SetHeight(25)
        b.name:SetFontObject("GameFontHighlightSmall")
        b.name:SetTextInsets(8,8,0,0); b.name:SetAutoFocus(false); b.name:SetMaxLetters(Spec.MAX_TITLE)
        b.name:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        b.name:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)

        local function chooseTemplate(anchor,kind)
            local entries={}
            for _,def in ipairs(Spec.BUILTIN) do
                local eligible=kind=="value" and def.view=="metric" or kind~="value" and def.view==b.view
                if eligible then
                    local name=Spec.titleOf(def,nil,lang())
                    entries[#entries+1]={name,function()
                        if kind=="value" then
                            if #b.values<ns.NexusParts.MAX_VALUES then b.values[#b.values+1]=def end
                            b:updateValues()
                        else
                            b.template=def
                            anchor:SetLabel(name)
                            if b.name:GetText()=="" then b.name:SetText(name) end
                        end
                    end}
                end
            end
            S.BoardPopup(anchor,entries)
        end
        label("CREATE_TEMPLATE",-91)
        b.kind=C.dropdown(b,110,function(self)
            local entries={}
            for _,kind in ipairs({"metric","list","bar"}) do
                local name=T(VIEW_NAMES[kind])
                entries[#entries+1]={name,function()
                    b.view,b.template=kind,nil
                    self:SetLabel(name)
                    b.source:SetLabel(T("CREATE_TEMPLATE"))
                end}
            end
            S.BoardPopup(self,entries)
        end)
        b.kind:SetPoint("TOPLEFT",14,-109)
        b.source=C.dropdown(b,195,function(self) chooseTemplate(self,"base") end)
        b.source:SetPoint("LEFT",b.kind,"RIGHT",8,0)
        b.shape=C.dropdown(b,132,function(self)
            local entries={}
            for _,shape in ipairs(ns.NexusParts.SHAPES) do
                entries[#entries+1]={T("SHAPE_"..shape),function() b.shapeId=shape; self:SetLabel(T("SHAPE_"..shape)) end}
            end
            S.BoardPopup(self,entries)
        end)
        b.shape:SetPoint("LEFT",b.source,"RIGHT",8,0)

        label("CREATE_VALUES",-145)
        b.valueText=C.text(b,"small","text")
        b.valueText:SetPoint("TOPLEFT",14,-163); b.valueText:SetPoint("RIGHT",-190,0)
        b.valueText:SetJustifyH("LEFT")
        b.addValue=Theme.CreateButton(b,T("CREATE_ADD_VALUE"),96,22,"default",function(self) chooseTemplate(self,"value") end)
        b.addValue:SetPoint("TOPRIGHT",-82,-151)
        local clear=Theme.CreateButton(b,T("CREATE_CLEAR"),62,22,"ghost",function() b.values={}; b:updateValues() end)
        clear:SetPoint("LEFT",b.addValue,"RIGHT",6,0)
        function b:updateValues()
            local names={}
            for i,def in ipairs(self.values) do names[i]=Spec.titleOf(def,nil,lang()) end
            self.valueText:SetText(table.concat(names," · "))
            self.addValue:SetEnabled(#names<ns.NexusParts.MAX_VALUES)
        end

        b.message=C.text(b,"small","muted")
        b.message:SetPoint("TOPLEFT",14,-202); b.message:SetPoint("RIGHT",-14,0)
        b.save=Theme.CreateButton(b,T("B_SAVE"),132,24,"primary",function()
            if not b.template then b.message:SetText(T("CREATE_TEMPLATE")); return end
            local out=Spec.export(b.template,lang())
            out.id,out.title,out.dossier,out.shape="own-component",b.name:GetText(),Spec.FORMAT2,b.shapeId
            local count=#b.values
            if count>0 then
                local kind=out.view=="bar" and "bars" or out.view=="list" and "rows" or "metric"
                local P=ns.NexusParts
                out.parts={values={}}
                for id,r in pairs(P.defaults(kind,320,150)) do
                    local e=P.toMille(r.x,r.y,r.w,r.h,320,205)
                    e.align=r.align
                    out.parts[id]=e
                end
                for i,def in ipairs(b.values) do
                    local col,row=(i-1)%3,math.floor((i-1)/3)
                    out.parts.values[i]={x=25+col*320,y=740+row*125,w=310,h=120,
                        formula=Spec.copy(def.formula),unit=def.unit,align="CENTER"}
                end
            end
            local id,errors=Spec.store(out,"own")
            if not id then b.message:SetText(errors and S.errorText(errors[1]) or T("CREATE_BAD")); return end
            local index=Spec.addItem(workspaceSettings(),id)
            b:Hide()
            showOwnComponent(id)
            if index then
                local card=S.views.workspace.cards[index]
                if card then S.EditParts(card) end
            end
        end)
        b.save:SetPoint("BOTTOMRIGHT",-14,12)
        S.componentBuilder=b
    end
    local def=Spec.get("kills")
    b.view,b.template,b.shapeId,b.values="metric",def,"rect",{}
    b.kind:SetLabel(T("V_METRIC")); b.source:SetLabel(Spec.titleOf(def,nil,lang())); b.shape:SetLabel(T("SHAPE_rect"))
    b.name:SetText(""); b.message:SetText(""); b:updateValues()
    b:Show()
    return b
end

-- Library side bar ---------------------------------------------------------------------------------
S.LIB_W=252
local KIND_GLYPH={metric="123",list="=",bar="▮"}
local function dockLibrary(view,open)
    view.main:ClearAllPoints()
    view.main:SetPoint("TOPLEFT")
    view.main:SetPoint("BOTTOMRIGHT",open and -S.LIB_W or 0,0)
    if view.libraryButton and view.libraryButton.SetActive then view.libraryButton:SetActive(open) end
    if view.layout then view.layout() end
end
function S.ToggleLibrary(force)
    local Theme,Spec,C=ns.Theme,ns.NexusSpec,ns.NexusChrome
    local view=S.views.workspace
    local lib=S.libraryPanel
    if not lib then
        lib=Theme.CreatePanel(view,"header","none")
        lib:SetPoint("TOPRIGHT",view,"TOPRIGHT",0,0); lib:SetPoint("BOTTOMRIGHT",view,"BOTTOMRIGHT",0,0)
        lib:SetWidth(S.LIB_W); lib:EnableMouse(true)
        lib:SetFrameLevel((view:GetFrameLevel() or 1)+10)
        local rule=C.rule(lib,true,"border")
        rule:SetPoint("TOPLEFT"); rule:SetPoint("BOTTOMLEFT")
        local title=C.text(lib,"title","text")
        title:SetPoint("TOPLEFT",12,-13); title:SetText(T("LIB_TITLE"))
        local sub=C.text(lib,"meta","muted")
        sub:SetPoint("TOPLEFT",12,-30); sub:SetText(T("LIB_SUB"))
        local close=Theme.CreateButton(lib,"×",22,22,"ghost",function() lib:Hide(); dockLibrary(view,false) end)
        close:SetPoint("TOPRIGHT",-8,-9)
        lib.filter="all"
        lib.seg=C.seg(lib,{{"all",T("LIB_ALL")},{"builtin",T("LIB_STD")},{"own",T("LIB_OWN")}},function(id)
            lib.filter=id; S.ToggleLibrary(true)
        end)
        lib.seg:SetPoint("TOPLEFT",12,-50)
        lib.create=Theme.CreateButton(lib,T("LIB_CREATE"),228,23,"primary",function() S.OpenComponentBuilder() end)
        lib.create:SetPoint("TOPLEFT",10,-80)
        -- footer: annotations, import and sharing (prototype library footer)
        local foot=CreateFrame("Frame",nil,lib)
        foot:SetPoint("BOTTOMLEFT",1,0); foot:SetPoint("BOTTOMRIGHT",0,0); foot:SetHeight(122)
        local frule=C.rule(foot,false,"border")
        frule:SetPoint("TOPLEFT"); frule:SetPoint("TOPRIGHT")
        lib.noteButtons={}
        for i,k in ipairs({"text","arrow","icon"}) do
            local b=Theme.CreateButton(foot,T(({"BOARD_ADD_TEXT","BOARD_ADD_ARROW","BOARD_ADD_ICON"})[i]),72,22,"default",
                function() S.AddNote(k) end)
            b:SetPoint("TOPLEFT",10+(i-1)*78,-10)
            lib.noteButtons[k]=b
        end
        lib.import=Theme.CreateButton(foot,T("LIB_IMPORT"),228,24,"primary",function() S.OpenImport() end)
        lib.import:SetPoint("TOPLEFT",10,-38)
        lib.package=Theme.CreateButton(foot,T("LIB_SHARE_PACKAGE"),111,22,"default",function() S.ExportWorkspace() end)
        lib.package:SetPoint("TOPLEFT",10,-68)
        lib.share=Theme.CreateButton(foot,T("LIB_SHARE"),111,22,"default",function() S.ExportWorkspaceLayout() end)
        lib.share:SetPoint("LEFT",lib.package,"RIGHT",6,0)
        lib.spec=Theme.CreateButton(foot,T("LIB_SPEC"),228,20,"ghost",function()
            if ns.UI.ExportFrame and ns.UI.ExportFrame.ShowText then ns.UI.ExportFrame:ShowText(Spec.describe(lang()),T("LIB_SPEC_TITLE")) end
        end)
        lib.spec:SetPoint("TOPLEFT",10,-96)
        local scroll=CreateFrame("ScrollFrame",nil,lib,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",6,-111); scroll:SetPoint("BOTTOMRIGHT",-26,126)
        local content=CreateFrame("Frame",nil,scroll)
        content:SetSize(218,1)
        scroll:SetScrollChild(content)
        lib.content,lib.rows=content,{}
        function lib:makeRow(i)
            local r=CreateFrame("Frame",nil,content,Theme.BACKDROP_TEMPLATE)
            Theme.ApplyBackdrop(r,"none","none")
            r:SetSize(218,42); r:SetPoint("TOPLEFT",0,-(i-1)*44)
            r:EnableMouse(true)
            r:SetScript("OnMouseDown",function(self,button)
                if button=="LeftButton" and self.id then self.libraryDrag=S.StartLibraryDrag(view,self.id) end
            end)
            r:SetScript("OnMouseUp",function(self,button)
                if button=="LeftButton" and rawget(self,"libraryDrag")==rawget(view,"drag") then S.FinishBoardDrag() end
                self.libraryDrag=nil
            end)
            r:SetScript("OnEnter",function(self) Theme.SetBackgroundColor(self,"highlight"); Theme.SetBorderColor(self,"edge") end)
            r:SetScript("OnLeave",function(self) Theme.SetBackgroundColor(self,"none"); Theme.SetBorderColor(self,"none") end)
            r.icon=Theme.CreatePanel(r,"highlight","none")
            r.icon:SetSize(30,30); r.icon:SetPoint("LEFT",6,0)
            r.glyph=C.text(r.icon,"meta","accent")
            r.glyph:SetPoint("CENTER",0,0); r.glyph:SetJustifyH("CENTER"); r.glyph:SetJustifyV("MIDDLE")
            r.name=C.text(r,"small","text")
            r.name:SetPoint("TOPLEFT",44,-7); r.name:SetPoint("RIGHT",-56,0); r.name:SetWordWrap(false)
            r.kind=C.text(r,"meta","muted")
            r.kind:SetPoint("TOPLEFT",44,-23); r.kind:SetPoint("RIGHT",-56,0); r.kind:SetWordWrap(false)
            r.add=Theme.CreateButton(r,"+",24,22,"ghost",function()
                if r.id and Spec.addItem(workspaceSettings(),r.id) then refreshWorkspace() end
            end)
            r.add.label:SetTextColor(Theme.Color("accent"))
            r.add:SetPoint("RIGHT",-2,0)
            r.remove=Theme.CreateButton(r,"×",24,22,"ghost",function()
                if r.id and r.origin~="builtin" then Spec.remove(r.id); S.ToggleLibrary(true); refreshWorkspace() end
            end)
            r.remove:SetPoint("RIGHT",r.add,"LEFT",-2,0)
            r:Hide()
            self.rows[i]=r
            return r
        end
        S.libraryPanel=lib
        lib:Hide()
    end
    if force==nil and lib:IsShown() then lib:Hide(); dockLibrary(view,false); return lib end
    lib.seg:SetValue(lib.filter)
    local list={}
    for _,e in ipairs(Spec.list()) do
        if lib.filter=="all" or (lib.filter=="builtin")==(e.origin=="builtin") then list[#list+1]=e end
    end
    for i=1,math.max(#lib.rows,#list) do
        local e=list[i]
        local r=lib.rows[i] or lib:makeRow(i)
        if e then
            r.id,r.origin=e.id or e.def.id,e.origin
            r.name:SetText(Spec.titleOf(e.def,nil,lang()))
            r.kind:SetText(T(VIEW_NAMES[e.def.view] or "V_METRIC").." · "..T("ORIGIN_"..e.origin))
            r.glyph:SetText(KIND_GLYPH[e.def.view] or "123")
            if e.origin=="builtin" then r.remove:Hide() else r.remove:Show() end
            r:Show()
        else r.id=nil; r:Hide() end
    end
    lib.content:SetHeight(math.max(1,#list*44))
    lib:Show()
    dockLibrary(view,true)
    return lib
end

-- Import dialog: paste, check, preview, save to library and place -------------------------------------
local function errorText(e)
    local key="E_"..tostring(e.code):gsub("%-","_"):upper()
    local text=L.TEXT[lang()] and L.TEXT[lang()][key] and T(key) or tostring(e.code)
    if e.code=="json" then
        local jkey="J_"..tostring(e.detail):gsub("%-","_"):upper()
        local detail=L.TEXT[lang()] and L.TEXT[lang()][jkey] and T(jkey) or tostring(e.detail)
        text=e.line and T("E_JSON_AT",e.line,e.col or 0,detail) or detail
    elseif e.detail then text=text.." ("..tostring(e.detail)..")" end
    if e.index then text=T("E_IN_PACKAGE",e.index)..": "..text end
    return text
end
S.errorText=errorText
function S.CheckImport(text)
    local Spec,Q=ns.NexusSpec,ns.NexusQuery
    local result,errs=Spec.parse(text)
    if not result then
        local lines={}
        for i=1,math.min(#errs,6) do lines[#lines+1]="• "..errorText(errs[i]) end
        return nil,table.concat(lines,"\n")
    end
    local lines={}
    if result.package then lines[1]=T("IMP_PACKAGE",result.package,#result.components) end
    local ws=workspaceSettings()
    for i,def in ipairs(result.components) do
        if i>6 then lines[#lines+1]="…"; break end
        -- preview with live data (the definition is evaluated directly, not yet stored)
        local preview
        if def.view=="metric" then
            local r=Q.evaluate(def.formula,def.defs,def.range or rangeOf(ws),nil)
            preview=format(def.unit or r.unit,r.value)
        else
            local r=Q.run(def.query,def.range or rangeOf(ws),nil)
            preview=T("IMP_ROWS",#(r.rows or {}))
        end
        lines[#lines+1]="✓ "..def.title.." · "..T(VIEW_NAMES[def.view]).." · "..preview
    end
    return result,table.concat(lines,"\n")
end
function S.SaveImport(result)
    local Spec=ns.NexusSpec
    local ws=workspaceSettings()
    local ids={}
    for _,def in ipairs(result.components) do
        local id=Spec.store(def,"import")
        if id then ids[#ids+1]=id; Spec.addItem(ws,id) end
    end
    if ns.Diag then ns.Diag.info("nexus","imported %d component(s)",#ids) end
    refreshWorkspace()
    if S.libraryPanel and S.libraryPanel:IsShown() then S.ToggleLibrary(true) end
    return ids
end
function S.OpenImport()
    local Theme=ns.Theme
    local d=S.importDialog
    if not d then
        d=dialog(T("IMP_TITLE"),620,440)
        local hint=Theme.CreateText(d,"GameFontHighlightSmall","muted")
        hint:SetPoint("TOPLEFT",14,-36); hint:SetPoint("RIGHT",-14,0); hint:SetText(T("IMP_HINT"))
        local box=CreateFrame("Frame",nil,d,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(box,"dark","border")
        box:SetPoint("TOPLEFT",14,-70); box:SetPoint("RIGHT",-14,0); box:SetHeight(220)
        local scroll=CreateFrame("ScrollFrame",nil,box,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",6,-6); scroll:SetPoint("BOTTOMRIGHT",-26,6)
        local edit=CreateFrame("EditBox",nil,scroll)
        edit:SetMultiLine(true); edit:SetAutoFocus(false); edit:SetFontObject("GameFontHighlightSmall")
        edit:SetWidth(560); edit:SetMaxLetters(ns.NexusJson.MAX_BYTES)
        edit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        edit:SetScript("OnTextChanged",function() d.result=nil; d.save:Disable(); d.status:SetText("") end)
        scroll:SetScrollChild(edit)
        box:EnableMouse(true)
        box:SetScript("OnMouseDown",function() edit:SetFocus() end)
        d.edit=edit
        d.status=Theme.CreateText(d,"GameFontHighlightSmall","text")
        d.status:SetPoint("TOPLEFT",box,"BOTTOMLEFT",0,-8); d.status:SetPoint("RIGHT",-14,0)
        d.status:SetJustifyH("LEFT")
        d.save=Theme.CreateButton(d,T("IMP_SAVE"),200,24,"primary",function()
            local result=rawget(d,"result")
            if not result then return end
            local ids,message=S.SaveImport(result)
            d.edit:SetText("")
            d.result=nil; d.save:Disable()
            d.status:SetText(message or T("IMP_DONE",#ids))
        end)
        d.check=Theme.CreateButton(d,T("IMP_CHECK"),120,24,"default",function()
            local result,text=S.CheckImport(d.edit:GetText() or "")
            d.result=result
            d.status:SetText(text)
            d.status:SetTextColor(Theme.Color(result and "text" or "accent"))
            if result then d.save:Enable() else d.save:Disable() end
        end)
        d.save:SetPoint("BOTTOMRIGHT",-14,12)
        d.check:SetPoint("RIGHT",d.save,"LEFT",-8,0)
        d.save:Disable()
        S.importDialog=d
    end
    d:Show()
    d.edit:SetFocus()
    return d
end

-- HUD projections use the same renderer as the workspace and a saved copy of the definition.
local MAX_HUD=12
local function hudEntries()
    local state=S.nexus()
    if type(state.hud)~="table" then state.hud={} end
    return state.hud
end
local function positionProjection(card,entry)
    local screenW,screenH=UIParent:GetWidth(),UIParent:GetHeight()
    if not (screenW and screenH and screenW>0 and screenH>0) then return end
    local w=math.min(screenW,math.max(1,tonumber(entry.w) or 150))
    local h=math.min(screenH,math.max(1,tonumber(entry.h) or 70))
    local x=math.max(0,math.min(screenW-w,tonumber(entry.x) or (screenW-w)/2))
    local y=math.max(h,math.min(screenH,tonumber(entry.y) or (screenH+h)/2))
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x,y)
    card:SetSize(w,h)
    S.AdaptCard(card,w,h)
end
local function refreshHUDView()
    local view=S.views.hud
    if view and S.active=="hud" then S.pages.hud.refresh(view) end
end
local function projectionFrame(root,entry)
    local card=root.cards[entry]
    if card then return card end
    local view=entry.def.view
    local kind=view=="bar" and "bars" or view=="list" and "rows" or "metric"
    card=newCard(root,kind)
    card.projection,card.def,card.item=true,entry.def,entry.item
    card:SetMovable(true)
    card:SetClampedToScreen(true)
    card:RegisterForDrag("LeftButton")
    card:SetScript("OnMouseUp",nil)
    card:SetScript("OnDragStart",function(self)
        if not entry.locked then self:StartMoving() end
    end)
    card:SetScript("OnDragStop",function(self)
        self:StopMovingOrSizing()
        local x,y=self:GetLeft(),self:GetTop()
        if x and y then entry.x,entry.y=x,y end
        positionProjection(self,entry)
    end)
    card.title:SetText(ns.NexusSpec.titleOf(entry.def,entry.item,lang()))
    card.meta:SetText(S.RangeLabel(entry.item.range or entry.range).." · "..T(VIEW_NAMES[view]))
    root.cards[entry]=card
    return card
end
function S.RefreshHUD()
    local entries=hudEntries()
    local root=S.hudRoot
    if not root then
        if #entries==0 or not UIParent then return end
        root=CreateFrame("Frame",nil,UIParent)
        root:SetAllPoints(UIParent)
        root:SetFrameStrata("MEDIUM")
        root.cards={}
        local elapsed=0
        root:SetScript("OnUpdate",function(self,dt)
            elapsed=elapsed+dt
            if elapsed<2 then return end
            elapsed=0
            for entry,card in pairs(self.cards) do fillCard(card,entry) end
        end)
        root:SetScript("OnSizeChanged",function(self)
            for entry,card in pairs(self.cards) do positionProjection(card,entry) end
        end)
        S.hudRoot=root
    end
    local present={}
    for i,entry in ipairs(entries) do
        if i>MAX_HUD then break end
        if type(entry)=="table" and type(entry.def)=="table" and type(entry.item)=="table" then
            present[entry]=true
            local card=projectionFrame(root,entry)
            card:EnableMouse(not entry.locked)
            for _,col in ipairs(rawget(card,"columns") or {}) do col:EnableMouse(not entry.locked) end
            positionProjection(card,entry)
            fillCard(card,entry)
            card:Show()
        end
    end
    for entry,card in pairs(root.cards) do
        if not present[entry] then
            card:Hide()
            root.cards[entry]=nil
        end
    end
    if next(present) then root:Show() else root:Hide() end
    refreshHUDView()
end
function S.AddHUDCard(item,ws,w,h,x,y)
    local Spec=ns.NexusSpec
    local def=Spec.get(item.ref)
    if not def then return nil end
    local entries=hudEntries()
    if #entries>=MAX_HUD then S.SetFooter(T("HUD_MAX",MAX_HUD)); return nil end
    local snapshot=Spec.export(def,lang())
    local entry={def=snapshot,item=Spec.copy(item),range=ws.range,scope=ws.scope,w=w,h=h,x=x,y=y,locked=false}
    entry.item.pos,entry.item.free=nil,nil
    entries[#entries+1]=entry
    S.RefreshHUD()
    return entry
end

local function refreshHUDPage(view)
    local entries=hudEntries()
    if not entries[view.selected] then view.selected=#entries>0 and 1 or nil end
    local entry=entries[view.selected]
    if entry then
        view.pick:SetLabel(ns.NexusSpec.titleOf(entry.def,entry.item,lang()).." · "..T(entry.locked and "HUD_STATE_LOCKED" or "HUD_STATE_FREE"))
        view.lock:SetLabel(T(entry.locked and "HUD_UNLOCK" or "HUD_LOCK"))
    else
        view.pick:SetLabel(T("HUD_EMPTY"))
    end
    view.lock:SetEnabled(entry~=nil)
    view.remove:SetEnabled(entry~=nil)
end
S.RegisterPage("hud","NAV_HUD",function(view)
    local Theme,C=ns.Theme,ns.NexusChrome
    local card=Theme.CreateCard(view,T("HUD_TITLE"))
    card:SetPoint("TOPLEFT"); card:SetPoint("RIGHT"); card:SetHeight(135)
    local text=Theme.CreateText(card,"GameFontHighlight","muted")
    text:SetPoint("TOPLEFT",12,-31); text:SetPoint("RIGHT",-12,0)
    text:SetText(T("HUD_TEXT"))
    view.pick=C.dropdown(card,235,function(self)
        local choices={}
        for i,entry in ipairs(hudEntries()) do
            local title=ns.NexusSpec.titleOf(entry.def,entry.item,lang())
            choices[#choices+1]={i..". "..title,function() view.selected=i; refreshHUDPage(view) end}
        end
        if #choices>0 then S.BoardPopup(self,choices) end
    end)
    view.pick:SetPoint("TOPLEFT",12,-88)
    view.lock=Theme.CreateButton(card,T("HUD_LOCK"),128,23,"default",function()
        local entry=hudEntries()[view.selected]
        if not entry then return end
        entry.locked=not entry.locked
        S.RefreshHUD()
    end)
    view.lock:SetPoint("LEFT",view.pick,"RIGHT",8,0)
    view.remove=Theme.CreateButton(card,T("HUD_REMOVE"),128,23,"default",function()
        if not view.selected then return end
        table.remove(hudEntries(),view.selected)
        S.RefreshHUD()
    end)
    view.remove:SetPoint("LEFT",view.lock,"RIGHT",8,0)
end,refreshHUDPage)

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
    -- error report (owner's wish 11.12.2026: one or two clicks, evidence included)
    local rep=Theme.CreateCard(view,T("REP_TITLE"))
    rep:SetPoint("TOPLEFT",lv,"BOTTOMLEFT",0,-12); rep:SetPoint("RIGHT"); rep:SetHeight(150)
    local box=CreateFrame("EditBox",nil,rep,Theme.BACKDROP_TEMPLATE)
    box:SetPoint("TOPLEFT",12,-30); box:SetPoint("RIGHT",-12,0); box:SetHeight(24)
    Theme.ApplyBackdrop(box,"dark","border")
    box:SetFontObject("GameFontHighlightSmall"); box:SetTextInsets(8,8,0,0); box:SetAutoFocus(false); box:SetMaxLetters(300)
    local hint=Theme.CreateText(box,"GameFontHighlightSmall","disabled")
    hint:SetPoint("LEFT",8,0); hint:SetText(T("REP_HINT"))
    box:SetScript("OnTextChanged",function(self) if (self:GetText() or "")=="" then hint:Show() else hint:Hide() end end)
    box:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    view.comment=box
    local text=Theme.CreateText(rep,"GameFontHighlightSmall","muted")
    text:SetPoint("TOPLEFT",12,-60); text:SetPoint("RIGHT",-12,0)
    text:SetText(T("REP_TEXT"))
    local function queue()
        local job=ns.Diag.queueReport(box:GetText())
        box:SetText("")
        view.repState:SetText(T("REP_DONE",job.id))
    end
    view.repCopy=Theme.CreateButton(rep,T("REP_COPY"),160,24,"default",function()
        local report=ns.Diag.report(box:GetText())
        if ns.UI.ExportFrame and ns.UI.ExportFrame.ShowText then ns.UI.ExportFrame:ShowText(report,T("REP_WINDOW")) end
    end)
    view.repCopy:SetPoint("BOTTOMLEFT",12,10)
    view.repQueue=Theme.CreateButton(rep,T("REP_QUEUE_RELOAD"),200,24,"primary",function()
        queue()
        if ns.ReloadButton then ns.ReloadButton.click() end
    end)
    view.repQueue:SetPoint("LEFT",view.repCopy,"RIGHT",8,0)
    view.repState=Theme.CreateText(rep,"GameFontHighlightSmall","text")
    view.repState:SetPoint("LEFT",view.repQueue,"RIGHT",12,0); view.repState:SetPoint("RIGHT",-12,0)
    view.repState:SetWordWrap(false)
end
local function optionsRefresh(view)
    local N=ns.NexusTheme
    local t=N.settings()
    for _,b in ipairs(view.presets) do b:SetActive(b.id==t.preset and t.accent==t.preset and t.main==nil) end
    view.lang:SetLabel(T("LANGUAGE",T("LANG_"..L.choice())))
    if ns.Diag then
        local c=ns.Diag.counts()
        view.repState:SetText(T("REP_STATE",#ns.Diag.entries(),c.error or 0,c.warn or 0))
    end
end
S.RegisterPage("options","NAV_OPTIONS",optionsBuild,optionsRefresh)
