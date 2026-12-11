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
        LIB_OPEN="Bibliothek",LIB_TITLE="Komponentenbibliothek",LIB_IMPORT="Importieren",LIB_SPEC="Spezifikation für KI",LIB_PACKAGE="Komponenten dieses Workspace als Paket exportieren",EXPORT_PACKAGE_TITLE="Komponentenpaket als Text (zum Teilen oder Importieren)",
        LIB_SPEC_TITLE="Dossier Component Specification (für ChatGPT, Claude usw.)",
        LIB_HINT="„+“ fügt die Komponente dem Workspace hinzu. Eigene Komponenten: Spezifikation kopieren, deiner KI beschreiben, was du willst, Antwort importieren.",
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
        E_UNKNOWN_KEY="Unbekannter Schlüssel",E_FORMAT="„dossier“ muss „component/1“ oder „package/1“ sein",
        E_ID="Ungültige id (a–z, 0–9, - und _, höchstens 40)",E_TITLE="Titel fehlt, ist zu lang oder enthält „|“",
        E_VIEW="Unbekannte Ansicht (metric, list, bar)",E_TEXT="Text zu lang oder mit „|“",E_UNIT="Unbekannte Einheit",
        E_LABELS="Unbekannte Beschriftung",E_RANGE="Ungültiger Zeitraum",E_STYLE="Ungültiger Stil",
        E_METRIC_QUERY="Kennzahl braucht „formula“, nicht „query“",E_DEFS="Ungültige „defs“",E_FORMULA="Formel ungültig",
        E_ROWS_FORMULA="Liste und Balken brauchen „query“, keine Formel",E_QUERY="Abfrage ungültig",E_PACKAGE="Paket ohne gültige Komponentenliste",
        E_DUPLICATE_ID="Doppelte id im Paket",E_LIBRARY_FULL="Bibliothek voll",
        J_UNTERMINATED_STRING="Text ohne schließendes Anführungszeichen",J_BAD_ESCAPE="Ungültiges Escape",J_CONTROL_CHARACTER="Steuerzeichen im Text",
        J_TOO_DEEP="Zu tief verschachtelt",J_TOO_MANY_VALUES="Zu viele Werte",J_EXPECTED_KEY="Schlüssel in Anführungszeichen erwartet",
        J_DUPLICATE_KEY="Schlüssel doppelt",J_EXPECTED_COLON="Doppelpunkt erwartet",J_EXPECTED_COMMA="Komma oder Klammer erwartet",
        J_NULL="null ist nicht erlaubt",J_UNEXPECTED="Unerwartetes Zeichen",J_BAD_NUMBER="Ungültige Zahl",J_TRAILING_TEXT="Text nach dem Ende",
        J_TOO_LARGE="Zu groß",
        HUD_TITLE="HUD",HUD_TEXT="Hier verwaltest du bald Anzeigen, die du aus einem Workspace auf den Bildschirm ziehst: frei platzierbar, im Kampf sichtbar, ohne das Fenster offen zu halten.",
        OPT_LOOK="Erscheinungsbild",OPT_MAIN="Hauptfarbe wählen",OPT_ACCENT="Akzentfarbe wählen",OPT_MAIN_RESET="Hauptfarbe des Presets",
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
        LIB_OPEN="Library",LIB_TITLE="Component library",LIB_IMPORT="Import",LIB_SPEC="Specification for AI",LIB_PACKAGE="Export this workspace's components as a package",EXPORT_PACKAGE_TITLE="Component package as text (to share or import)",
        LIB_SPEC_TITLE="Dossier Component Specification (for ChatGPT, Claude etc.)",
        LIB_HINT="\"+\" adds the component to the workspace. Your own: copy the specification, tell your AI what you want, import the answer.",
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
        E_UNKNOWN_KEY="Unknown key",E_FORMAT="\"dossier\" must be \"component/1\" or \"package/1\"",
        E_ID="Invalid id (a-z, 0-9, - and _, at most 40)",E_TITLE="Title missing, too long or containing \"|\"",
        E_VIEW="Unknown view (metric, list, bar)",E_TEXT="Text too long or containing \"|\"",E_UNIT="Unknown unit",
        E_LABELS="Unknown labels",E_RANGE="Invalid period",E_STYLE="Invalid style",
        E_METRIC_QUERY="A figure needs \"formula\", not \"query\"",E_DEFS="Invalid \"defs\"",E_FORMULA="Invalid formula",
        E_ROWS_FORMULA="Lists and bars need \"query\", no formula",E_QUERY="Invalid query",E_PACKAGE="Package without a valid component list",
        E_DUPLICATE_ID="Duplicate id in package",E_LIBRARY_FULL="Library full",
        J_UNTERMINATED_STRING="Text without closing quote",J_BAD_ESCAPE="Invalid escape",J_CONTROL_CHARACTER="Control character in text",
        J_TOO_DEEP="Nested too deeply",J_TOO_MANY_VALUES="Too many values",J_EXPECTED_KEY="Key in quotes expected",
        J_DUPLICATE_KEY="Duplicate key",J_EXPECTED_COLON="Colon expected",J_EXPECTED_COMMA="Comma or bracket expected",
        J_NULL="null is not allowed",J_UNEXPECTED="Unexpected character",J_BAD_NUMBER="Invalid number",J_TRAILING_TEXT="Text after the end",
        J_TOO_LARGE="Too large",
        HUD_TITLE="HUD",HUD_TEXT="Soon you manage displays here that you drag from a workspace onto the screen: freely placed, visible in combat, without keeping the window open.",
        OPT_LOOK="Appearance",OPT_MAIN="Choose main colour",OPT_ACCENT="Choose accent colour",OPT_MAIN_RESET="Preset main colour",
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
    local b=ns.Theme.CreateButton(parent,label,width or 96,22,"default",onClick)
    function b:SetActive(on)
        self.active=on
        ns.Theme.SetBorderColor(self,on and "accent" or "border")
        self.label:SetTextColor(ns.Theme.Color(on and "accent" or "text"))
    end
    b:HookScript("OnLeave",function(self) if self.active then self:SetActive(true) end end)
    return b
end

local CAPTIONS={["per-active"]="C_PER_ACTIVE",active="C_ACTIVE"}
local function defCaption(def)
    local c=def.caption
    if not c then return "" end
    return CAPTIONS[c] and T(CAPTIONS[c]) or c
end

-- Evaluates one item: {kind="metric", value, unit, status} or {kind="rows", rows, unit, status}.
function S.evaluateItem(item,ws)
    local Spec,Q=ns.NexusSpec,ns.NexusQuery
    local def=Spec.get(item.ref)
    if not def then return {missing=true} end
    local range=item.range and Spec.ITEM_RANGES[item.range] or def.range or rangeOf(ws)
    local J=ns.ReloadedJournal
    local scopeId=item.scope or ws.scope
    local scope=scopeId=="character" and J and J.actor and {actor=J.actor} or nil
    if def.view=="metric" then
        local r=Q.evaluate(def.formula,def.defs,range,scope)
        return {def=def,kind="metric",value=r.value,unit=def.unit or r.unit,status=r.status}
    end
    local r=Q.run(def.query,range,scope)
    return {def=def,kind="rows",rows=r.rows or {},unit=def.unit or r.unit,status=r.coverage and r.coverage.status or r.status}
end

local ROWS,BARS=6,24
local function newCard(content,kind)
    local Theme=ns.Theme
    local card=Theme.CreateCard(content,"")
    card.kind=kind
    card:EnableMouse(true)
    if kind=="metric" then
        card.value=Theme.CreateText(card,"GameFontNormalHuge","text")
        card.value:SetPoint("TOPLEFT",10,-28)
    elseif kind=="rows" then
        card.lines={}
        for n=1,ROWS do
            local name=Theme.CreateText(card,"GameFontHighlight","text")
            name:SetPoint("TOPLEFT",10,-28-(n-1)*22); name:SetWordWrap(false)
            local value=Theme.CreateText(card,"GameFontHighlight","muted")
            value:SetPoint("TOPRIGHT",-10,-28-(n-1)*22); value:SetJustifyH("RIGHT")
            name:SetPoint("RIGHT",value,"LEFT",-8,0)
            card.lines[n]={name=name,value=value}
        end
    end
    card.caption=Theme.CreateText(card,"GameFontHighlightSmall","muted")
    card.caption:SetPoint("BOTTOMLEFT",10,8); card.caption:SetPoint("RIGHT",-10,0)
    card.caption:SetWordWrap(false)
    if kind=="bars" then
        -- column chart: one thin column per row (up to BARS), value on hover, first and last key below
        card.columns={}
        for n=1,BARS do
            local col=CreateFrame("Frame",nil,card)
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
        card.top=Theme.CreateText(card,"GameFontHighlightSmall","muted")
        card.top:SetPoint("TOPRIGHT",-10,-8)
        card.first=Theme.CreateText(card,"GameFontHighlightSmall","muted")
        card.first:SetPoint("BOTTOMLEFT",10,24)
        card.last=Theme.CreateText(card,"GameFontHighlightSmall","muted")
        card.last:SetPoint("BOTTOMRIGHT",-10,24)
    end
    card:SetScript("OnMouseUp",function(self,button)
        if button=="RightButton" and S.OpenItemMenu then S.OpenItemMenu(self) end
    end)
    return card
end

local GAP,METRIC_H,ROWS_H=10,92,28+ROWS*22+26
local function layoutCards(view)
    local w=(view.scroll and view.scroll:GetWidth()) or (view:GetWidth() or 740)
    local y,col,mode=0,0,nil
    local function height(kind) return kind=="metric" and METRIC_H or ROWS_H end
    for _,card in ipairs(view.cards) do
        local cols=card.kind=="metric" and 3 or 2
        local group=card.kind=="metric" and "metric" or "wide"
        if mode~=group or col>=cols then
            if mode then y=y+height(mode)+GAP end
            col,mode=0,group
        end
        local cw=(w-(cols-1)*GAP)/cols
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT",view.content,"TOPLEFT",col*(cw+GAP),-y)
        card:SetSize(cw,height(card.kind))
        card.col=col
        col=col+1
    end
    local total=mode and y+height(mode) or 0
    view.content:SetSize(w,math.max(total,1))
    if view.empty then if #view.cards==0 then view.empty:Show() else view.empty:Hide() end end
end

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
        card.index,card.item=index,item
        card.title:SetText(string.upper(def and Spec.titleOf(def,item,lang()) or T("WS_MISSING")))
        card:Show()
        view.cards[#view.cards+1]=card
        if kind=="metric" then view.tiles[#view.tiles+1]=card else view.lists[#view.lists+1]=card end
    end
    view.signature=#items
    layoutCards(view)
end

local function fillCard(card,ws)
    local r=S.evaluateItem(card.item,ws)
    if r.missing then
        card.value:SetText("–"); card.caption:SetText(T("WS_MISSING_HINT")); return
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
        local w=(card:GetWidth() or 300)-20
        local h=(card:GetHeight() or ROWS_H)-28-44
        local gap=2
        local cw=n>0 and math.max(2,(w-(n-1)*gap)/n) or 0
        for i,col in ipairs(card.columns) do
            local row=rows[i]
            if row and i<=n and type(row.value)=="number" and max>0 then
                col:ClearAllPoints()
                col:SetPoint("BOTTOMLEFT",card,"BOTTOMLEFT",10+(i-1)*(cw+gap),40)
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
    for n,line in ipairs(card.lines) do
        local row=rows[n]
        line.name:SetText(row and keyText(row) or "")
        line.value:SetText(row and format(r.unit,row.value) or "")
    end
    local status=r.status
    card.caption:SetText(#rows==0 and caption(status,T("C_EMPTY_LIST")) or caption(status=="ok" and "" or status,defCaption(r.def)))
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
    end,140)
    view.scope:SetPoint("TOPRIGHT",0,0)
    view.libraryButton=Theme.CreateButton(view,T("LIB_OPEN"),110,22,"primary",function() S.ToggleLibrary() end)
    view.libraryButton:SetPoint("RIGHT",view.scope,"LEFT",-8,0)
    local scroll=CreateFrame("ScrollFrame",nil,view,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",0,-34); scroll:SetPoint("BOTTOMRIGHT",-22,22)
    local content=CreateFrame("Frame",nil,scroll)
    content:SetSize(1,1)
    scroll:SetScrollChild(content)
    view.scroll,view.content=scroll,content
    view.empty=Theme.CreateText(content,"GameFontHighlight","muted")
    view.empty:SetPoint("TOPLEFT",4,-8)
    view.empty:SetText(T("WS_EMPTY"))
    view.note=Theme.CreateText(view,"GameFontHighlightSmall","muted")
    view.note:SetPoint("BOTTOMLEFT",0,4); view.note:SetPoint("RIGHT",0,0)
    view.note:SetText(T("WS_NOTE"))
    view.cards={}
    syncCards(view)
    view.workspace=workspaceSettings()
    view.layout=function() layoutCards(view) end
    view:SetScript("OnSizeChanged",view.layout)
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
    for i,r in ipairs(RANGES) do view.ranges[i]:SetActive(r[1]==ws.range) end
    view.scope:SetLabel(T(ws.scope=="all" and "SCOPE_ALL" or "SCOPE_CHAR"))
    view.scope:SetActive(ws.scope=="character")
    -- another workspace or changed items: rebuild the cards
    local items=ns.NexusSpec.items(ws)
    if rawget(view,"workspace")~=ws or rawget(view,"signature")~=#items or rawget(view,"dirty") then
        view.workspace,view.dirty=ws,nil
        syncCards(view)
    end
    if view.layout then view.layout() end
    if not ns.NexusQuery then return end
    for _,card in ipairs(view.cards) do fillCard(card,ws) end
end
S.RegisterPage("workspace","NAV_WORKSPACE",workspaceBuild,workspaceRefresh)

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

-- Context menu of a card ---------------------------------------------------------------------------------
local function moveItem(index,delta)
    local items=ns.NexusSpec.items(workspaceSettings())
    local to=index+delta
    if to<1 or to>#items then return end
    items[index],items[to]=items[to],items[index]
    refreshWorkspace()
end
local MENU={{"MENU_EDIT",function(c) S.OpenBuilder(c.index) end},
    {"MENU_EXPORT",function(c) S.ExportItem(c.index) end},
    {"MENU_LEFT",function(c) moveItem(c.index,-1) end},{"MENU_RIGHT",function(c) moveItem(c.index,1) end},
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
    local out=Spec.export(def,lang())
    if item.title then out.title=item.title end
    if item.range then out.range=Spec.copy(Spec.ITEM_RANGES[item.range]) end
    local text=Spec.encode(out,true)
    if ns.UI.ExportFrame and ns.UI.ExportFrame.ShowText then ns.UI.ExportFrame:ShowText(text,T("EXPORT_TITLE")) end
    return text
end

-- The active workspace's components as one package (definitions only, no recorded data).
function S.ExportWorkspace()
    local Spec=ns.NexusSpec
    local ws=workspaceSettings()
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

-- Library side bar ---------------------------------------------------------------------------------
local VIEW_NAMES={metric="V_METRIC",list="V_LIST",bar="V_BAR"}
local LIB_ROWS=40
function S.ToggleLibrary(force)
    local Theme,Spec=ns.Theme,ns.NexusSpec
    local view=S.views.workspace
    local lib=S.libraryPanel
    if not lib then
        lib=CreateFrame("Frame",nil,view,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(lib,"panel","accent")
        lib:SetPoint("TOPRIGHT",view,"TOPRIGHT",0,-30); lib:SetPoint("BOTTOMRIGHT",view,"BOTTOMRIGHT",0,22)
        lib:SetWidth(300); lib:SetFrameStrata("HIGH"); lib:EnableMouse(true)
        local title=Theme.CreateText(lib,"GameFontNormal","accent")
        title:SetPoint("TOPLEFT",12,-10); title:SetText(T("LIB_TITLE"))
        local close=Theme.CreateCloseButton(lib,function() lib:Hide() end)
        close:SetPoint("TOPRIGHT",-4,-4)
        lib.import=Theme.CreateButton(lib,T("LIB_IMPORT"),134,22,"primary",function() S.OpenImport() end)
        lib.import:SetPoint("TOPLEFT",10,-34)
        lib.spec=Theme.CreateButton(lib,T("LIB_SPEC"),134,22,"default",function()
            if ns.UI.ExportFrame and ns.UI.ExportFrame.ShowText then ns.UI.ExportFrame:ShowText(Spec.describe(lang()),T("LIB_SPEC_TITLE")) end
        end)
        lib.spec:SetPoint("LEFT",lib.import,"RIGHT",8,0)
        lib.package=Theme.CreateButton(lib,T("LIB_PACKAGE"),276,22,"default",function() S.ExportWorkspace() end)
        lib.package:SetPoint("TOPLEFT",10,-60)
        local hint=Theme.CreateText(lib,"GameFontHighlightSmall","muted")
        hint:SetPoint("TOPLEFT",12,-88); hint:SetPoint("RIGHT",-12,0); hint:SetText(T("LIB_HINT"))
        local scroll=CreateFrame("ScrollFrame",nil,lib,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",6,-126); scroll:SetPoint("BOTTOMRIGHT",-26,8)
        local content=CreateFrame("Frame",nil,scroll)
        content:SetSize(260,1)
        scroll:SetScrollChild(content)
        lib.content,lib.rows=content,{}
        for i=1,LIB_ROWS do
            local r=CreateFrame("Frame",nil,content)
            r:SetSize(260,30); r:SetPoint("TOPLEFT",0,-(i-1)*32)
            r.name=Theme.CreateText(r,"GameFontHighlight","text")
            r.name:SetPoint("TOPLEFT",4,-2); r.name:SetPoint("RIGHT",-64,0); r.name:SetWordWrap(false)
            r.kind=Theme.CreateText(r,"GameFontHighlightSmall","muted")
            r.kind:SetPoint("TOPLEFT",4,-16)
            r.add=Theme.CreateButton(r,"+",26,22,"primary",function()
                if r.id and Spec.addItem(workspaceSettings(),r.id) then refreshWorkspace() end
            end)
            r.add:SetPoint("RIGHT",0,0)
            r.remove=Theme.CreateButton(r,"×",26,22,"default",function()
                if r.id and r.origin~="builtin" then Spec.remove(r.id); S.ToggleLibrary(true); refreshWorkspace() end
            end)
            r.remove:SetPoint("RIGHT",r.add,"LEFT",-4,0)
            r:Hide()
            lib.rows[i]=r
        end
        S.libraryPanel=lib
        lib:Hide()
    end
    if force==nil and lib:IsShown() then lib:Hide(); return lib end
    local list=Spec.list()
    for i,r in ipairs(lib.rows) do
        local e=list[i]
        if e then
            r.id,r.origin=e.id or e.def.id,e.origin
            r.name:SetText(Spec.titleOf(e.def,nil,lang()))
            r.kind:SetText(T(VIEW_NAMES[e.def.view] or "V_METRIC").." · "..T("ORIGIN_"..e.origin))
            if e.origin=="builtin" then r.remove:Hide() else r.remove:Show() end
            r:Show()
        else r.id=nil; r:Hide() end
    end
    lib.content:SetHeight(math.max(1,math.min(#list,LIB_ROWS)*32))
    lib:Show()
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
            local ids=S.SaveImport(result)
            d.edit:SetText("")
            d.result=nil; d.save:Disable()
            d.status:SetText(T("IMP_DONE",#ids))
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
    view.repQueue=Theme.CreateButton(rep,T("REP_QUEUE"),200,24,"primary",queue)
    view.repQueue:SetPoint("LEFT",view.repCopy,"RIGHT",8,0)
    if ns.ReloadButton then ns.ReloadButton.Overlay(view.repQueue,T("REP_QUEUE_RELOAD"),"primary",queue) end
    view.repState=Theme.CreateText(rep,"GameFontHighlightSmall","text")
    view.repState:SetPoint("LEFT",view.repQueue,"RIGHT",12,0); view.repState:SetPoint("RIGHT",-12,0)
    view.repState:SetWordWrap(false)
end
local function optionsRefresh(view)
    local N=ns.NexusTheme
    local t=N.settings()
    for _,b in ipairs(view.presets) do b:SetActive(b.id==t.preset and t.accent==t.preset and t.main==nil) end
    view.reset:SetEnabled(t.main~=nil)
    view.lang:SetLabel(T("LANGUAGE",T("LANG_"..L.choice())))
    if ns.Diag then
        local c=ns.Diag.counts()
        view.repState:SetText(T("REP_STATE",#ns.Diag.entries(),c.error or 0,c.warn or 0))
    end
end
S.RegisterPage("options","NAV_OPTIONS",optionsBuild,optionsRefresh)
