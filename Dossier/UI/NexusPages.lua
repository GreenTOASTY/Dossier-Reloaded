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
        C_INDEXING="Daten werden aufgebaut …",
        HISTORY_TITLE="Historische Daten fehlen in dieser Ansicht",
        HISTORY_TOOLTIP="Das Ergebnis kann unvollständig sein, weil frühere Daten im Archiv liegen. Aktiviere bzw. lade Dossier_History, damit Nexus sie verwenden kann.",
        HISTORY_SHOW="Historienhinweise anzeigen",HISTORY_HIDE="Historienhinweise ausblenden",
        C_PARTIAL_OFF="Unvollständig: teilweise nicht aufgezeichnet",C_ARCHIVED="Zeitraum liegt im Archiv",
        C_OFF="Wird nicht aufgezeichnet",C_NODATA="Noch keine Daten",C_PER_ACTIVE="je aktiver Stunde",
        C_ACTIVE="Pausen über 5 min zählen nicht",C_EMPTY_LIST="Noch keine Einträge.",XP_UNIT="EP",
        WS_NOTE="Rechtsklick auf eine Karte: bearbeiten, exportieren, verschieben, entfernen. „Bibliothek“ fügt Komponenten hinzu oder importiert eigene.",
        WS_EMPTY="Dieser Workspace ist leer. Öffne die Bibliothek, um Komponenten hinzuzufügen.",WS_MISSING="Komponente fehlt",
        WS_MISSING_HINT="Die Definition wurde aus der Bibliothek entfernt.",
        LIB_OPEN="Bibliothek",LIB_SUB="Hinzufügen · teilen · importieren",LIB_ALL="Alle",LIB_STD="Standard",LIB_OWN="Eigene",LIB_SHARE_PACKAGE="Komponenten teilen",LIB_SHARE="Workspace teilen",FILTER="Filter",PILL_LIVE="Live · alle 2 s",FOOT_TIP="Tipp: Layout bearbeiten, dann Ecken ziehen",LIB_TITLE="Komponentenbibliothek",LIB_IMPORT="Importieren",LIB_SPEC="Spezifikation für KI",LIB_PACKAGE="Komponenten dieses Workspace als Paket exportieren",EXPORT_PACKAGE_TITLE="Komponentenpaket als Text (zum Teilen oder Importieren)",
        LIB_SPEC_TITLE="Dossier Component Specification (für ChatGPT, Claude usw.)",
        LIB_HINT="„+“ fügt die Komponente dem Workspace hinzu. Eigene Komponenten: Spezifikation kopieren, deiner KI beschreiben, was du willst, Antwort importieren.",
        CREATE_SIMPLE="Simple",CREATE_ADVANCED="Advanced",CREATE_IMPORT="Import",CREATE_PREVIEW="Live-Vorschau",
        CREATE_ONLY="In Bibliothek speichern",CREATE_PLACE="Speichern & platzieren",CREATE_SOURCE="Datenquelle",
        CREATE_AGG="Aggregation",CREATE_FIELD="Feld",CREATE_GROUP="Gruppierung",CREATE_OP="Verknüpfung",CREATE_TERM="Operand %d",
        CREATE_FILTER="Lokaler Filter",CREATE_FILTER_VALUE="Wert",CREATE_FILTER_ADD="+ Filter",CREATE_REMOVE="Entfernen",
        CREATE_TERMS_ADD="+ Operand",CREATE_FILTER_BAD="Wert passt nicht zum Feld.",E_SCOPE="Ungültiger Charakterfilter",
        LIB_CREATE="+ Komponente erstellen",CREATE_TEMPLATE="Vorlage",CREATE_VALUES="Weitere Kennzahlen",CREATE_ADD_VALUE="+ Kennzahl",CREATE_CLEAR="Leeren",
        CREATE_CARD_MENU="Als eigene Komponente speichern",CREATE_DONE="„%s“ gespeichert.",CREATE_BAD="Komponente konnte nicht gespeichert werden.",
        ORIGIN_builtin="eingebaut",ORIGIN_own="eigene",ORIGIN_import="importiert",
        V_METRIC="Kennzahl",V_LIST="Liste",V_BAR="Balken",V_LINE="Linie",V_TABLE="Tabelle",V_TIMELINE="Zeitleiste",V_MAP="Karte",
        MAP_EMPTY="Keine Kills mit Position", MAP_TILES="Kartengrafik nicht verfügbar",
        LAYER_MENU="Karte gestalten",
        ROUTE_MENU="Laufweg aus Aufzeichnung", ROUTE_TITLE="Aufgezeichneten Laufweg teilen",
        ROUTE_FROM="Beginn (JJJJ-MM-TT HH:MM:SS)", ROUTE_TO="Ende (JJJJ-MM-TT HH:MM:SS)",
        ROUTE_NOTE="Der Export enthält Karten und Wegpunkte. Leer bedeutet frühester bzw. jüngster verfügbarer Zeitpunkt.",
        ROUTE_EXPORT="Als Text öffnen", ROUTE_PLACE="Im Workspace speichern", ROUTE_NAME="Laufweg",
        ROUTE_SCOPE="Für diese Auswahl ist kein eigener aktiver Charakter bekannt.",
        ROUTE_TIME="Bitte gib einen gültigen Zeitraum ein.", ROUTE_FULL="Dieser Workspace ist voll.",
        ROUTE_empty="Für den Zeitraum gibt es keinen durchgehenden Laufweg.",
        ROUTE_limit="Dieser Laufweg ist zu lang. Wähle einen kürzeren Zeitraum.",
        ROUTE_indexing="Der Index wird aufgebaut. Versuche es gleich erneut.",
        ROUTE_history="Für diesen Zeitraum fehlt die Historie. Lade sie oder wähle einen kürzeren Zeitraum.",
        MAP_COUNT="%s Kills", MAP_ZONE="Karte %d", MAP_CYCLE="%s  >",
        FILTER_ADD="+ Filter",FILTER_SEL="Auswahl",FILTER_WS_TITLE="Filter für den Workspace",FILTER_CARD_TITLE="Filter dieser Karte",
        FILTER_FIELD="Feld",FILTER_VALUE="Wert",FILTER_APPLY="Hinzufügen",FILTER_CLEAR="Alle entfernen",FILTER_HINT="Gilt für alle Karten, deren Quelle das Feld kennt. Klick auf eine Zeile oder Säule wählt aus.",
        FILTER_CARD_HINT="Gilt nur für diese Karte.",FILTER_NONE="Keine Filter.",MENU_FILTER="Filter …",
        TBL_KEY="Eintrag",TBL_VALUE="Wert",TBL_N="Anzahl",TBL_SHARE="Anteil",TL_COUNT="%d Ereignisse",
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
        HUD_ADD="Auf HUD anzeigen",HUD_EMPTY="Keine Anzeigen auf dem HUD.",HUD_LOCK="Sperren",HUD_UNLOCK="Entsperren",
        HUD_REMOVE="Vom HUD entfernen",HUD_STATE_LOCKED="fixiert",HUD_STATE_FREE="verschiebbar",HUD_MAX="Das HUD enthält bereits %d Anzeigen.",
        HUD_EYEBROW="SPIELOBERFLÄCHE",HUD_SUMMARY="%d Anzeigen · %d sichtbar",HUD_SHOW_ALL="Alle einblenden",HUD_HIDE_ALL="Alle ausblenden",
        HUD_SEARCH="Anzeigen durchsuchen …",HUD_SHOW="Einblenden",HUD_HIDE="Ausblenden",HUD_LOCATE="Anzeigen",HUD_OPTIONS="Optionen",
        HUD_STATE_HIDDEN="ausgeblendet",HUD_GEOM="%d × %d · X %d / Y %d · %s",HUD_NONE_MATCH="Keine passenden Anzeigen.",
        HUD_NEW="Neue Anzeige: %s",HUD_ADD_BUTTON="+ Zum HUD hinzufügen",HUD_VIEW="Dossier schließen und HUD ansehen",
        HUD_NOTE="Ausblenden und Entfernen betreffen nur die HUD-Anzeige; die Komponente bleibt im Dossier.",
        HUD_OPT_TITLE="HUD-Anzeige · Darstellung",HUD_OPT_W="Breite (px)",HUD_OPT_H="Höhe (px)",HUD_OPT_ALPHA="Deckkraft: %d %%",
        HUD_OPT_LOCK="Fixiert (klickdurchlässig)",HUD_OPT_CLEAR="Transparenter Hintergrund",HUD_OPT_BARE="Nur Wert anzeigen (Mini-HUD)",
        HUD_OPT_INFO="Das Original im Dossier bleibt unverändert. Nur diese Anzeige wird eingestellt.",HUD_OPT_SAVE="Speichern",HUD_OPT_CANCEL="Abbrechen",
        OPT_LOOK="Erscheinungsbild",OPT_MAIN="Hauptfarbe wählen",OPT_ACCENT="Akzentfarbe wählen",WS_DUP="Duplizieren",WS_COPY="%s · Kopie",WS_NEW_STD="Neuer Workspace (Standard)",WS_NEW_STARTER="Vorlage: %s",WS_DELETE="Workspace löschen?",WS_PACKAGE="Komponenten exportieren",
        OPT_LOOK_HINT="Presets setzen Haupt- und Akzentfarbe. Die Kugeln oben rechts öffnen denselben Farbwähler.",
        OPT_VIEW="Sprache und Ansicht",OPT_CLASSIC_HINT="Die alte Ansicht bleibt erreichbar, bis Nexus alles abdeckt.",
        REP_TITLE="Fehler melden oder Vorschlag machen",REP_HINT="Was ist passiert? (optional, kurz)",
        REP_TEXT="Der Bericht enthält das Protokoll der letzten Aktionen und Fehler von Dossier, Versionen und Speicherzustand, ohne Namen. Der Companion speichert den Bericht mit einem pseudonymisierten Journalausschnitt lokal.",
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
        C_INDEXING="Building data …",
        HISTORY_TITLE="Historical data is unavailable in this view",
        HISTORY_TOOLTIP="The result may be incomplete because older data is archived. Enable or load Dossier_History to use it in Nexus.",
        HISTORY_SHOW="Show history notices",HISTORY_HIDE="Hide history notices",
        C_PARTIAL_OFF="Incomplete: partly not recorded",C_ARCHIVED="Period lies in the archive",
        C_OFF="Not recorded",C_NODATA="No data yet",C_PER_ACTIVE="per active hour",
        C_ACTIVE="Breaks over 5 min do not count",C_EMPTY_LIST="No entries yet.",XP_UNIT="XP",
        WS_NOTE="Right click on a card: edit, export, move, remove. \"Library\" adds components or imports your own.",
        WS_EMPTY="This workspace is empty. Open the library to add components.",WS_MISSING="Component missing",
        WS_MISSING_HINT="The definition was removed from the library.",
        LIB_OPEN="Library",LIB_SUB="Add · share · import",LIB_ALL="All",LIB_STD="Standard",LIB_OWN="Own",LIB_SHARE_PACKAGE="Share components",LIB_SHARE="Share workspace",FILTER="Filter",PILL_LIVE="Live · every 2 s",FOOT_TIP="Tip: edit the layout, then drag the corners",LIB_TITLE="Component library",LIB_IMPORT="Import",LIB_SPEC="Specification for AI",LIB_PACKAGE="Export this workspace's components as a package",EXPORT_PACKAGE_TITLE="Component package as text (to share or import)",
        LIB_SPEC_TITLE="Dossier Component Specification (for ChatGPT, Claude etc.)",
        LIB_HINT="\"+\" adds the component to the workspace. Your own: copy the specification, tell your AI what you want, import the answer.",
        CREATE_SIMPLE="Simple",CREATE_ADVANCED="Advanced",CREATE_IMPORT="Import",CREATE_PREVIEW="Live preview",
        CREATE_ONLY="Save to library",CREATE_PLACE="Save & place",CREATE_SOURCE="Data source",
        CREATE_AGG="Aggregation",CREATE_FIELD="Field",CREATE_GROUP="Grouping",CREATE_OP="Operation",CREATE_TERM="Operand %d",
        CREATE_FILTER="Local filter",CREATE_FILTER_VALUE="Value",CREATE_FILTER_ADD="+ Filter",CREATE_REMOVE="Remove",
        CREATE_TERMS_ADD="+ Operand",CREATE_FILTER_BAD="Value does not match the field.",E_SCOPE="Invalid character filter",
        LIB_CREATE="+ Create component",CREATE_TEMPLATE="Template",CREATE_VALUES="Additional values",CREATE_ADD_VALUE="+ Value",CREATE_CLEAR="Clear",
        CREATE_CARD_MENU="Save as own component",CREATE_DONE="Saved “%s”.",CREATE_BAD="Could not save component.",
        ORIGIN_builtin="built-in",ORIGIN_own="own",ORIGIN_import="imported",
        V_METRIC="Figure",V_LIST="List",V_BAR="Bars",V_LINE="Line",V_TABLE="Table",V_TIMELINE="Timeline",V_MAP="Map",
        MAP_EMPTY="No kills with a position", MAP_TILES="Map artwork unavailable",
        LAYER_MENU="Edit map layer",
        ROUTE_MENU="Route from recording", ROUTE_TITLE="Share a recorded route",
        ROUTE_FROM="Start (YYYY-MM-DD HH:MM:SS)", ROUTE_TO="End (YYYY-MM-DD HH:MM:SS)",
        ROUTE_NOTE="The export contains maps and waypoints. Blank uses the earliest or latest available time.",
        ROUTE_EXPORT="Open as text", ROUTE_PLACE="Save in workspace", ROUTE_NAME="Route",
        ROUTE_SCOPE="There is no active character for the selected scope.",
        ROUTE_TIME="Enter a valid time range.", ROUTE_FULL="This workspace is full.",
        ROUTE_empty="No continuous route was recorded during this time.",
        ROUTE_limit="This route is too long. Select a shorter range.",
        ROUTE_indexing="The index is building. Try again shortly.",
        ROUTE_history="History is missing for this range. Load it or select a shorter range.",
        MAP_COUNT="%s kills", MAP_ZONE="Map %d", MAP_CYCLE="%s  >",
        FILTER_ADD="+ Filter",FILTER_SEL="Selection",FILTER_WS_TITLE="Workspace filter",FILTER_CARD_TITLE="Filter of this card",
        FILTER_FIELD="Field",FILTER_VALUE="Value",FILTER_APPLY="Add",FILTER_CLEAR="Remove all",FILTER_HINT="Applies to every card whose source has the field. Clicking a row or column selects.",
        FILTER_CARD_HINT="Applies to this card only.",FILTER_NONE="No filters.",MENU_FILTER="Filter …",
        TBL_KEY="Entry",TBL_VALUE="Value",TBL_N="Count",TBL_SHARE="Share",TL_COUNT="%d events",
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
        HUD_ADD="Show on HUD",HUD_EMPTY="No displays on the HUD.",HUD_LOCK="Lock",HUD_UNLOCK="Unlock",
        HUD_REMOVE="Remove from HUD",HUD_STATE_LOCKED="locked",HUD_STATE_FREE="movable",HUD_MAX="The HUD already has %d displays.",
        HUD_EYEBROW="GAME SCREEN",HUD_SUMMARY="%d displays · %d visible",HUD_SHOW_ALL="Show all",HUD_HIDE_ALL="Hide all",
        HUD_SEARCH="Search displays …",HUD_SHOW="Show",HUD_HIDE="Hide",HUD_LOCATE="Locate",HUD_OPTIONS="Options",
        HUD_STATE_HIDDEN="hidden",HUD_GEOM="%d × %d · X %d / Y %d · %s",HUD_NONE_MATCH="No matching displays.",
        HUD_NEW="New display: %s",HUD_ADD_BUTTON="+ Add to HUD",HUD_VIEW="Close Dossier and view HUD",
        HUD_NOTE="Hiding and removing only affect the HUD display; the component stays in Dossier.",
        HUD_OPT_TITLE="HUD display · Appearance",HUD_OPT_W="Width (px)",HUD_OPT_H="Height (px)",HUD_OPT_ALPHA="Opacity: %d %%",
        HUD_OPT_LOCK="Locked (click-through)",HUD_OPT_CLEAR="Transparent background",HUD_OPT_BARE="Show value only (mini HUD)",
        HUD_OPT_INFO="The original in Dossier stays unchanged. Only this display is configured.",HUD_OPT_SAVE="Save",HUD_OPT_CANCEL="Cancel",
        OPT_LOOK="Appearance",OPT_MAIN="Choose main colour",OPT_ACCENT="Choose accent colour",WS_DUP="Duplicate",WS_COPY="%s · Copy",WS_NEW_STD="New workspace (standard)",WS_NEW_STARTER="Template: %s",WS_DELETE="Delete workspace?",WS_PACKAGE="Export components",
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
    ["xp/count"]=function(v) return v and L.number(math.floor(v+0.5)).." "..T("XP_UNIT") or "–" end,
}
local function format(unit,v) return (FORMAT[unit] or FORMAT.count)(v) end

local COVERAGE={indexing="C_INDEXING",archived="C_ARCHIVED",off="C_OFF",["no-data"]="C_NODATA",empty="C_NODATA"}
local function caption(status,default)
    if status=="partial" then return T("C_PARTIAL_OFF") end
    return COVERAGE[status] and T(COVERAGE[status]) or default or ""
end

-- Workspace -----------------------------------------------------------------------------------------
-- M3: the workspace shows the components listed in ws.items (definitions from the library, see
-- Nexus/Spec.lua). Right click on a card: edit (title, period, characters), export, move, remove.
-- "Library" opens the side bar with built-in, own and imported components and the import dialog.
local RANGES={{"session",{last="session"},"RANGE_SESSION"},{"today",{last="today"},"RANGE_TODAY"},
    {"week",{days=7},"RANGE_WEEK"},{"all",{last="all"},"RANGE_ALL"}}

local VIEW_NAMES={metric="V_METRIC",list="V_LIST",bar="V_BAR",line="V_LINE",table="V_TABLE",timeline="V_TIMELINE",map="V_MAP"}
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

-- M5: filters of a card: the workspace filters (ws.where), the linked selection (ws.select) and the
-- card's own filter (item.where). Returns a scope table or nil.
local TL_MAX=60
function S.filterScope(ws,item)
    local list={}
    for _,c in ipairs(type(ws)=="table" and type(ws.where)=="table" and ws.where or {}) do list[#list+1]=c end
    local sel=type(ws)=="table" and ws.select
    if type(sel)=="table" and sel.field then list[#list+1]={sel.field,"eq",sel.value} end
    for _,c in ipairs(type(item)=="table" and type(item.where)=="table" and item.where or {}) do list[#list+1]=c end
    return #list>0 and {where=list} or nil
end
-- Evaluates one item: {kind="metric", value, unit, status} or {kind="rows", rows, unit, status}.
function S.evaluateItem(item,ws,definition)
    local Spec,Q=ns.NexusSpec,ns.NexusQuery
    local def=definition or Spec.get(item.ref)
    if not def then return {missing=true} end
    local range=item.range and Spec.ITEM_RANGES[item.range] or def.range or rangeOf(ws)
    local J=ns.ReloadedJournal
    local scopeId=item.scope or def.scope or ws.scope
    local scope=S.filterScope(ws,item)
    if scopeId=="character" and J and J.actor then scope=scope or {}; scope.actor=J.actor end
    local values,historyMissing={}
    for i,part in ipairs(def.parts and def.parts.values or {}) do
        local r=Q.evaluate(part.formula,def.defs,range,scope)
        historyMissing=historyMissing or r.historyMissing
        values[i]={value=r.value,unit=part.unit or r.unit,status=r.status}
    end
    if def.view=="metric" then
        local r=Q.evaluate(def.formula,def.defs,range,scope)
        return {def=def,kind="metric",values=values,value=r.value,unit=def.unit or r.unit,status=r.status,
            historyMissing=historyMissing or r.historyMissing,primaryHistoryMissing=r.historyMissing,recordingOff=r.recordingOff}
    end
    if def.view=="map" then
        local maps,c={},{}
        if def.route then
            maps=ns.NexusRoute.groups(def.route)
        elseif def.query then
            local r=Q.mapPoints(def.query,range,scope)
            maps,c=r.maps,r.coverage
        end
        if def.layer then maps=ns.NexusPinLayer.merge(maps,def.layer) end
        return {def=def,kind="map",values=values,maps=maps,status=c.status or "ok",
            historyMissing=historyMissing or c.historyMissing,primaryHistoryMissing=c.historyMissing,
            recordingOff=c.recordingOff}
    end
    if def.view=="timeline" then
        local e=Q.events(def.query,range,scope,TL_MAX)
        return {def=def,kind="events",values=values,events=e.events or {},from=e.from,to=e.to,unit=def.unit or e.unit,
            status=e.coverage and e.coverage.status or (e.error and "error") or "ok",
            historyMissing=historyMissing or (e.coverage and e.coverage.historyMissing),
            primaryHistoryMissing=e.coverage and e.coverage.historyMissing,recordingOff=e.coverage and e.coverage.recordingOff}
    end
    local r=Q.run(def.query,range,scope)
    return {def=def,kind="rows",values=values,rows=r.rows or {},unit=def.unit or r.unit,status=r.coverage and r.coverage.status or r.status,
        historyMissing=historyMissing or (r.coverage and r.coverage.historyMissing),
        primaryHistoryMissing=r.coverage and r.coverage.historyMissing,recordingOff=r.coverage and r.coverage.recordingOff}
end

local ROWS,BARS=6,24
local POINTS,TABLE_ROWS,TICKS=48,12,60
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
    card.historyNotice=CreateFrame("Frame",nil,card)
    card.historyNotice:SetSize(14,16); card.historyNotice:SetPoint("TOPRIGHT",-27,-6)
    card.historyNotice:EnableMouse(true)
    local notice=C.text(card.historyNotice,"meta","muted")
    notice:SetPoint("CENTER"); notice:SetText("!")
    card.historyNotice:SetScript("OnEnter",function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:SetText(T("HISTORY_TITLE"))
        GameTooltip:AddLine(T("HISTORY_TOOLTIP"),0.8,0.8,0.8,true)
        GameTooltip:Show()
    end)
    local function hideTooltip(self)
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end
    card.historyNotice:SetScript("OnLeave",hideTooltip)
    card.historyNotice:SetScript("OnHide",hideTooltip)
    card.historyNotice:Hide()
    if kind=="metric" then
        card.box.value=box(card)
        card.value=boxText(card,card.box.value,"value","accent")
    else
        card.box.chart=box(card)
    end
    local chart=card.box.chart
    if kind=="map" then
        card.nexusMap=ns.NexusMapView.create(chart,T,function() if S.OpenItemMenu then S.OpenItemMenu(card) end end)
    elseif kind=="rows" then
        card.lines={}
        for n=1,ROWS do
            local name=C.text(chart,"small","text")
            name:SetWordWrap(false)
            local value=C.text(chart,"small","muted")
            value:SetJustifyH("RIGHT")
            -- M5: a click on a row selects its key for the whole workspace (linked selection)
            local hit=CreateFrame("Button",nil,chart)
            hit:SetScript("OnClick",function(self,button)
                if button=="RightButton" then if S.OpenItemMenu then S.OpenItemMenu(card) end
                elseif self.key~=nil then S.SelectKey(card,self.key) end
            end)
            if hit.RegisterForClicks then hit:RegisterForClicks("LeftButtonUp","RightButtonUp") end
            card.lines[n]={name=name,value=value,hit=hit}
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
            col:SetScript("OnMouseUp",function(self,button)
                if button=="RightButton" then if S.OpenItemMenu then S.OpenItemMenu(card) end
                elseif self.rawKey~=nil then S.SelectKey(card,self.rawKey) end
            end)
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
    elseif kind=="line" or kind=="timeline" then
        -- M5 line: connected points (one per row), hover shows key and value.
        -- M5 timeline: one tick per record on a time axis, hover shows time and label.
        local tip=function(self)
            if not self.key or not GameTooltip then return end
            GameTooltip:SetOwner(self,"ANCHOR_TOP")
            GameTooltip:SetText(self.key,1,1,1)
            if self.label then GameTooltip:AddLine(self.label,0.8,0.8,0.8) end
            GameTooltip:Show()
        end
        card.marks={}
        local count=kind=="line" and POINTS or TICKS
        for n=1,count do
            local m=CreateFrame("Frame",nil,chart)
            m:EnableMouse(true)
            m.dot=m:CreateTexture(nil,"OVERLAY")
            m.dot:SetTexture(FLAT); m.dot:SetVertexColor(Theme.Color("accent"))
            m:SetScript("OnEnter",tip)
            m:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
            m:SetScript("OnMouseUp",function(self,button)
                if button=="RightButton" then if S.OpenItemMenu then S.OpenItemMenu(card) end
                elseif self.rawKey~=nil then S.SelectKey(card,self.rawKey) end
            end)
            m:Hide()
            card.marks[n]=m
        end
        if kind=="line" then
            card.segs={}
            for n=1,POINTS-1 do
                local l=chart:CreateLine(nil,"ARTWORK")
                l:SetThickness(2); l:SetColorTexture(Theme.Color("accent")); l:Hide()
                card.segs[n]=l
            end
        else
            card.base=chart:CreateTexture(nil,"BORDER")
            card.base:SetTexture(FLAT); card.base:SetVertexColor(Theme.Color("edge")); card.base:SetHeight(1)
            card.base:SetPoint("LEFT",chart,"LEFT",0,0); card.base:SetPoint("RIGHT",chart,"RIGHT",0,0)
        end
        local axis=box(card)
        card.box.axis=axis
        card.top=C.text(axis,"meta","muted")
        card.top:SetPoint("CENTER",0,0)
        card.first=C.text(axis,"meta","muted")
        card.first:SetPoint("BOTTOMLEFT",0,0)
        card.last=C.text(axis,"meta","muted")
        card.last:SetPoint("BOTTOMRIGHT",0,0)
    elseif kind=="table" then
        -- M5 table: entry, value, count, share; a click on a row selects its key
        local function cell(parent,justify,color)
            local t=C.text(parent,"small",color or "text"); t:SetJustifyH(justify); t:SetWordWrap(false)
            return t
        end
        card.head={key=cell(chart,"LEFT","muted"),value=cell(chart,"RIGHT","muted"),n=cell(chart,"RIGHT","muted"),share=cell(chart,"RIGHT","muted")}
        card.head.key:SetText(T("TBL_KEY")); card.head.value:SetText(T("TBL_VALUE"))
        card.head.n:SetText(T("TBL_N")); card.head.share:SetText(T("TBL_SHARE"))
        card.trows={}
        for n=1,TABLE_ROWS do
            local row=CreateFrame("Button",nil,chart)
            row.key,row.value,row.n,row.share=cell(row,"LEFT"),cell(row,"RIGHT","accent"),cell(row,"RIGHT","muted"),cell(row,"RIGHT","muted")
            row:SetScript("OnClick",function(self,button)
                if button=="RightButton" then if S.OpenItemMenu then S.OpenItemMenu(card) end
                elseif self.rawKey~=nil then S.SelectKey(card,self.rawKey) end
            end)
            if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp","RightButtonUp") end
            row:Hide()
            card.trows[n]=row
        end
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
    view.pool=rawget(view,"pool") or {}
    local used={}
    for _,card in ipairs(view.cards or {}) do card:Hide() end
    view.cards,view.tiles,view.lists={},{},{}
    for index,item in ipairs(items) do
        local def=Spec.get(item.ref)
        local kind=ns.NexusSpec.cardKind(def)
        used[kind]=(used[kind] or 0)+1
        view.pool[kind]=view.pool[kind] or {}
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

local function fitPartText(fs,font,id,rect)
    if not fs.SetFont then return end
    local maxSize=ns.NexusParts.fontSize(id,rect.h)
    local size=math.max(1,math.min(maxSize,math.floor(rect.h)))
    fs:SetFont(font,size,"")
    local measure=fs.GetUnboundedStringWidth or fs.GetStringWidth
    if not measure then return end
    local width=measure(fs)
    if type(width)=="number" and width>rect.w and rect.w>0 then
        fs:SetFont(font,math.max(1,math.floor(size*rect.w/width)),"")
    end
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
    card.resolvedParts=r
    local menu=r.menu
    if not rawget(card,"projection") and menu and (own or (w>=60 and h>=28)) then
        placePart(card.menu,card,menu)
        local size=math.max(1,math.min(menu.w,menu.h,20))
        card.menu.glyph:SetSize(size,size)
    else
        card.menu:Hide()
    end
    local shown=0
    for _,id in ipairs(P.KINDS[card.kind] or P.KINDS.metric) do
        local b,e=card.box[id],r[id]
        if b then
            if e and not e.hide then
                placePart(b,card,e)
                shown=shown+1
                local fs=P.TEXT[id] and card[id]
                if fs then
                    fitPartText(fs,id=="value" and C.FONT_HEAD or C.FONT_TEXT,id,e)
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
            fitPartText(l.text,C.FONT_TEXT,"label",e)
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
            fitPartText(l.text,C.FONT_HEAD,"value",e)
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
    applyShape(card,P.shapeOf(item,def),w,h)
    if r.chart then card.chartW,card.chartH=r.chart.w,r.chart.h end
end

local SELECT_SKIP={day=true,hour=true,weekday=true,session=true}
local function fillCard(card,ws)
    local r=S.evaluateItem(card.item,ws,rawget(card,"def"))
    local ui=DossierDB and DossierDB.ui
    if r.historyMissing and not card.item.hideHistoryNotice and not (ui and ui.hideHistoryNotice) then
        card.historyNotice:Show()
    else
        card.historyNotice:Hide()
    end
    if r.primaryHistoryMissing and (r.status=="archived" or r.status=="partial") then
        r.status=r.recordingOff and "partial" or "ok"
    end
    if r.missing then
        if card.kind=="metric" then card.value:SetText("–")
        elseif card.kind=="rows" then
            for _,line in ipairs(card.lines) do line.name:SetText(""); line.value:SetText("") end
        elseif card.kind=="bars" then
            for _,col in ipairs(card.columns) do col.key=nil; col:Hide() end
            card.top:SetText(""); card.first:SetText(""); card.last:SetText("")
        elseif card.kind=="line" or card.kind=="timeline" then
            for _,m in ipairs(card.marks) do m.key=nil; m:Hide() end
            for _,l in ipairs(rawget(card,"segs") or {}) do l:Hide() end
            card.top:SetText(""); card.first:SetText(""); card.last:SetText("")
        elseif card.kind=="table" then
            for _,row in ipairs(card.trows) do row:Hide() end
        elseif card.kind=="map" then
            card.nexusMap:update({},card.item,0,0)
        end
        card.caption:SetText(T("WS_MISSING_HINT"))
        return
    end
    for i,extra in ipairs(card.extraValues) do
        local v=r.values[i]
        extra.text:SetText(v and format(v.unit,v.value) or "")
        local rect=card.resolvedParts and card.resolvedParts.values[i]
        if rect and not rect.hide then fitPartText(extra.text,ns.NexusChrome.FONT_HEAD,"value",rect) end
    end
    if r.kind=="metric" then
        card.value:SetText(format(r.unit,r.value))
        local rect=card.resolvedParts and card.resolvedParts.value
        if rect and not rect.hide then fitPartText(card.value,ns.NexusChrome.FONT_HEAD,"value",rect) end
        card.caption:SetText(caption(r.status,defCaption(r.def)))
        return
    end
    local function labelText(key) return r.def.labels=="cause" and T("CAUSE_"..tostring(key)) or tostring(key) end
    local group=r.def.query and r.def.query.group
    local selectable=group and not SELECT_SKIP[group]
    local sel=type(ws)=="table" and ws.select
    local function isSelected(key) return selectable and type(sel)=="table" and sel.field==group and sel.value==key end
    local cw=rawget(card,"chartW") or (card:GetWidth() or 300)-20
    local chh=math.max(1,rawget(card,"chartH") or (card:GetHeight() or 200)-70)
    if card.kind=="map" then
        local hasArt=card.nexusMap:update(r.maps,card.item,cw,chh)
        local message=#r.maps==0 and T("MAP_EMPTY") or (not hasArt and T("MAP_TILES") or "")
        card.caption:SetText(caption(r.status=="ok" and "" or r.status,message))
        return
    end
    if card.kind=="timeline" then
        local ev=r.events or {}
        local stamp=date or os.date
        local t0=ev[1] and ev[1].t or r.from or 0
        if r.from and r.from>0 then t0=math.min(t0,r.from) end
        local t1=math.max(r.to or 0,ev[#ev] and ev[#ev].t or 0,t0+1)
        local span=t1-t0
        for i,m in ipairs(card.marks) do
            local e=ev[i]
            if e then
                local x=(e.t-t0)/span*cw
                m:ClearAllPoints()
                m:SetSize(7,chh)
                m:SetPoint("BOTTOMLEFT",card.box.chart,"BOTTOMLEFT",math.max(0,math.min(cw-7,x-3)),0)
                m.dot:ClearAllPoints(); m.dot:SetSize(2,math.max(4,chh*0.6)); m.dot:SetPoint("CENTER")
                m.dot:SetVertexColor(ns.Theme.Color(isSelected(e.label) and "text" or "accent"))
                m.key=stamp("%d.%m. %H:%M:%S",e.t)
                m.label=(e.label~=nil and labelText(e.label) or "")..(e.value~=nil and " · "..format(r.unit,e.value) or "")
                m.rawKey=selectable and e.label or nil
                m:Show()
            else m.key=nil; m:Hide() end
        end
        card.top:SetText(T("TL_COUNT",#ev))
        card.first:SetText(#ev>0 and stamp("%d.%m. %H:%M",t0) or "")
        card.last:SetText(#ev>0 and stamp("%d.%m. %H:%M",t1) or "")
        card.caption:SetText(#ev==0 and caption(r.status,T("C_EMPTY_LIST")) or caption(r.status=="ok" and "" or r.status,defCaption(r.def)))
        return
    end
    local rows,max=r.rows,0
    for _,row in ipairs(rows) do if type(row.value)=="number" and math.abs(row.value)>max then max=math.abs(row.value) end end
    local function keyText(row) return labelText(row.key) end
    if card.kind=="line" then
        local n=math.min(#rows,POINTS)
        local lo,hi=0,0
        for i=1,n do local v=rows[i].value; if type(v)=="number" then lo=math.min(lo,v); hi=math.max(hi,v) end end
        local range=hi-lo
        if range<=0 then range=1 end
        local pts={}
        for i=1,n do
            local v=type(rows[i].value)=="number" and rows[i].value or 0
            pts[i]={x=n>1 and (i-1)*cw/(n-1) or cw/2,y=(v-lo)/range*chh}
        end
        for i,m in ipairs(card.marks) do
            local pt=pts[i]
            if pt then
                m:ClearAllPoints(); m:SetSize(9,9)
                m:SetPoint("CENTER",card.box.chart,"BOTTOMLEFT",pt.x,pt.y)
                m.dot:ClearAllPoints(); m.dot:SetSize(4,4); m.dot:SetPoint("CENTER")
                m.key,m.label,m.rawKey=keyText(rows[i]),format(r.unit,rows[i].value),selectable and rows[i].key or nil
                m:Show()
            else m.key=nil; m:Hide() end
        end
        for i,l in ipairs(card.segs) do
            local a,b=pts[i],pts[i+1]
            if a and b then
                l:SetStartPoint("BOTTOMLEFT",card.box.chart,a.x,a.y)
                l:SetEndPoint("BOTTOMLEFT",card.box.chart,b.x,b.y)
                l:Show()
            else l:Hide() end
        end
        card.top:SetText(n>0 and format(r.unit,hi) or "")
        card.first:SetText(rows[1] and keyText(rows[1]) or "")
        card.last:SetText(n>1 and keyText(rows[n]) or "")
        card.caption:SetText(#rows==0 and caption(r.status,T("C_EMPTY_LIST")) or caption(r.status=="ok" and "" or r.status,defCaption(r.def)))
        return
    end
    if card.kind=="table" then
        local total=0
        for _,row in ipairs(rows) do if type(row.value)=="number" then total=total+math.abs(row.value) end end
        local pitch=16
        local fit=math.max(0,math.floor(chh/pitch)-1)
        local function place(o,parent,y)
            o.key:ClearAllPoints(); o.key:SetPoint("TOPLEFT",parent,"TOPLEFT",0,y); o.key:SetWidth(math.max(10,cw*0.46))
            o.value:ClearAllPoints(); o.value:SetPoint("TOPRIGHT",parent,"TOPLEFT",cw*0.70,y)
            o.n:ClearAllPoints(); o.n:SetPoint("TOPRIGHT",parent,"TOPLEFT",cw*0.85,y)
            o.share:ClearAllPoints(); o.share:SetPoint("TOPRIGHT",parent,"TOPLEFT",cw,y)
        end
        place(card.head,card.box.chart,0)
        for n,row in ipairs(card.trows) do
            local data=n<=fit and rows[n] or nil
            if data then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT",card.box.chart,"TOPLEFT",0,-n*pitch)
                row:SetSize(cw,pitch)
                place(row,row,0)
                row.key:SetText(keyText(data))
                row.key:SetTextColor(ns.Theme.Color(isSelected(data.key) and "accent" or "text"))
                row.value:SetText(format(r.unit,data.value))
                row.n:SetText(data.n and tostring(data.n) or "")
                row.share:SetText(total>0 and type(data.value)=="number" and string.format("%d %%",math.floor(math.abs(data.value)/total*100+0.5)) or "")
                row.rawKey=selectable and data.key or nil
                row:Show()
            else row.rawKey=nil; row:Hide() end
        end
        card.caption:SetText(#rows==0 and caption(r.status,T("C_EMPTY_LIST")) or caption(r.status=="ok" and "" or r.status,defCaption(r.def)))
        return
    end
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
                col.rawKey=selectable and row.key or nil
                col.fill:SetColorTexture(ns.Theme.Color(isSelected(row.key) and "text" or "accent"))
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
        line.name:SetTextColor(ns.Theme.Color(row and isSelected(row.key) and "accent" or "text"))
        line.value:SetText(row and format(r.unit,row.value) or "")
        line.hit:ClearAllPoints()
        line.hit:SetPoint("TOPLEFT",card.box.chart,"TOPLEFT",0,-(n-1)*pitch)
        line.hit:SetSize(cw,pitch)
        line.hit.key=row and selectable and row.key or nil
    end
    local status=r.status
    card.caption:SetText(#rows==0 and caption(status,T("C_EMPTY_LIST")) or caption(status=="ok" and "" or status,defCaption(r.def)))
end

function S.DrawCardForSize(card,w,h,ws)
    S.AdaptCard(card,w,h)
    fillCard(card,ws)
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
    -- M5: workspace filters and the linked selection as removable chips, "+ Filter" opens the dialog
    view.filterAdd=Theme.CreateButton(main,T("FILTER_ADD"),74,22,"default",function() S.OpenFilter(nil) end)
    view.filterAdd:SetPoint("LEFT",view.pill,"RIGHT",10,0)
    view.chips={}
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
    S.DrawFilterChips(view,ws)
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

-- M5 filters ----------------------------------------------------------------------------------------
local OP_TEXT={eq="=",ne="≠",lt="<",le="≤",gt=">",ge="≥",contains="~"}
local function filterText(c) return tostring(c[1]).." "..(OP_TEXT[c[2]] or c[2]).." "..tostring(c[3]) end
-- Linked selection: a click on a row, column or point of a card with a field group filters every card
-- of the workspace on that key; a second click on the same key clears it.
function S.SelectKey(card,key)
    local def=rawget(card,"def")
    if rawget(card,"projection") or not def or type(def.query)~="table" or not def.query.group or SELECT_SKIP[def.query.group] or key==nil then return end
    local ws=workspaceSettings()
    local field=def.query.group
    local sel=ws.select
    if type(sel)=="table" and sel.field==field and sel.value==key then ws.select=nil
    else ws.select={field=field,value=key} end
    refreshWorkspace()
    return ws.select
end
function S.DrawFilterChips(view,ws)
    local chips=rawget(view,"chips")
    if not chips then return end
    local list={}
    for i,c in ipairs(type(ws.where)=="table" and ws.where or {}) do
        list[#list+1]={filterText(c).."  ×",function() table.remove(ws.where,i); if #ws.where==0 then ws.where=nil end; refreshWorkspace() end}
    end
    if type(ws.select)=="table" then
        list[#list+1]={T("FILTER_SEL")..": "..filterText({ws.select.field,"eq",ws.select.value}).."  ×",function() ws.select=nil; refreshWorkspace() end}
    end
    local anchor=view.filterAdd
    for i=1,math.max(#list,#chips) do
        local e=list[i]
        local chip=chips[i]
        if e and i<=6 then
            if not chip then
                chip=S.Chip(view.main,"",function(self) if self.action then self.action() end end,150)
                chips[i]=chip
            end
            chip.action=e[2]
            chip:SetLabel(e[1])
            chip:SetActive(true)
            chip:ClearAllPoints(); chip:SetPoint("LEFT",anchor,"RIGHT",6,0)
            chip:Show()
            anchor=chip
        elseif chip then chip.action=nil; chip:Hide() end
    end
end
local function fieldsFor(def)
    local Provider=ns.NexusProvider
    local out,kinds={},{}
    local function add(src)
        for name,f in pairs(Provider.sources[src] and Provider.sources[src].fields or {}) do
            if name~="actor" and name~="session" and not kinds[name] then kinds[name]=f[1]; out[#out+1]=name end
        end
    end
    if def then add(ns.NexusSpec.sourceOf(def)) else for id in pairs(Provider.sources) do add(id) end end
    table.sort(out)
    return out,kinds
end
local FILTER_DIALOG_OPS={"eq","ne","contains","lt","gt"}
local function tContainsValue(list,v) for _,x in ipairs(list) do if x==v then return true end end return false end
-- Filter dialog: card=nil edits the workspace filters (ws.where), else the card's own filter (item.where).
function S.OpenFilter(card)
    local Theme,C=ns.Theme,ns.NexusChrome
    local d=S.filterDialog
    if not d then
        d=dialog(T("FILTER_WS_TITLE"),470,300)
        d.hint=C.text(d,"small","muted"); d.hint:SetPoint("TOPLEFT",14,-34); d.hint:SetPoint("RIGHT",-14,0); d.hint:SetJustifyH("LEFT")
        d.field=C.dropdown(d,140,function(self)
            local entries={}
            for _,name in ipairs((fieldsFor(rawget(d,"def")))) do entries[#entries+1]={name,function() d.fieldName=name; d.field:SetLabel(name) end} end
            S.BoardPopup(self,entries)
        end)
        d.field:SetPoint("TOPLEFT",14,-62)
        d.op=C.dropdown(d,60,function(self)
            local entries={}
            for _,op in ipairs(FILTER_DIALOG_OPS) do entries[#entries+1]={OP_TEXT[op],function() d.opName=op; d.op:SetLabel(OP_TEXT[op]) end} end
            S.BoardPopup(self,entries)
        end)
        d.op:SetPoint("LEFT",d.field,"RIGHT",6,0)
        d.value=CreateFrame("EditBox",nil,d,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(d.value,"dark","border")
        d.value:SetSize(130,24); d.value:SetPoint("LEFT",d.op,"RIGHT",6,0)
        d.value:SetFontObject("GameFontHighlightSmall"); d.value:SetTextInsets(6,6,0,0)
        d.value:SetAutoFocus(false); d.value:SetMaxLetters(60)
        d.value:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        d.value:SetScript("OnEnterPressed",function(self) self:ClearFocus(); d.apply:Click() end)
        d.apply=Theme.CreateButton(d,T("FILTER_APPLY"),90,23,"primary",function() S.AddFilter(rawget(d,"fieldName"),rawget(d,"opName"),d.value:GetText()) end)
        d.apply:SetPoint("LEFT",d.value,"RIGHT",6,0)
        d.message=C.text(d,"small","accent"); d.message:SetPoint("TOPLEFT",14,-94); d.message:SetPoint("RIGHT",-14,0); d.message:SetJustifyH("LEFT")
        d.rows={}
        for i=1,8 do
            local b=Theme.CreateButton(d,"",440,20,"default",function(self) if self.index then S.RemoveFilter(self.index) end end)
            b:SetPoint("TOPLEFT",14,-112-(i-1)*22)
            b:Hide()
            d.rows[i]=b
        end
        d.none=C.text(d,"small","muted"); d.none:SetPoint("TOPLEFT",14,-116); d.none:SetText(T("FILTER_NONE"))
        d.clear=Theme.CreateButton(d,T("FILTER_CLEAR"),120,23,"default",function() S.RemoveFilter("all") end)
        d.clear:SetPoint("BOTTOMRIGHT",-14,12)
        S.filterDialog=d
    end
    d.card=card
    d.def=card and rawget(card,"def") or nil
    d.titleText:SetText(T(card and "FILTER_CARD_TITLE" or "FILTER_WS_TITLE"))
    d.hint:SetText(T(card and "FILTER_CARD_HINT" or "FILTER_HINT"))
    local fields=fieldsFor(rawget(d,"def"))
    if not tContainsValue(fields,rawget(d,"fieldName")) then d.fieldName=fields[1] end
    d.opName=rawget(d,"opName") or "eq"
    d.field:SetLabel(rawget(d,"fieldName") or "–"); d.op:SetLabel(OP_TEXT[d.opName])
    d.message:SetText("")
    S.DrawFilterDialog()
    S.ShowWindowChild(d)
    return d
end

local function filterTarget()
    local d=S.filterDialog
    local card=d and rawget(d,"card")
    local ws=workspaceSettings()
    if card then
        local item=rawget(card,"item")
        return item and (type(item.where)=="table" and item.where or {}),ws,card
    end
    return type(ws.where)=="table" and ws.where or {},ws,nil
end
local function storeFilter(list,ws,card)
    if card then
        if not ns.NexusSpec.setItem(ws,card.index,{where=list}) then return false end
    else ws.where=#list>0 and list or nil end
    refreshWorkspace()
    S.DrawFilterDialog()
    return true
end
function S.DrawFilterDialog()
    local d=S.filterDialog
    if not d then return end
    local list=filterTarget() or {}
    for i,b in ipairs(d.rows) do
        local c=list[i]
        if c then b.index=i; b:SetLabel("×  "..filterText(c)); b:Show() else b.index=nil; b:Hide() end
    end
    if #list==0 then d.none:Show() else d.none:Hide() end
end
-- Adds one condition; the value is converted to the field's type. Returns true or nil, message.
function S.AddFilter(field,op,raw)
    local d=S.filterDialog
    local _,kinds=fieldsFor(d and rawget(d,"def"))
    local kind=kinds[field]
    raw=type(raw)=="string" and raw:gsub("^%s+",""):gsub("%s+$","") or ""
    local value=raw
    if kind=="int" or kind=="number" then value=tonumber(raw) end
    if not kind or not FILTER_DIALOG_OPS[1] or value==nil or raw=="" or raw:find("%c") or raw:find("|",1,true) or (op=="contains" and kind~="text") then
        if d then d.message:SetText(T("CREATE_FILTER_BAD")) end
        return nil
    end
    local list,ws,card=filterTarget()
    if not list or #list>=8 then return nil end
    local copy=ns.NexusSpec.copy(list)
    copy[#copy+1]={field,op or "eq",value}
    if not storeFilter(copy,ws,card) then if d then d.message:SetText(T("CREATE_FILTER_BAD")) end return nil end
    if d then d.value:SetText(""); d.message:SetText("") end
    return true
end
function S.RemoveFilter(index)
    local list,ws,card=filterTarget()
    if not list then return end
    local copy={}
    if index~="all" then for i,c in ipairs(list) do if i~=index then copy[#copy+1]=c end end end
    storeFilter(copy,ws,card)
end

S.Dialog=dialog

-- Context menu of a card ---------------------------------------------------------------------------------
local MENU={{"MENU_EDIT",function(c) S.OpenBuilder(c.index) end},
    {"PARTS_EDIT",function(c) S.EditParts(c) end},
    {"MENU_EXPORT",function(c) S.ExportItem(c.index) end},
    {"MENU_SHARE",function(c) S.ShareItem(c.index) end},
    {"CREATE_CARD_MENU",function(c) S.SaveCardComponent(c) end},
    {"MENU_FILTER",function(c) S.OpenFilter(c) end},
    {"HUD_ADD",function(c) S.AddHUDCard(c.item,workspaceSettings(),c:GetWidth(),c:GetHeight()) end},
    {"MENU_REMOVE",function(c) ns.NexusSpec.removeItem(workspaceSettings(),c.index); refreshWorkspace() end},
    {"ROUTE_MENU",function(c) S.OpenRouteDialog(c) end},
    {"LAYER_MENU",function(c) S.OpenMapEditor(c) end}}
function S.OpenItemMenu(card)
    S.CloseWindowChildren()
    local Theme=ns.Theme
    local menu=S.itemMenu
    if not menu then
        menu=CreateFrame("Frame",nil,S.frame or UIParent,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(menu,"panel","accent")
        menu:SetFrameStrata("FULLSCREEN_DIALOG"); menu:SetClampedToScreen(true); menu:EnableMouse(true); menu:SetSize(180,8+#MENU*26)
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
    local mapCard=card.kind=="map" and type(rawget(card,"def"))=="table"
    local canRoute=mapCard and card.def.query~=nil
    menu.buttons.ROUTE_MENU:SetShown(canRoute)
    menu.buttons.LAYER_MENU:SetShown(mapCard)
    local base=#MENU-2
    local layer=menu.buttons.LAYER_MENU
    layer:ClearAllPoints()
    layer:SetPoint("TOPLEFT",8,-4-(base+(canRoute and 1 or 0))*26)
    menu:SetHeight(8+(base+(canRoute and 1 or 0)+(mapCard and 1 or 0))*26)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT",card,"TOPLEFT",20,-20)
    S.ShowPopup(menu)
    return menu
end

local function routeTime(text,default)
    if text=="" then return default end
    local stamp,format=time or os.time,date or os.date
    local y,m,d,h,mi,s=text:match("^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d):(%d%d)$")
    if not y or tonumber(y)<1970 or tonumber(y)>2099 then return nil end
    local ok,at=pcall(stamp,{year=tonumber(y),month=tonumber(m),day=tonumber(d),hour=tonumber(h),
        min=tonumber(mi),sec=tonumber(s)})
    if ok and at and at>=0 and format("%Y-%m-%d %H:%M:%S",at)==text then return at end
end

function S.OpenRouteDialog(card)
    local Spec,Q,Theme=ns.NexusSpec,ns.NexusQuery,ns.Theme
    local d=rawget(S,"routeDialog")
    if not d then
        d=dialog(T("ROUTE_TITLE"),455,242)
        local function row(key,y)
            local label=Theme.CreateText(d,"GameFontHighlightSmall","muted")
            label:SetPoint("TOPLEFT",14,y); label:SetText(T(key))
            local field=CreateFrame("EditBox",nil,d,Theme.BACKDROP_TEMPLATE)
            Theme.ApplyBackdrop(field,"dark","border")
            field:SetPoint("TOPLEFT",14,y-17); field:SetSize(220,24)
            field:SetFontObject("GameFontHighlightSmall")
            field:SetTextInsets(8,8,0,0); field:SetAutoFocus(false); field:SetMaxLetters(19)
            field:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
            return field
        end
        d.from,d.to=row("ROUTE_FROM",-41),row("ROUTE_TO",-87)
        d.note=Theme.CreateText(d,"GameFontHighlightSmall","muted")
        d.note:SetPoint("TOPLEFT",14,-136); d.note:SetPoint("RIGHT",-14,0)
        d.note:SetJustifyH("LEFT"); d.note:SetText(T("ROUTE_NOTE"))
        d.status=Theme.CreateText(d,"GameFontHighlightSmall","accent")
        d.status:SetPoint("TOPLEFT",14,-173); d.status:SetPoint("RIGHT",-14,0)
        d.status:SetJustifyH("LEFT")

        local function capture()
            local at=(time or os.time)()
            local from,to=routeTime(d.from:GetText(),0),routeTime(d.to:GetText(),at)
            if not (from and to and from<=to and to<=at) then d.status:SetText(T("ROUTE_TIME")); return end
            if d.single and d.actor==nil then d.status:SetText(T("ROUTE_SCOPE")); return end
            local route,why=ns.NexusRoute.capture({from=from,to=to},d.actor)
            if not route then d.status:SetText(T("ROUTE_"..why)); return end
            return assert(Spec.validate({dossier=Spec.FORMAT2,id="recorded-route",title=T("ROUTE_NAME"),
                view="map",route=route}))
        end
        d.export=Theme.CreateButton(d,T("ROUTE_EXPORT"),175,24,"default",function()
            local def=capture()
            if def and ns.UI.ExportFrame and ns.UI.ExportFrame.ShowText then
                d:Hide()
                ns.UI.ExportFrame:ShowText(Spec.encode(def),T("ROUTE_TITLE"))
            end
        end)
        d.export:SetPoint("BOTTOMLEFT",14,12)
        local place=Theme.CreateButton(d,T("ROUTE_PLACE"),196,24,"default",function()
            local ws=workspaceSettings()
            if #Spec.items(ws)>=Spec.MAX_ITEMS then d.status:SetText(T("ROUTE_FULL")); return end
            local def=capture()
            if not def then return end
            local id,err=Spec.store(def,"own")
            if not id then d.status:SetText(S.errorText(err[1])); return end
            if Spec.addItem(ws,id) then d:Hide(); refreshWorkspace() end
        end)
        place:SetPoint("BOTTOMRIGHT",-14,12)
        S.routeDialog=d
    end
    local ws,item,def=workspaceSettings(),card.item,card.def
    local range=item.range and Spec.ITEM_RANGES[item.range] or def.range or rangeOf(ws)
    local from,to=Q.resolveRange(def.query.range,range)
    local fmt=date or os.date
    d.from:SetText(from>0 and fmt("%Y-%m-%d %H:%M:%S",from) or "")
    d.to:SetText(fmt("%Y-%m-%d %H:%M:%S",to))
    d.single=(item.scope or def.scope or ws.scope)=="character"
    d.actor=d.single and ns.ReloadedJournal and ns.ReloadedJournal.actor or nil
    d.status:SetText("")
    S.ShowWindowChild(d)
    return d
end

-- Export of one item (the definition, with the instance title and period) --------------------------------
function S.ExportItem(index)
    local Spec=ns.NexusSpec
    local item=Spec.items(workspaceSettings())[index]
    local def=item and Spec.get(item.ref)
    if not def then return nil end
    local out=Spec.exportItem(def,item,lang())
    local text=Spec.encode(out,true)
    if ns.UI.ExportFrame and ns.UI.ExportFrame.ShowText then
        S.CloseWindowChildren()
        ns.UI.ExportFrame:ShowText(text,T("EXPORT_TITLE"))
    end
    return text
end

-- The active workspace's components as one package (definitions only, no recorded data).
-- Returns the package text and the workspace name, or nil when there is nothing to export.
function S.WorkspacePackageText(ws,pretty)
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
    local name=S.workspaceName(ws,index)
    return Spec.encodePackage(name,defs,pretty),name
end
function S.ExportWorkspace(ws)
    local text=S.WorkspacePackageText(ws,true)
    if not text then return nil end
    if ns.UI.ExportFrame and ns.UI.ExportFrame.ShowText then
        S.CloseWindowChildren()
        ns.UI.ExportFrame:ShowText(text,T("EXPORT_PACKAGE_TITLE"))
    end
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
    S.ShowWindowChild(b)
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

-- The builder uses the same validated definitions and card renderer as the workspace.
local AGGREGATIONS={"count","sum","avg","min","max","distinct"}
local OPERATORS={{"add","+"},{"sub","−"},{"mul","×"},{"div","÷"}}
local FILTER_OPS={{"eq","="},{"ne","≠"},{"lt","<"},{"le","≤"},{"gt",">"},{"ge","≥"},{"contains","enthält / contains"}}
local TIME_GROUPS={"day","hour","weekday","session"}
local function sortedKeys(values)
    local keys={}
    for key in pairs(values) do keys[#keys+1]=key end
    table.sort(keys)
    return keys
end
local function operand(source)
    return {source=source or "kills",agg=source=="activity" and "sum" or "count",filters={},op="add"}
end
local function draftQuery(term,group)
    local query={source=term.source,measure={agg=term.agg,field=term.field}}
    if #term.filters>0 then query.where=ns.NexusSpec.copy(term.filters) end
    if group then
        query.group,query.limit=group,24
        query.sort=(group=="day" or group=="hour" or group=="weekday" or group=="session") and "key" or "value"
    end
    return query
end
local function draftFormula(terms)
    local formula={query=draftQuery(terms[1])}
    for i=2,#terms do
        formula={op=terms[i].op,args={formula,{query=draftQuery(terms[i])}}}
    end
    return formula
end
local function componentDefinition(b, preview)
    local Spec,P=ns.NexusSpec,ns.NexusParts
    local out
    if b.advanced then
        out={view=b.view}
        if b.view=="metric" then out.formula=draftFormula(b.terms)
        else out.query=draftQuery(b.terms[1],b.group) end
    elseif b.template then
        out=Spec.export(b.template,lang())
    else
        return nil,{{code="view"}}
    end
    local title=b.name:GetText()
    if preview and title=="" then title=b.template and Spec.titleOf(b.template,nil,lang()) or T(VIEW_NAMES[b.view]) end
    out.id,out.title,out.dossier="own-component",title,Spec.FORMAT2
    out.shape= P.shapeOf(b.item)
    out.range,out.scope=Spec.copy(Spec.ITEM_RANGES[b.range]),b.scope or nil
    local values={}
    if b.advanced and b.view~="metric" and #b.terms>1 then
        values[1]={formula=draftFormula(b.terms)}
    end
    for _,def in ipairs(b.values) do
        values[#values+1]={formula=Spec.copy(def.formula),unit=def.unit}
    end
    local kind=ns.NexusSpec.cardKind({view=b.view})
    if #values>0 then
        out.parts={values={}}
        for id,r in pairs(P.defaults(kind,290,154)) do
            local e=P.toMille(r.x,r.y,r.w,r.h,290,214)
            e.align=r.align
            out.parts[id]=e
        end
        for i,v in ipairs(values) do
            local x,y=(i-1)%3,math.floor((i-1)/3)
            v.x,v.y,v.w,v.h,v.align=25+x*320,740+y*125,310,120,"CENTER"
            out.parts.values[i]=v
        end
    end
    local clean,errors=Spec.validate(out)
    if not clean then return nil,errors end
    return Spec.validate(Spec.exportItem(clean,b.item,lang()))
end

function S.OpenComponentBuilder()
    local Spec,Theme,C=ns.NexusSpec,ns.Theme,ns.NexusChrome
    local Provider,Q=ns.NexusProvider,ns.NexusQuery
    local b=S.componentBuilder
    if not b then
        b=dialog(T("LIB_CREATE"),750,440)
        local function label(parent,key,x,y)
            local f=C.text(parent,"small","muted")
            f:SetPoint("TOPLEFT",x,y); f:SetText(T(key))
            return f
        end
        local function input(parent,x,y,w,limit)
            local edit=CreateFrame("EditBox",nil,parent,Theme.BACKDROP_TEMPLATE)
            Theme.ApplyBackdrop(edit,"dark","border")
            edit:SetPoint("TOPLEFT",x,y); edit:SetSize(w,24)
            edit:SetFontObject("GameFontHighlightSmall")
            edit:SetTextInsets(8,8,0,0); edit:SetAutoFocus(false); edit:SetMaxLetters(limit)
            edit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
            edit:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
            return edit
        end
        local function dropdown(parent,x,y,w,choices)
            local button=C.dropdown(parent,w,function(self) S.BoardPopup(self,choices(self)) end)
            button:SetPoint("TOPLEFT",x,y)
            return button
        end
        local function button(parent,key,x,y,w,action)
            local frame=Theme.CreateButton(parent,T(key),w,23,"default",action)
            frame:SetPoint("TOPLEFT",x,y)
            return frame
        end
        local function term() return b.terms[b.termIndex] end
        local function sourceName(source)
            return Provider.sources[source].label[lang()=="de" and 1 or 2]
        end
        local function filterLabel(filter)
            return filter[1].." "..filter[2].." "..tostring(filter[3])
        end
        local function changeMode(id)
            if id=="import" then S.OpenImport(); return end
            b.advanced=id=="advanced"
            b:update()
        end
        b.tabs=C.seg(b,{{"simple",T("CREATE_SIMPLE")},{"advanced",T("CREATE_ADVANCED")},{"import",T("CREATE_IMPORT")}},changeMode)
        b.tabs:SetPoint("TOPLEFT",14,-39)
        label(b,"B_NAME",14,-73)
        b.name=input(b,14,-88,402,Spec.MAX_TITLE)
        b.name:SetScript("OnTextChanged",function() if rawget(b,"ready") then b:drawPreview() end end)
        b.kind=dropdown(b,14,-122,104,function()
            local entries={}
            for _,kind in ipairs({"metric","list","bar","line","table","timeline"}) do
                entries[#entries+1]={T(VIEW_NAMES[kind]),function()
                    if b.view~=kind then
                        b.view,b.template=kind,false
                        b.item.parts=nil
                    end
                    b:update()
                end}
            end
            return entries
        end)
        b.period=dropdown(b,124,-122,142,function()
            local entries={}
            for _,range in ipairs(BUILDER_RANGES) do
                entries[#entries+1]={T(range[2]),function() b.range=range[1]; b:update() end}
            end
            return entries
        end)
        b.characters=dropdown(b,272,-122,144,function()
            local entries={}
            for _,scope in ipairs(BUILDER_SCOPES) do
                entries[#entries+1]={T(scope[2]),function() b.scope=scope[1]; b:update() end}
            end
            return entries
        end)

        local simple=CreateFrame("Frame",nil,b)
        simple:SetPoint("TOPLEFT",14,-159); simple:SetSize(402,215)
        b.simple=simple
        local function chooseTemplate(kind)
            local entries={}
            for _,def in ipairs(Spec.BUILTIN) do
                local eligible=kind=="value" and def.view=="metric" or kind~="value" and def.view==b.view
                if eligible then
                    local name=Spec.titleOf(def,nil,lang())
                    entries[#entries+1]={name,function()
                        if kind=="value" then
                            if #b.values<ns.NexusParts.MAX_VALUES-1 then b.values[#b.values+1]=def end
                        else
                            b.template=def
                            if b.name:GetText()=="" then b.name:SetText(name) end
                        end
                        b:update()
                    end}
                end
            end
            return entries
        end
        label(simple,"CREATE_TEMPLATE",0,0)
        b.source=dropdown(simple,0,-16,260,function() return chooseTemplate("base") end)
        label(simple,"CREATE_VALUES",0,-60)
        b.addValue=button(simple,"CREATE_ADD_VALUE",0,-78,105,function(self) S.BoardPopup(self,chooseTemplate("value")) end)
        button(simple,"CREATE_CLEAR",111,-78,85,function()
            b.values={}
            if b.item.parts then b.item.parts.values={} end
            b:update()
        end)
        b.valueText=C.text(simple,"small","text")
        b.valueText:SetPoint("TOPLEFT",0,-112); b.valueText:SetPoint("RIGHT",0,0)
        b.valueText:SetJustifyH("LEFT")
        button(simple,"CREATE_ADVANCED",0,-158,116,function() changeMode("advanced") end)

        local advanced=CreateFrame("Frame",nil,b)
        advanced:SetPoint("TOPLEFT",14,-157); advanced:SetSize(402,224)
        b.advancedPanel=advanced
        b.term=dropdown(advanced,0,0,124,function()
            local entries={}
            for i,v in ipairs(b.terms) do
                entries[#entries+1]={T("CREATE_TERM",i).." · "..sourceName(v.source),function()
                    b.termIndex=i; b:update()
                end}
            end
            return entries
        end)
        b.addTerm=button(advanced,"CREATE_TERMS_ADD",130,0,104,function()
            if #b.terms>=8 then return end
            b.terms[#b.terms+1]=operand()
            b.termIndex=#b.terms
            b:update()
        end)
        b.removeTerm=button(advanced,"CREATE_REMOVE",240,0,82,function()
            if b.termIndex<=1 then return end
            table.remove(b.terms,b.termIndex)
            b.termIndex=math.min(b.termIndex,#b.terms)
            b:update()
        end)
        b.operation=dropdown(advanced,328,0,74,function()
            local entries={}
            for _,op in ipairs(OPERATORS) do
                entries[#entries+1]={op[2],function() term().op=op[1]; b:update() end}
            end
            return entries
        end)
        label(advanced,"CREATE_SOURCE",0,-30)
        b.dataSource=dropdown(advanced,0,-45,100,function()
            local entries={}
            for _,source in ipairs(sortedKeys(Provider.sources)) do
                entries[#entries+1]={sourceName(source),function()
                    local op=term().op
                    b.terms[b.termIndex]=operand(source)
                    term().op=op
                    if b.termIndex==1 then b.group="day" end
                    b.filterField=nil
                    b:update()
                end}
            end
            return entries
        end)
        label(advanced,"CREATE_AGG",105,-30)
        b.agg=dropdown(advanced,105,-45,82,function()
            local entries,t={},term()
            for _,agg in ipairs(AGGREGATIONS) do
                local query={source=t.source,measure={agg=agg}}
                local possible=Q.checkQuery(query)
                if not possible then
                    for _,field in ipairs(sortedKeys(Provider.sources[t.source].fields)) do
                        query.measure.field=field
                        if Q.checkQuery(query) then possible=true; break end
                    end
                end
                if possible then
                    entries[#entries+1]={agg,function()
                        t.agg,t.field=agg,query.measure.field
                        b:update()
                    end}
                end
            end
            return entries
        end)
        label(advanced,"CREATE_FIELD",192,-30)
        b.measureField=dropdown(advanced,192,-45,105,function()
            local entries,t={},term()
            for _,field in ipairs(sortedKeys(Provider.sources[t.source].fields)) do
                if Q.checkQuery({source=t.source,measure={agg=t.agg,field=field}}) then
                    entries[#entries+1]={field,function() t.field=field; b:update() end}
                end
            end
            return entries
        end)
        label(advanced,"CREATE_GROUP",302,-30)
        b.groupPick=dropdown(advanced,302,-45,100,function()
            local entries={}
            local available=sortedKeys(Provider.sources[b.terms[1].source].fields)
            for _,key in ipairs(TIME_GROUPS) do available[#available+1]=key end
            for _,key in ipairs(available) do
                if Q.checkQuery(draftQuery(b.terms[1],key)) then
                    entries[#entries+1]={key,function() b.group=key; b:update() end}
                end
            end
            return entries
        end)
        label(advanced,"CREATE_FILTER",0,-80)
        b.filterFieldPick=dropdown(advanced,0,-96,120,function()
            local entries={}
            for _,key in ipairs(sortedKeys(Provider.sources[term().source].fields)) do
                entries[#entries+1]={key,function() b.filterField=key; b:update() end}
            end
            return entries
        end)
        b.filterOpPick=dropdown(advanced,126,-96,74,function()
            local entries={}
            for _,op in ipairs(FILTER_OPS) do
                entries[#entries+1]={op[2],function() b.filterOp=op[1]; b.filterOpPick:SetLabel(op[2]) end}
            end
            return entries
        end)
        b.filterValue=input(advanced,206,-96,122,80)
        b.addFilter=button(advanced,"CREATE_FILTER_ADD",334,-96,68,function()
            local t=term()
            local field=Provider.sources[t.source].fields[b.filterField]
            if not field or #t.filters>=16 then return end
            local raw=b.filterValue:GetText()
            local value=raw
            if field[1]=="int" or field[1]=="number" then value=tonumber(raw)
            elseif field[1]=="bool" then
                if raw=="true" then value=true elseif raw=="false" then value=false else value=nil end
            end
            if value==nil or raw=="" or raw:find("%c") or raw:find("|",1,true) then
                b.message:SetText(T("CREATE_FILTER_BAD")); return
            end
            t.filters[#t.filters+1]={b.filterField,b.filterOp,value}
            b.filterValue:SetText("")
            b:update()
        end)
        b.removeFilter=dropdown(advanced,0,-131,402,function()
            local entries={}
            for i,filter in ipairs(term().filters) do
                entries[#entries+1]={T("CREATE_REMOVE").." · "..filterLabel(filter),function()
                    table.remove(term().filters,i); b:update()
                end}
            end
            return entries
        end)

        label(b,"CREATE_PREVIEW",433,-73)
        local surface=Theme.CreatePanel(b,"dark","border")
        surface:SetPoint("TOPLEFT",433,-91); surface:SetSize(303,234)
        b.previewCards={}
        b.context={content=surface,noPartBar=true,editing=true,redraw=function() b:drawPreview() end}
        button(b,"PARTS_TEXT",433,-335,70,function() S.AddPartLabel(b.context.partCard) end)
        button(b,"PARTS_ARROW",506,-335,71,function()
            local card=b.context.partCard
            if not card then return end
            if ns.NexusParts.addArrow(card.item,card.kind,card.anchor.w,card.anchor.h,card.def) then b:drawPreview() end
        end)
        button(b,"PARTS_ELEMENTS",580,-335,77,function(self) S.OpenPartElements(b.context.partCard,self) end)
        button(b,"PARTS_SHAPE",660,-335,75,function(self) S.OpenPartShapes(b.context.partCard,self) end)
        b.message=C.text(b,"small","muted")
        b.message:SetPoint("BOTTOMLEFT",14,47); b.message:SetPoint("RIGHT",-14,0); b.message:SetJustifyH("LEFT")
        function b:drawPreview()
            local def,errors=componentDefinition(self,true)
            local previous=self.context.partCard
            local shown=def
            if not shown then
                shown={id="preview",title=self.name:GetText(),view=self.view}
                self.message:SetText(self.name:GetText()=="" and T("B_NAME") or S.errorText(errors[1]))
            else
                self.message:SetText("")
            end
            local kind=ns.NexusSpec.cardKind(shown)
            local card=self.previewCards[kind]
            if not card then
                card=newCard(surface,kind)
                card.anchor={x=6,y=8,w=290,h=214}
                card:SetPoint("TOPLEFT",surface,"TOPLEFT",6,-8)
                card:SetSize(290,214)
                card.onPartChanged=function() self:drawPreview() end
                card:SetScript("OnMouseUp",nil)
                self.previewCards[kind]=card
            end
            if previous and previous~=card then
                previous:Hide()
            end
            self.context.partCard=card
            card.item,card.def=self.item,shown
            card.title:SetText(shown.title)
            card.meta:SetText(T(VIEW_NAMES[self.view]))
            S.AdaptCard(card,290,214)
            if def then fillCard(card,workspaceSettings())
            elseif card.kind=="metric" then card.value:SetText("–") end
            S.LayoutPartEditor(self.context,card)
            card:Show()
        end
        function b:update()
            self.tabs:SetValue(self.advanced and "advanced" or "simple")
            if self.advanced then self.advancedPanel:Show(); self.simple:Hide()
            else self.advancedPanel:Hide(); self.simple:Show() end
            self.kind:SetLabel(T(VIEW_NAMES[self.view]))
            self.source:SetLabel(self.template and Spec.titleOf(self.template,nil,lang()) or T("CREATE_TEMPLATE"))
            for _,v in ipairs(BUILDER_RANGES) do if v[1]==self.range then self.period:SetLabel(T(v[2])) end end
            for _,v in ipairs(BUILDER_SCOPES) do if v[1]==self.scope then self.characters:SetLabel(T(v[2])) end end
            local names={}
            for i,def in ipairs(self.values) do names[i]=Spec.titleOf(def,nil,lang()) end
            self.valueText:SetText(table.concat(names," · "))
            self.addValue:SetEnabled(#names<ns.NexusParts.MAX_VALUES-1)
            local active=term()
            self.term:SetLabel(T("CREATE_TERM",self.termIndex))
            self.addTerm:SetEnabled(#self.terms<8)
            self.removeTerm:SetEnabled(self.termIndex>1)
            self.dataSource:SetLabel(sourceName(active.source))
            self.agg:SetLabel(active.agg)
            self.measureField:SetEnabled(active.agg~="count" and active.source~="activity")
            self.measureField:SetLabel(active.field or "–")
            self.groupPick:SetLabel(self.group)
            self.groupPick:SetEnabled(self.view~="metric")
            self.operation:SetEnabled(self.termIndex>1)
            for _,v in ipairs(OPERATORS) do if v[1]==active.op then self.operation:SetLabel(v[2]) end end
            local fields=Provider.sources[active.source].fields
            if not fields[self.filterField] then self.filterField=sortedKeys(fields)[1] end
            self.filterFieldPick:SetLabel(self.filterField or "–")
            self.addFilter:SetEnabled(self.filterField~=nil and #active.filters<16)
            self.removeFilter:SetEnabled(#active.filters>0)
            local summary={}
            for i,filter in ipairs(active.filters) do summary[i]=filterLabel(filter) end
            self.removeFilter:SetLabel(#summary>0 and table.concat(summary," · ") or T("CREATE_FILTER"))
            self:drawPreview()
        end
        local function save(place)
            local out,errors=componentDefinition(b)
            if not out then b.message:SetText(S.errorText(errors[1])); return end
            local id,storeErrors=Spec.store(out,"own")
            if not id then b.message:SetText(S.errorText(storeErrors[1])); return end
            if place then Spec.addItem(workspaceSettings(),id) end
            b:Hide()
            showOwnComponent(id)
        end
        b.saveOnly=Theme.CreateButton(b,T("CREATE_ONLY"),170,24,"default",function() save(false) end)
        b.save=Theme.CreateButton(b,T("CREATE_PLACE"),155,24,"primary",function() save(true) end)
        b.save:SetPoint("BOTTOMRIGHT",-14,12)
        b.saveOnly:SetPoint("RIGHT",b.save,"LEFT",-8,0)
        b:SetScript("OnHide",function() S.CancelBoardDrag(b.context) end)
        local elapsed=0
        b:SetScript("OnUpdate",function(_,dt)
            elapsed=elapsed+dt
            if elapsed>=2 and not rawget(b.context,"drag") then elapsed=0; b:drawPreview() end
        end)
        S.componentBuilder=b
    end
    b.ready=false
    b.item,b.view,b.template,b.values={},"metric",Spec.get("kills"),{}
    b.range,b.scope,b.advanced,b.terms,b.termIndex,b.group=false,false,false,{operand()},1,"day"
    b.filterField,b.filterOp=nil,"eq"
    b.filterOpPick:SetLabel("="); b.filterValue:SetText("")
    b.name:SetText(""); b.message:SetText("")
    b.ready=true
    b:update()
    S.ShowWindowChild(b)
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
            if ns.UI.ExportFrame and ns.UI.ExportFrame.ShowText then
                S.CloseWindowChildren()
                ns.UI.ExportFrame:ShowText(Spec.describe(lang()),T("LIB_SPEC_TITLE"))
            end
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
        elseif def.view=="map" then
            local r=S.evaluateItem({},ws,def)
            preview=T("IMP_ROWS",#r.maps)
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
    S.ShowWindowChild(d)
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
    local view=S.views and S.views.hud
    if view and S.active=="hud" then S.pages.hud.refresh(view) end
end
local function projectionFrame(root,entry)
    local card=root.cards[entry]
    if card then return card end
    local view=entry.def.view
    local kind=ns.NexusSpec.cardKind(entry.def)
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
            card:SetAlpha(math.max(0.2,math.min(1,tonumber(entry.opacity) or 1)))
            if entry.clear then ns.Theme.SetBackdropAlpha(card,"card","border",0)
            else ns.Theme.SetBackgroundColor(card,"card"); ns.Theme.SetBorderColor(card,"border") end
            if entry.hidden then card:Hide() else card:Show() end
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

-- M5c (owner 12.12.2026): the HUD page follows Prototype_v5: one row per display with direct
-- actions (show/hide, lock, locate, options, remove), search, show/hide all and adding from the library.
local function hudTitle(entry) return ns.NexusSpec.titleOf(entry.def,entry.item,lang()) end
local function hudState(entry)
    return T(entry.hidden and "HUD_STATE_HIDDEN" or entry.locked and "HUD_STATE_LOCKED" or "HUD_STATE_FREE")
end
local BARE_HIDE={"title","meta","caption"}
-- "Show value only" hides title, meta line and caption of this display (its own copy of the item).
local function setBare(entry,on)
    local P=ns.NexusParts
    if not (P and entry.def.view=="metric") then entry.bare=nil; return end
    local w,h=tonumber(entry.w) or 150,tonumber(entry.h) or 70
    if on and not entry.bare then
        entry.savedParts=entry.item.parts and ns.NexusSpec.copy(entry.item.parts) or false
        for _,id in ipairs(BARE_HIDE) do P.setHidden(entry.item,"metric",w,h,id,true,entry.def) end
        P.set(entry.item,"metric",w,h,"value",0,0,w,h,entry.def)
        entry.bare=true
    elseif not on and entry.bare then
        entry.item.parts=entry.savedParts or nil
        entry.savedParts,entry.bare=nil,nil
    end
end
local function flashProjection(entry)
    local root=S.hudRoot
    local card=root and root.cards[entry]
    if not card then return end
    local f=rawget(card,"flash")
    if not f then
        f=ns.Theme.CreatePanel(card,"none","accent")
        f:SetPoint("TOPLEFT",-3,3); f:SetPoint("BOTTOMRIGHT",3,-3)
        f:SetFrameLevel((card:GetFrameLevel() or 1)+20)
        card.flash=f
    end
    local left=2
    f:SetAlpha(1); f:Show()
    f:SetScript("OnUpdate",function(self,dt)
        left=left-(dt or 0)
        if left<=0 then self:SetScript("OnUpdate",nil); self:Hide() else self:SetAlpha(math.min(1,left)) end
    end)
end
function S.OpenHUDOptions(entry)
    local Theme,C=ns.Theme,ns.NexusChrome
    local d=S.hudOptions
    if not d then
        d=dialog(T("HUD_OPT_TITLE"),420,300)
        local function field(key,y)
            local l=C.text(d,"small","muted"); l:SetPoint("TOPLEFT",14,y); l:SetText(T(key))
            local e=CreateFrame("EditBox",nil,d,Theme.BACKDROP_TEMPLATE)
            Theme.ApplyBackdrop(e,"dark","border")
            e:SetPoint("TOPLEFT",150,y+5); e:SetSize(90,22)
            e:SetFontObject("GameFontHighlightSmall"); e:SetTextInsets(6,6,0,0)
            e:SetAutoFocus(false); e:SetNumeric(true); e:SetMaxLetters(4)
            e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
            e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
            return e
        end
        d.w=field("HUD_OPT_W",-44)
        d.h=field("HUD_OPT_H",-74)
        d.alphaLabel=C.text(d,"small","muted"); d.alphaLabel:SetPoint("TOPLEFT",14,-106)
        d.alpha=Theme.CreateSlider(d,160,20,100,5,function(_,v) d.alphaValue=v; d.alphaLabel:SetText(T("HUD_OPT_ALPHA",v)) end)
        d.alpha:SetPoint("TOPLEFT",150,-108)
        d.lock=Theme.CreateCheckbox(d,T("HUD_OPT_LOCK")); d.lock:SetPoint("TOPLEFT",14,-136)
        d.clear=Theme.CreateCheckbox(d,T("HUD_OPT_CLEAR")); d.clear:SetPoint("TOPLEFT",14,-160)
        d.bare=Theme.CreateCheckbox(d,T("HUD_OPT_BARE")); d.bare:SetPoint("TOPLEFT",14,-184)
        local info=C.text(d,"small","muted"); info:SetPoint("TOPLEFT",14,-212); info:SetPoint("RIGHT",-14,0)
        info:SetJustifyH("LEFT"); info:SetText(T("HUD_OPT_INFO"))
        d.save=Theme.CreateButton(d,T("HUD_OPT_SAVE"),110,24,"primary",function()
            local e=rawget(d,"entry")
            if not e then return end
            local sw,sh=UIParent:GetWidth() or 1920,UIParent:GetHeight() or 1080
            local bare=d.bare:IsShown() and d.bare:GetChecked() and true or false
            local minW,minH=bare and 24 or 60,bare and 16 or 32
            e.w=math.max(minW,math.min(sw,tonumber(d.w:GetText()) or e.w or 150))
            e.h=math.max(minH,math.min(sh,tonumber(d.h:GetText()) or e.h or 70))
            e.opacity=math.max(0.2,math.min(1,(tonumber(rawget(d,"alphaValue")) or 100)/100))
            e.locked=d.lock:GetChecked() and true or false
            e.clear=d.clear:GetChecked() and true or nil
            setBare(e,false); setBare(e,bare)
            d:Hide()
            S.RefreshHUD()
        end)
        d.save:SetPoint("BOTTOMRIGHT",-14,12)
        d.cancel=Theme.CreateButton(d,T("HUD_OPT_CANCEL"),100,24,"default",function() d:Hide() end)
        d.cancel:SetPoint("RIGHT",d.save,"LEFT",-8,0)
        S.hudOptions=d
    end
    d.entry=entry
    d.w:SetText(tostring(math.floor((tonumber(entry.w) or 150)+0.5)))
    d.h:SetText(tostring(math.floor((tonumber(entry.h) or 70)+0.5)))
    local alpha=math.floor((tonumber(entry.opacity) or 1)*100+0.5)
    d.alphaValue=alpha
    d.alpha:SetValue(alpha); d.alphaLabel:SetText(T("HUD_OPT_ALPHA",alpha))
    d.lock:SetChecked(entry.locked and true or false)
    d.clear:SetChecked(entry.clear and true or false)
    d.bare:SetChecked(entry.bare and true or false)
    if entry.def.view=="metric" then d.bare:Show() else d.bare:Hide() end
    S.ShowWindowChild(d)
    return d
end
local function hudRow(view,i)
    local Theme,C=ns.Theme,ns.NexusChrome
    local row=view.rows[i]
    if row then return row end
    row=Theme.CreatePanel(view.list,"card","border")
    row:SetHeight(44)
    local function button(key,width,fn,style)
        local b=Theme.CreateButton(row,T(key),width,22,style or "default",function() if row.entry then fn(row.entry) end end)
        return b
    end
    row.remove=button("HUD_REMOVE",26,function(entry)
        local list=hudEntries()
        for k,e in ipairs(list) do if e==entry then table.remove(list,k); break end end
        S.RefreshHUD()
    end)
    row.remove:SetLabel("×")
    row.remove:SetPoint("RIGHT",-8,0)
    row.options=button("HUD_OPTIONS",78,function(entry) S.OpenHUDOptions(entry) end)
    row.options:SetPoint("RIGHT",row.remove,"LEFT",-4,0)
    row.locate=button("HUD_LOCATE",78,function(entry)
        entry.hidden=nil
        S.RefreshHUD()
        S.Hide()
        flashProjection(entry)
    end)
    row.locate:SetPoint("RIGHT",row.options,"LEFT",-4,0)
    row.lock=button("HUD_LOCK",88,function(entry) entry.locked=not entry.locked; S.RefreshHUD() end)
    row.lock:SetPoint("RIGHT",row.locate,"LEFT",-4,0)
    row.vis=button("HUD_HIDE",92,function(entry) entry.hidden=not entry.hidden or nil; S.RefreshHUD() end)
    row.vis:SetPoint("RIGHT",row.lock,"LEFT",-4,0)
    row.title=C.text(row,"body","text")
    row.title:SetPoint("TOPLEFT",10,-6); row.title:SetPoint("RIGHT",row.vis,"LEFT",-8,0)
    row.title:SetJustifyH("LEFT"); row.title:SetWordWrap(false)
    row.geom=C.text(row,"small","muted")
    row.geom:SetPoint("TOPLEFT",10,-25); row.geom:SetPoint("RIGHT",row.vis,"LEFT",-8,0)
    row.geom:SetJustifyH("LEFT"); row.geom:SetWordWrap(false)
    view.rows[i]=row
    return row
end
local function refreshHUDPage(view)
    local entries=hudEntries()
    local visible=0
    for _,e in ipairs(entries) do if not e.hidden then visible=visible+1 end end
    view.summary:SetText(T("HUD_SUMMARY",#entries,visible))
    local q=(view.search:GetText() or ""):lower()
    local shown=0
    for _,entry in ipairs(entries) do
        local title=hudTitle(entry)
        if q=="" or title:lower():find(q,1,true) then
            shown=shown+1
            local row=hudRow(view,shown)
            row.entry=entry
            row.title:SetText(title)
            row.geom:SetText(T("HUD_GEOM",math.floor((tonumber(entry.w) or 0)+0.5),math.floor((tonumber(entry.h) or 0)+0.5),
                math.floor((tonumber(entry.x) or 0)+0.5),math.floor((tonumber(entry.y) or 0)+0.5),hudState(entry)))
            row.vis:SetLabel(T(entry.hidden and "HUD_SHOW" or "HUD_HIDE"))
            row.lock:SetLabel(T(entry.locked and "HUD_UNLOCK" or "HUD_LOCK"))
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT",view.list,"TOPLEFT",0,-(shown-1)*48)
            row:SetPoint("RIGHT",view.list,"RIGHT",0,0)
            row:Show()
        end
    end
    for i=shown+1,#view.rows do view.rows[i].entry=nil; view.rows[i]:Hide() end
    view.list:SetHeight(math.max(1,shown*48))
    if shown==0 then
        view.empty:SetText(#entries==0 and (T("HUD_EMPTY").." "..T("HUD_TEXT")) or T("HUD_NONE_MATCH"))
        view.empty:Show()
    else view.empty:Hide() end
    local def=rawget(view,"newRef") and ns.NexusSpec.get(view.newRef)
    if not def then
        local first=ns.NexusSpec.list()[1]
        def=first and first.def
        view.newRef=def and def.id
    end
    view.pick:SetLabel(T("HUD_NEW",def and ns.NexusSpec.titleOf(def,nil,lang()) or "–"))
    view.add:SetEnabled(def~=nil and #entries<MAX_HUD)
    view.showAll:SetEnabled(visible<#entries)
    view.hideAll:SetEnabled(visible>0)
end
S.RegisterPage("hud","NAV_HUD",function(view)
    local Theme,C=ns.Theme,ns.NexusChrome
    view.rows={}
    local eyebrow=C.eyebrow(view,T("HUD_EYEBROW"))
    eyebrow:SetPoint("TOPLEFT",0,0)
    view.summary=C.text(view,"h1","text")
    view.summary:SetPoint("TOPLEFT",0,-16)
    local function setAll(hidden)
        for _,e in ipairs(hudEntries()) do e.hidden=hidden or nil end
        S.RefreshHUD()
    end
    view.hideAll=Theme.CreateButton(view,T("HUD_HIDE_ALL"),120,23,"default",function() setAll(true) end)
    view.hideAll:SetPoint("TOPRIGHT",0,-4)
    view.showAll=Theme.CreateButton(view,T("HUD_SHOW_ALL"),120,23,"default",function() setAll(false) end)
    view.showAll:SetPoint("RIGHT",view.hideAll,"LEFT",-6,0)
    local search=CreateFrame("EditBox",nil,view,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(search,"dark","border")
    search:SetPoint("TOPLEFT",0,-48); search:SetPoint("RIGHT",0,0); search:SetHeight(26)
    search:SetFontObject("GameFontHighlightSmall"); search:SetTextInsets(8,8,0,0)
    search:SetAutoFocus(false); search:SetMaxLetters(60)
    search:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    local hint=C.text(search,"small","muted")
    hint:SetPoint("LEFT",8,0); hint:SetText(T("HUD_SEARCH"))
    search:SetScript("OnTextChanged",function(self)
        if (self:GetText() or "")=="" then hint:Show() else hint:Hide() end
        refreshHUDPage(view)
    end)
    view.search=search
    local scroll=CreateFrame("ScrollFrame",nil,view,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",0,-84); scroll:SetPoint("BOTTOMRIGHT",-24,96)
    view.list=CreateFrame("Frame",nil,scroll)
    view.list:SetSize(600,1)
    scroll:SetScrollChild(view.list)
    scroll:SetScript("OnSizeChanged",function(self,w) view.list:SetWidth(math.max(200,tonumber(w) or self:GetWidth() or 600)) end)
    view.scroll=scroll
    view.empty=C.text(view,"body","muted")
    view.empty:SetPoint("TOPLEFT",0,-92); view.empty:SetPoint("RIGHT",0,0); view.empty:SetJustifyH("LEFT")
    local rule=C.rule(view,false)
    rule:SetPoint("BOTTOMLEFT",0,88); rule:SetPoint("BOTTOMRIGHT",0,88)
    view.pick=C.dropdown(view,300,function(self)
        local choices={}
        for _,e in ipairs(ns.NexusSpec.list()) do
            local id=e.def.id
            choices[#choices+1]={ns.NexusSpec.titleOf(e.def,nil,lang()),function() view.newRef=id; refreshHUDPage(view) end}
        end
        if #choices>0 then S.BoardPopup(self,choices) end
    end)
    view.pick:SetPoint("BOTTOMLEFT",0,52)
    view.add=Theme.CreateButton(view,T("HUD_ADD_BUTTON"),170,23,"primary",function()
        local id=rawget(view,"newRef")
        if not id then return end
        local n=#hudEntries()
        local sw,sh=UIParent:GetWidth() or 1920,UIParent:GetHeight() or 1080
        local w,h=220,90
        S.AddHUDCard({ref=id},workspaceSettings(),w,h,(sw-w)/2+n*24,(sh+h)/2-n*24)
    end)
    view.add:SetPoint("LEFT",view.pick,"RIGHT",8,0)
    view.viewHUD=Theme.CreateButton(view,T("HUD_VIEW"),240,23,"default",function() S.Hide() end)
    view.viewHUD:SetPoint("BOTTOMRIGHT",0,52)
    local note=C.text(view,"small","muted")
    note:SetPoint("BOTTOMLEFT",0,20); note:SetPoint("RIGHT",0,0); note:SetJustifyH("LEFT")
    note:SetText(T("HUD_NOTE"))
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
    lv:SetPoint("TOPLEFT",look,"BOTTOMLEFT",0,-12); lv:SetPoint("RIGHT"); lv:SetHeight(128)
    view.lang=Theme.CreateButton(lv,"",180,24,"default",function() L.cycle(); S.Rebuild() end)
    view.lang:SetPoint("TOPLEFT",12,-30)
    view.classic=Theme.CreateButton(lv,T("CLASSIC"),180,24,"default",function() S.UseClassic() end)
    view.classic:SetPoint("LEFT",view.lang,"RIGHT",8,0)
    view.history=Theme.CreateButton(lv,"",195,24,"default",function()
        ns.NexusTheme.settings()
        DossierDB.ui.hideHistoryNotice=not DossierDB.ui.hideHistoryNotice or nil
        local board=S.views and S.views.workspace
        if board and board.content then S.RefreshBoard() end
        S.RefreshHUD()
        view.history:SetLabel(T(DossierDB.ui.hideHistoryNotice and "HISTORY_SHOW" or "HISTORY_HIDE"))
    end)
    view.history:SetPoint("TOPLEFT",12,-61)
    local ch=Theme.CreateText(lv,"GameFontHighlightSmall","muted")
    ch:SetPoint("TOPLEFT",12,-94); ch:SetPoint("RIGHT",-12,0)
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
    view.history:SetLabel(T(DossierDB.ui.hideHistoryNotice and "HISTORY_SHOW" or "HISTORY_HIDE"))
    for _,b in ipairs(view.presets) do b:SetActive(b.id==t.preset and t.accent==t.preset and t.main==nil) end
    view.lang:SetLabel(T("LANGUAGE",T("LANG_"..L.choice())))
    if ns.Diag then
        local c=ns.Diag.counts()
        view.repState:SetText(T("REP_STATE",#ns.Diag.entries(),c.error or 0,c.warn or 0))
    end
end
S.RegisterPage("options","NAV_OPTIONS",optionsBuild,optionsRefresh)
