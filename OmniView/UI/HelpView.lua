local _,ns=...
-- R4-02 (owner's wish 13.12.2026): page "Help" with short topics: what OmniView is, how it works, what to
-- watch out for, which settings matter and where they are. Clear rather than complete: a list of topics
-- on the left, one short text on the right and a button that opens the matching page (no web links).
local S=ns.UI.Standalone
local H={}
ns.UI.Help=H

local TEXT={
    de={
        NAV_HELP="Hilfe",HELP_EYEBROW="HILFE UND ERSTE SCHRITTE",
        HELP_INTRO="Wähle links ein Thema. Jeder Text ist kurz, „Öffnen“ bringt dich zur passenden Seite.",
        HELP_OPEN="Öffnen: %s",HELP_OPEN_GUIDE="Anleitung öffnen",HELP_PROMPTS="Fragen zum Kopieren",HELP_LESSONS="Lektionen öffnen",HELP_LINK="Link kopieren",
        TIP_HELP_OPEN_GUIDE="Öffnet die Schritt-für-Schritt-Anleitung mit dem Bauplan für deine KI.",TIP_HELP_PROMPTS="Zeigt alle Beispielfragen als Text. Kopiere eine davon mit Strg+C und gib sie deiner KI.",
        HELP_SEC_start="EINSTIEG",HELP_SEC_ai="MIT DER KI · EMPFOHLEN",HELP_SEC_use="BEDIENEN",HELP_SEC_data="DATEN UND COMPANION",TIP_HELP_TOPIC="Öffnet dieses Thema rechts daneben.",TIP_HELP_OPEN="Bringt dich zu der Seite, um die es in diesem Thema geht.",
    },
    en={
        NAV_HELP="Help",HELP_EYEBROW="HELP AND FIRST STEPS",
        HELP_INTRO="Pick a topic on the left. Every text is short, \"Open\" takes you to the matching page.",
        HELP_OPEN="Open: %s",HELP_OPEN_GUIDE="Open the guide",HELP_PROMPTS="Questions to copy",HELP_LESSONS="Open the lessons",HELP_LINK="Copy link",
        TIP_HELP_OPEN_GUIDE="Opens the step-by-step guide with the building plan for your AI.",TIP_HELP_PROMPTS="Shows all example questions as text. Copy one of them with Ctrl+C and give it to your AI.",
        HELP_SEC_start="GETTING STARTED",HELP_SEC_ai="WITH AI · RECOMMENDED",HELP_SEC_use="USING OMNIVIEW",HELP_SEC_data="DATA AND COMPANION",TIP_HELP_TOPIC="Opens this topic on the right.",TIP_HELP_OPEN="Takes you to the page this topic is about.",
    },
}
local L=ns.Locale
for lang,list in pairs(TEXT) do
    L.TEXT[lang]=L.TEXT[lang] or {}
    for k,v in pairs(list) do L.TEXT[lang][k]=v end
end
local function T(key,...) return L.get(key,...) end
local function lang() return L.lang and L.lang() or "de" end

-- id, page to open (nil = none), German and English title and text
H.TOPICS={
    {id="what",page=nil,
     de={"Was ist OmniView?","OmniView schreibt mit, was du im Spiel erlebst: Kills, Gold, Beute, Quests, Erfahrung, Gebiete und vieles mehr. Daraus baust du dir Auswertungen, zum Beispiel Gold pro Stunde oder die häufigsten Gegner.\n\n· Alles bleibt auf deinem Rechner, in der Speicherdatei des Spiels.\n· OmniView liest nur mit. Es klickt nichts, spielt nichts und schickt nichts ins Internet.\n· Geteilt wird nur, was du selbst teilst."},
     en={"What is OmniView?","OmniView records what you experience in the game: kills, gold, loot, quests, experience, zones and much more. From it you build your own evaluations, for example gold per hour or your most frequent enemies.\n\n· Everything stays on your computer, in the game's save file.\n· OmniView only reads along. It clicks nothing, plays nothing and sends nothing to the internet.\n· Only what you share yourself is shared."}},
    {id="start",page="workspace",
     de={"Erste Schritte","1. Spiele einfach. OmniView zeichnet von Anfang an auf.\n2. Öffne OmniView mit /omniview oder dem Knopf an der Minikarte.\n3. Alles ist von Anfang an eingeschaltet, du musst nichts auswählen. Die kurze Ersteinrichtung öffnet auf Wunsch eine fertige Seite, etwa für Farmer oder Händler. Oben siehst du die laufende Sitzung, darunter die Verläufe.\n4. Über „Bibliothek“ fügst du weitere hinzu, mit „+ Komponente erstellen“ baust du eigene.\n5. Ziehe eine Komponente aufs HUD, dann siehst du sie beim Spielen.\n\nDas Spiel schreibt die Daten nur beim Ausloggen oder bei /reload in die Datei."},
     en={"First steps","1. Just play. OmniView records from the start.\n2. Open OmniView with /omniview or the button at the minimap.\n3. Everything is on from the start, there is nothing to choose. The short first setup opens a ready-made page if you like, for example for farmers or traders. This session is at the top, with history below.\n4. \"Library\" adds more, \"+ Create component\" builds your own.\n5. Drag a component onto the HUD to see it while you play.\n\nThe game writes the data to the file only when you log out or type /reload."}},
    {id="tour",page=nil,
     de={"Rundgang zum Mitmachen","Der Rundgang erklärt dir zuerst jeden Menüpunkt. Dann baut er mit dir eine kleine Anzeige für deinen Bildschirm.\n\n· Ein gelber Rahmen zeigt, wo du klickst. Geklickt wird nur von dir.\n· Du kannst jeden Schritt überspringen und jederzeit aufhören.\n· Er dauert etwa fünf Minuten.\n\nFertige Beispiele zum Anschauen: Klicke oben neben den Reitern auf „+“ und wähle eine Vorlage, etwa Farmer, Händler oder Reisender."},
     en={"Guided tour","The tour first explains every menu item. Then it builds a small display for your screen with you.\n\n· A yellow frame shows where to click. Only you do the clicking.\n· You can skip any step and stop at any time.\n· It takes about five minutes.\n\nReady-made examples to look at: click \"+\" next to the tabs at the top and pick a template, such as Farmer, Trader or Traveller."}},
    {id="lessons",page=nil,
     de={"Lektionen","Kurze Übungen zum Mitmachen, jede ein bis drei Minuten. Du wählst selbst, welche.\n\n· Eine Lektion für jede Diagrammart, von der einfachen Zahl bis zu Heatmap, Sankey und Boxplot, immer mit einem echten Beispiel.\n· Lektionen zu HUD, Notizblock, Formen, Gebiete ausschneiden, Kartenebenen, Teilen und KI.\n· Oben stehen die, die zu deinem Spielertyp passen. Den Typ wählst du in der Ersteinrichtung; die Aufzeichnung ändert er nicht.\n\nWas du baust, gehört dir und bleibt. Überspringen, abbrechen und wiederholen geht jederzeit."},
     en={"Lessons","Short exercises to follow along, one to three minutes each. You choose which ones.\n\n· One lesson for every kind of chart, from a simple number to heatmap, Sankey and box plot, always with a real example.\n· Lessons about the HUD, notepad, shapes, cutting out areas, map layers, sharing and AI.\n· Those that suit your kind of player come first. You choose the kind in the first setup; it does not change the recording.\n\nWhat you build is yours and stays. You can skip, stop and repeat at any time."}},
    {id="workspace",page="workspace",
     de={"Workspace und Komponenten","Ein Workspace ist eine Seite mit Karten (Komponenten). Du kannst mehrere Workspaces anlegen, oben als Reiter.\n\nSichtbare Karten prüfen etwa jede Sekunde auf neue Werte. Die Streckenanzeige zählt auch die laufende Aufzeichnung mit. Verlaufsdiagramme zeigen gespeicherte Abschnitte.\n\n· Zeitraum und Filter oben gelten für den ganzen Workspace, „+ Filter“ schränkt weiter ein.\n· Rechtsklick auf eine Karte: bearbeiten, eigener Filter, exportieren, entfernen.\n· „Layout bearbeiten“: Karten verschieben und mit der Ecke unten rechts in der Größe ändern.\n· Rechtsklick › „Bearbeiten“: Titel, Wert und weitere Kennzahlen innerhalb einer Karte verschieben. „Fertig“ beendet das wieder.\n· Listen und Tabellen blättern mit dem Mausrad, breite Tabellen mit Umschalt zur Seite."},
     en={"Workspace and components","A workspace is a page of cards (components). You can create several workspaces, shown as tabs at the top.\n\nVisible cards check for new values about once a second. The distance display includes the current recording. History charts show saved sections.\n\n· Period and filters at the top apply to the whole workspace, \"+ Filter\" narrows it down.\n· Right click on a card: edit, own filter, export, remove.\n· \"Edit layout\": move cards and resize them with the bottom right corner.\n· Right click › \"Edit\": move title, value and further values inside a card. \"Done\" ends that again.\n· Lists and tables scroll with the mouse wheel, wide tables sideways with Shift."}},
    {id="hud",page="hud",
     de={"HUD: Anzeigen im Spiel","Das HUD zeigt Komponenten direkt auf deinem Bildschirm, auch wenn OmniView geschlossen ist.\n\n· Im Bearbeitungsmodus eine Karte aus dem Workspace ziehen oder im Kartenmenü „Auf HUD anzeigen“ wählen.\n· Rechtsklick auf eine Anzeige: Fixieren, Optionen, Entfernen.\n· In den Optionen: Größe, Deckkraft, Ebene, transparenter Hintergrund, „Nur Wert anzeigen“.\n· Fixierte Anzeigen lassen Klicks durch, damit sie beim Spielen nicht stören."},
     en={"HUD: displays in the game","The HUD shows components right on your screen, even while OmniView is closed.\n\n· In edit mode drag a card out of the workspace, or choose \"Show on HUD\" in the card menu.\n· Right click on a display: lock, options, remove.\n· Options: size, opacity, layer, transparent background, \"Show value only\".\n· Locked displays let clicks pass through so they do not get in your way."}},
    {id="build",page="workspace",
     de={"Eigene Komponente bauen","„+ Komponente erstellen“ in der Bibliothek öffnet den Baukasten.\n\nEinfach: ein Satz aus zwei Auswahlen, zum Beispiel „Gold (netto)“ und „pro Stunde“. Unten steht in Worten, was dabei herauskommt.\n\nExperte: fünf Schritte\n1. Daten: worum es geht. Unter „Fertige Werte“ liegen häufige Rechnungen.\n2. Filter: was zählen soll.\n3. Rechnen: Summe, Anzahl, Durchschnitt und wofür je eine Zeile.\n4. Sortieren: was oben steht und wie viele Zeilen.\n5. Bedienung: Knöpfe und Felder, die Filter und Zeiträume steuern.\n\nMaus kurz auf einem Eintrag ruhen lassen: OmniView erklärt, was er zählt."},
     en={"Build your own component","\"+ Create component\" in the library opens the creator.\n\nSimple: one sentence from two selections, for example \"Gold (net)\" and \"per hour\". The line at the bottom says what comes out.\n\nExpert: five steps\n1. Data: what it is about. \"Ready values\" holds common calculations.\n2. Filter: what should count.\n3. Calculate: sum, count, average, and one row for each what.\n4. Order: what comes first and how many rows.\n5. Controls: buttons and fields that steer filters and periods.\n\nRest the mouse on an entry: OmniView explains what it counts."}},
    {id="controls",page="workspace",
     de={"Bedienelemente","Mit Bedienelementen steuerst du Komponenten, ohne sie zu bearbeiten: Schalter, Auswahl zum Durchklicken, Zahl, Text und „Jetzt“ (merkt sich den Zeitpunkt).\n\n· Anlegen: im Baukasten unter Experte, Schritt 5, oder auf einer freien Fläche über das Kartenmenü.\n· Benutzen: Beim Filterwert, beim Zeitraum und bei der Bewertung steht das Bedienelement zur Auswahl.\n· Ein Bedienelement wirkt auf alle Komponenten im selben Workspace, die es benutzen.\n· „Nur zeigen, wenn …“ blendet Teile einer freien Fläche ein und aus.\n\nDeine Einstellungen bleiben bei dir. Beim Teilen gehen nur die Startwerte mit."},
     en={"Controls","Controls steer components without editing them: switch, a choice to click through, number, text and \"Now\" (remembers the moment).\n\n· Create: in the creator under Expert, step 5, or on a free surface through the card menu.\n· Use: the control is offered for a filter value, the period and the valuation.\n· A control affects all components of the same workspace that use it.\n· \"Show only if …\" shows and hides parts of a free surface.\n\nYour settings stay with you. Sharing passes on the starting values only."}},
    {id="look",page="workspace",
     de={"Formen, Farben, Aussehen","Jedes Element kann eine andere Form haben: Kreis, Schild, Sechseck oder selbst gezeichnet. Rahmen, Griffe und Klickfläche folgen der Form.\n\n· Rechtsklick › „Bearbeiten“, dann „Elementform“ oder „Frei zeichnen …“.\n· Drehen: am Griff oben in der Mitte ziehen. „Wieder gerade stellen“ macht es rückgängig. Alles darin dreht sich mit, auch Diagramme, Listen und Karten.\n· „+ Kennzahl“ legt eine weitere Zahl auf das Element.\n· „Aussehen“ im Rechtsklickmenü: kopieren, auf andere Elemente einfügen, für die ganze Seite übernehmen oder nur Farben und Form teilen."},
     en={"Shapes, colours, look","Every element can have another shape: circle, shield, hexagon or drawn by yourself. Frame, grips and click area follow the shape.\n\n· Right click › \"Edit\", then \"Element shape\" or \"Draw freely …\".\n· Turning: drag the grip at the top centre. \"Set upright again\" undoes it. Everything inside turns along, including charts, lists and maps.\n· \"+ Value\" puts another number on the element.\n· \"Look\" in the right-click menu: copy it, paste it on other elements, use it for the whole page or share only colours and shape."}},
    {id="tables",page="workspace",
     de={"Notizen, Checklisten, Tabellen","Der „Notizblock“ aus der Bibliothek ist eine freie Fläche mit Text, Checkliste und Tabelle. Alles darauf ist änderbar.\n\n· Kästchen anklicken hakt einen Punkt ab.\n· In die eigene Tabelle schreibst du direkt hinein.\n· Doppelklick auf einen Text ändert ihn, auch auf dem Bildschirm und wenn die Anzeige fixiert ist.\n· „Alles als Text bearbeiten …“ zeigt die ganze Tabelle als Text. So fügst du Zeilen aus Excel ein oder kopierst sie heraus.\n· Rechtsklick › „Bearbeiten“ und noch einmal Rechtsklick: weitere Texte, Formen und Teile hinzufügen."},
     en={"Notes, checklists, tables","The \"Notepad\" in the library is a free surface with text, checklist and table. Everything on it can be changed.\n\n· Clicking a box ticks something off.\n· You type right into your own table.\n· Double-click a text to change it, also on the screen and while the display is locked.\n· \"Edit everything as text …\" shows the whole table as text. That is how you paste rows from Excel or copy them out.\n· Right click › \"Edit\" and right click again: add further texts, shapes and parts."}},
    {id="maps",page="workspace",
     de={"Karten und Ebenen","Eine Karte kann mehrere Ebenen zeigen, zum Beispiel deinen Weg von heute, den von gestern und alle Kills.\n\n· Rechtsklick auf eine Karte › „Kartenebenen“: Ebenen hinzufügen, färben, ordnen und ausblenden.\n· Wege lassen sich nach Tempo einfärben, Werte als Punkte oder Felder zeigen.\n· „Ebenen ein- und ausblenden“ schaltet einzelne Ebenen um.\n· „Gebiet ausschneiden“: Gebiet oder Stadt anklicken, der Rahmen folgt dem Umriss.\n· Heatmap: „Kartenraster“ stellt feiner oder gröber, die Skala nennt die Beträge.\n· Rechtsklick › „Karte und Ausschnitt“: Karte wählen, einen Umriss neu ziehen oder die ganze Karte zeigen. Auf der ganzen Karte zoomst du mit dem Mausrad und verschiebst sie durch Ziehen.\n· Fertige Beispiele stehen in der Bibliothek, etwa „Kills auf der Karte“.\n\nEin Weg ist nur so genau wie die Bewegungsrate auf der Seite „Aufzeichnung“. „Lücke im Weg“ heißt: In dieser Zeit wurde nichts aufgezeichnet."},
     en={"Maps and layers","A map can show several layers, for example your trail of today, the one of yesterday and all kills.\n\n· Right click on a map › \"Map layers\": add, colour, sort and hide layers.\n· Trails can be coloured by speed, values shown as points or cells.\n· \"Show and hide layers\" switches single layers.\n· \"Cut out an area\": click a zone or city, the frame follows its outline.\n· Heatmap: \"Map grid\" makes it finer or coarser, the scale names the amounts.\n· Right click › “Map and outline” to choose a map, redraw the outline or show the whole map. On the whole map, scroll to zoom and drag to pan.\n· Ready-made examples are in the library, such as \"Kills on the map\".\n\nA trail is only as precise as the movement rate on the \"Recording\" page. \"Gap in the trail\" means: nothing was recorded during that time."}},
    {id="figure",page="workspace",
     de={"3D-Figur","Die Anzeige „3D-Figur“ zeigt, wie ein Spieler aussieht.\n\n· Ist er in Reichweite, siehst du ihn selbst.\n· Ist er weg, zieht OmniView einer Figur desselben Volkes die gemerkte Ausrüstung an.\n· Geht auch das nicht, trägt dein eigener Charakter sie.\n\nDie Pfeile drehen die Figur, Plus und Minus zoomen. Gemerkt wird das Aussehen von Spielern, die du anwählst, während sie in Reichweite sind. Im Kampf fragt OmniView nichts ab.\n\n„Meine Gruppe als Figuren“ aus der Bibliothek stellt bis zu fünf Figuren nebeneinander. Kommt jemand dazu, wächst die Reihe. „Besiegter Spieler“ zeigt, wen du draußen oder im Duell geschlagen hast."},
     en={"3D figure","The \"3D figure\" display shows what a player looks like.\n\n· While they are in range you see the player.\n· When they are gone, OmniView dresses a figure of the same race in the remembered gear.\n· If that is not possible either, your own character wears it.\n\nThe arrows turn the figure, plus and minus zoom. OmniView remembers the look of players you target while they are in range. It asks for nothing during combat.\n\n\"My group as figures\" from the library puts up to five figures side by side. The row grows when someone joins. \"Defeated player\" shows whom you beat outdoors or in a duel."}},
    {id="when",page="hud",
     de={"Anzeigen nach Lage und Ereignis","Jede HUD-Anzeige kann selbst kommen und gehen.\n\n· Seite „HUD“ › „Wann …“, oder Rechtsklick auf eine Anzeige › „Wann anzeigen …“.\n· Lage: zum Beispiel Hauptstadt, Schlachtfeld, Dungeon, unterwegs, in einer Gruppe, im Kampf.\n· Ereignis: zum Beispiel Spieler besiegt, Beute ab einem Wert, Stufenaufstieg. Du bestimmst, wie viele Sekunden die Anzeige bleibt, oder lässt sie stehen.\n· „Kurz vorführen“ zeigt sie dir zehn Sekunden lang.\n\nSo hast du auf dem Schlachtfeld andere Anzeigen als in der Stadt. Fertige Beispiele in der Bibliothek: „Besiegter Spieler“ und „Wertvolle Beute“.\n\nGrenze: In Schlachtfeldern und Dungeons verrät das Spiel Add-ons nicht, wer wen getötet hat."},
     en={"Displays by situation and event","Every HUD display can come and go by itself.\n\n· Page \"HUD\" › \"When …\", or right click on a display › \"When to show …\".\n· Situation: for example capital city, battleground, dungeon, out in the world, in a group, in combat.\n· Event: for example player defeated, loot from a value on, level up. You decide how many seconds the display stays, or let it stay.\n· \"Show briefly\" shows it to you for ten seconds.\n\nThis way you have other displays on a battleground than in a city. Ready-made examples in the library: \"Defeated player\" and \"Valuable loot\".\n\nLimit: on battlegrounds and in dungeons the game does not tell add-ons who killed whom."}},
    {id="share",page="workspace",
     de={"Teilen mit anderen","Komponenten und ganze Workspaces lassen sich teilen: Rechtsklick auf eine Karte oder „Bibliothek“ › „Workspace teilen“.\n\n· „An Spieler“, „Gruppe“ oder „Schlachtzug“ schickt die Bauanleitung über das Spiel.\n· „In den Chat einfügen“ setzt einen kurzen Hinweis in deine Chatzeile; andere holen sich die Komponente mit „Aus dem Chat holen“.\n· Geteilt wird nur der Aufbau, nie deine Daten."},
     en={"Sharing with others","Components and whole workspaces can be shared: right click on a card, or \"Library\" › \"Share workspace\".\n\n· \"To player\", \"Party\" or \"Raid\" sends the blueprint through the game.\n· \"Insert into chat\" puts a short note into your chat line; others fetch the component with \"Get from chat\".\n· Only the layout is shared, never your data."}},
    {id="recording",page="recording",
     de={"Was wird aufgezeichnet?","Auf der Seite „Aufzeichnung“ siehst du jeden Datentyp und kannst ihn einzeln abschalten.\n\n· Blau markiert: Diese Typen benutzen deine Komponenten. Schaltest du sie ab, bekommen die Komponenten keine neuen Daten.\n· Die Klasse 1 bis 5 zeigt, wie viel Platz ein Typ braucht. Am meisten brauchen rohe Spielereignisse, Herstellungsmeldungen, Spielerbegegnungen und Laufwege. Wie oft deine Position gespeichert wird, stellst du oben rechts ein.\n· Abschalten wirkt nur für neue Daten. Bereits Gespeichertes bleibt."},
     en={"What is recorded?","The \"Recording\" page lists every data type, and you can switch each one off.\n\n· Marked blue: your components use these types. Switch them off and the components get no new data.\n· The class 1 to 5 shows how much space a type needs. Raw game events, crafting messages, player encounters and trails need the most. Set how often your position is saved at the top right.\n· Switching off affects new data only. What is stored stays."}},
    {id="storage",page="storage",
     de={"Speicher: worauf achten?","Das Spiel lädt die Speicherdatei beim Einloggen ganz. Wird sie zu groß, dauert das Laden länger, und ab einer Grenze kann das Spiel sie nicht mehr lesen.\n\n· Die Seite „Speicher“ zeigt, wie voll die Datei ist und wann sie voll wäre.\n· Nahe der Grenze hält OmniView die Aufzeichnung an, damit nichts verloren geht.\n· Der Companion archiviert ältere Daten außerhalb des Spiels und macht die Datei wieder klein."},
     en={"Storage: what to watch","The game loads the whole save file at login. If it grows too large, loading takes longer, and beyond a limit the game cannot read it any more.\n\n· The \"Storage\" page shows how full the file is and when it would be full.\n· Close to the limit OmniView pauses recording so nothing is lost.\n· The Companion archives older data outside the game and shrinks the file again."}},
    {id="companion",page="storage",
     de={"Wofür ist der Companion?","Der OmniView Companion ist ein eigenes Windows-Programm. Er macht, was ein Add-on nicht darf: Dateien schreiben und das Kampflog lesen. Er greift nie ins laufende Spiel ein. Herunterladen: „Link kopieren“ unten und im Browser öffnen.\n\nDas geht auch ohne Companion\n· Aufzeichnen, Workspace, HUD, Karte, Teilen\n· KI-Export zum Kopieren, bis etwa 4 MB\n\nDas geht nur mit Companion\n· Ältere Daten sichern und trotzdem im Spiel weiter sehen\n· Schaden, Tode und Kills aus dem Kampflog auswerten\n· Große Exporte und Datenbanken als Datei\n· Experimentiermodus (nur für die Entwicklung, unter „Aufzeichnung“ → „Hauptstädte“): fragt zusätzlich ungeprüfte Abfragen. Stürzt das Spiel dabei ab, merkt sich der Companion die Abfrage, sie wird nie wieder gefragt.\n\nGrenzen ohne Companion\n· Es zählt nur, was in die Spieldatei passt. Ab 90 % zeichnet OmniView weniger auf, ab 99 % nichts mehr. Du kannst stattdessen die ältesten Daten löschen lassen.\n\nGrenzen mit Companion\n· Er muss regelmäßig laufen. Die Spieldatei wird erst kleiner, wenn das Spiel danach neu startet.\n· Kampflogwerte erscheinen erst nach seinem Lauf, nicht live."},
     en={"What is the Companion for?","The OmniView Companion is a separate Windows program. It does what an add-on may not do: write files and read the combat log. It never touches the running game. Download: \"Copy link\" below, then open it in your browser.\n\nWorks without the Companion\n· Recording, workspace, HUD, map, sharing\n· AI export for copying, up to about 4 MB\n\nOnly with the Companion\n· Back up older data and still see it in the game\n· Evaluate damage, deaths and kills from the combat log\n· Large exports and databases as files\n· Experiment mode (development only, under \"Recording\" → \"Capital cities\"): also asks unchecked queries. If the game crashes, the Companion remembers the query and it is never asked again.\n\nLimits without the Companion\n· Only what fits into the game file counts. From 90 % OmniView records less, from 99 % nothing. You can let it delete the oldest data instead.\n\nLimits with the Companion\n· It has to run regularly. The game file only shrinks when the game starts again afterwards.\n· Combat log values appear after its run, not live."}},
    {id="where",page="storage",
     de={"Wo liegen meine Daten?","Es gibt drei Orte. Sie haben verschiedene Aufgaben:\n\n1. Spieldatei: Hier schreibt OmniView beim Ausloggen hinein. Sie hat eine Grenze.\n2. „Ältere Daten im Spiel“: Vom Companion ausgelagerte Daten, die das Spiel weiter lädt, damit deine Anzeigen sie zeigen. Das ist eine Kopie zum Ansehen.\n3. „Archiv und Sicherungen“ beim Companion: Das Archiv enthält alles je Ausgelagerte. Daraus werden die Daten im Spiel jederzeit neu aufgebaut. Sicherungen sind frühere Stände der Spieldatei, falls einmal etwas schiefgeht.\n\nAlso: Löschst du nur die Daten im Spiel, kommen sie aus dem Archiv zurück. Platz schaffst du im Companion unter „Speicher“ › „Alte Daten löschen“. Danach kannst du es 30 Tage lang rückgängig machen."},
     en={"Where is my data?","There are three places. They have different jobs:\n\n1. Game file: OmniView writes into it when you log out. It has a limit.\n2. \"Older data in the game\": data the Companion moved out and the game still loads, so your displays can show it. It is a copy for viewing.\n3. \"Archive and backups\" of the Companion: the archive holds everything ever moved out. The data in the game can be rebuilt from it at any time. Backups are earlier states of the game file, in case something goes wrong.\n\nSo: if you delete only the data in the game, it returns from the archive. You free space in the Companion under \"Storage\" › \"Delete old data\". You can undo that for 30 days."}},
    {id="combatlog",page="workspace",
     de={"Kampflogdaten sichtbar machen","1. Im Spiel das Kampflog aktivieren, falls es aus ist. /combatlog schaltet es um und der Chat bestätigt den Zustand.\n2. Mit aktivem Kampflog kämpfen und WoW schließen. Den OmniView Companion laufen lassen, bis die Verarbeitung fertig ist.\n3. WoW starten und den Charakter sowie den Zeitraum des Kampfes wählen. Eine Karte für Fähigkeitsschaden liest die aufbereiteten Daten automatisch.\n\nFür aktualisierte Kampfdaten während des Spielens gibt es im Companion eine eigene Option. Nach deren nächster Verarbeitung genügt /reload. Einzelne große Kampflog-Tagesdateien können über das Menü ihrer Ereigniskarte geladen werden."},
     en={"Make combat log data visible","1. Enable the combat log in the game if it is off. /combatlog toggles it and chat confirms its state.\n2. Fight with logging active, then close WoW. Leave OmniView Companion running until processing finishes.\n3. Start WoW and select the character and period of the fight. An ability damage card reads the processed data automatically.\n\nThe Companion has an option to update combat data during play. After its next processing cycle, /reload is enough. Large individual combat log days can be loaded from their event card menu."}},
    {id="export",page="export",
     de={"KI-Export","Der KI-Export fasst einen Zeitraum deiner Daten als Text zusammen, den du einer KI deiner Wahl geben kannst, zum Beispiel für Tipps zum Farmen.\n\n· Du wählst Zeitraum und Themen.\n· Auf Wunsch ersetzt OmniView die Namen anderer Spieler.\n· „Chat“ ist für das Einfügen in einen Chat gedacht. Deine Frage kommt dazu. Wenn Senden fehlschlägt, erstelle mit „Chat, kurz“ einen neuen Export. Ist dein Zeitraum länger, nimmt OmniView den jüngsten Teil.\n· Alles steht in einem Block: Strg+C kopiert den ganzen Text.\n· Der Text wird nur angezeigt; was du kopierst und wohin, entscheidest du."},
     en={"AI export","The AI export sums up a period of your data as text you can give to an AI of your choice, for example for farming tips.\n\n· You choose period and topics.\n· If you want, OmniView replaces the names of other players.\n· Choose “Chat” to paste the export into a chat. Your question adds to the message. If sending fails, create a fresh export with “Chat, short”. If your period is longer, OmniView takes the most recent part.\n· Everything is in one block: Ctrl+C copies the whole text.\n· The text is only shown; what you copy and where to is up to you."}},
    {id="settings",page="options",
     de={"Wichtige Einstellungen","Fast alles funktioniert ohne Einstellungen. Lohnend sind:\n\n· Optionen: Sprache, Farben, Fehlerbericht.\n· Aufzeichnung: Datentypen abschalten, die du nicht brauchst, und die Bewegungsrate.\n· HUD: Anzeigen fixieren, damit sie Klicks durchlassen.\n· Speicher: ab und zu ansehen, besonders bei langen Sitzungen ohne /reload."},
     en={"Important settings","Almost everything works without settings. Worth a look:\n\n· Options: language, colours, error report.\n· Recording: switch off data types you do not need, and the movement rate.\n· HUD: lock displays so clicks pass through.\n· Storage: check it now and then, especially in long sessions without /reload."}},
    {id="problems",page="options",
     de={"Wenn etwas nicht stimmt","· Werte fehlen: Prüfe unter „Aufzeichnung“, ob der Typ an ist. Ältere Daten liegen eventuell im Archiv des Companions.\n· Neue Daten erscheinen erst nach /reload in der Datei, im Spiel aber sofort.\n· Ruckler: Schalte OmniView in der Add-on-Liste aus und vergleiche an derselben Stelle. Ruckelt es dann genauso, liegt es nicht an OmniView. Sonst auf der Seite „Aufzeichnung“ auf „Leistung“ klicken: Dort steht alles, was Rechenzeit kostet, das Teuerste zuerst.\n· Fehlerbericht: Unter „Optionen“ einen Bericht ohne Namen erstellen und kopieren oder an den Companion übergeben."},
     en={"When something is off","· Values missing: check under \"Recording\" that the type is on. Older data may be in the Companion's archive.\n· New data reaches the file only after /reload, but shows in the game at once.\n· Stutter: switch OmniView off in the add-on list and compare in the same place. If it stutters just the same, OmniView is not the cause. Otherwise click \"Performance\" on the \"Recording\" page: it lists everything that costs computing time, the most expensive first.\n· Error report: under \"Options\" create a report without names and copy it or hand it to the Companion."}},
}

H.SECTIONS={what="start",start="start",tour="start",lessons="start",look="use",tables="use",recording="data",storage="data",companion="data",where="data",combatlog="data",export="data",settings="data",problems="data"}
local function topicText(topic)
    return topic[lang()=="en" and "en" or "de"]
end
local function pageName(id)
    local page=S.pages[id]
    return page and T(page.label) or id
end

function H.Select(view,id)
    local topic
    for _,t in ipairs(H.TOPICS) do if t.id==id then topic=t end end
    topic=topic or H.TOPICS[1]
    view.topic=topic.id
    OmniViewDB.ui=type(OmniViewDB.ui)=="table" and OmniViewDB.ui or {}
    OmniViewDB.ui.helpTopic=topic.id
    for i,b in ipairs(view.buttons) do b:SetLabel((b.id==topic.id and "» " or "")..topicText(H.TOPICS[i])[1]) end
    local text=topicText(topic)
    view.title:SetText(text[1])
    local A=ns.UI.AIHelp
    local body=text[2]
    if A then
        body=body:gsub("%%QUESTIONS%%",function() return A.questionText() end):gsub("%%MISSING%%",function() return A.missingText() end)
    end
    view.body:SetText(body)
    view.prompts:SetShown(topic.prompt and A~=nil)
    view.link:SetShown(topic.id=="companion" or topic.id=="where")
    if topic.id=="lessons" then
        view.open:SetLabel(T("HELP_LESSONS")); view.open:Show()
    elseif topic.id=="tour" then
        view.open:SetLabel(T("TOUR_START")); view.open:Show()
    elseif topic.guide then
        view.open:SetLabel(T("HELP_OPEN_GUIDE")); view.open:Show()
    elseif topic.page and S.pages[topic.page] then
        view.open:SetLabel(T("HELP_OPEN",pageName(topic.page)))
        view.open:Show()
    else
        view.open:Hide()
    end
end

local function build(view)
    local Theme=ns.Theme
    local eyebrow=Theme.CreateText(view,"GameFontNormalSmall","accent")
    eyebrow:SetPoint("TOPLEFT",2,-4)
    eyebrow:SetText(T("HELP_EYEBROW"))
    local intro=Theme.CreateText(view,"GameFontHighlightSmall","muted")
    intro:SetPoint("TOPLEFT",eyebrow,"BOTTOMLEFT",0,-4); intro:SetPoint("RIGHT",0,0); intro:SetJustifyH("LEFT")
    intro:SetText(T("HELP_INTRO"))
    view.buttons={}
    -- QA-094: the list in groups, the AI block right after the first steps; it scrolls on small windows
    local scroll=CreateFrame("ScrollFrame",nil,view,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",0,-48); scroll:SetPoint("BOTTOMLEFT",0,0); scroll:SetWidth(208)
    local list=CreateFrame("Frame",nil,scroll)
    list:SetSize(206,10); scroll:SetScrollChild(list)
    view.list=scroll
    local y,section=0,nil
    for _,topic in ipairs(H.TOPICS) do
        local group=topic.section or H.SECTIONS[topic.id] or "use"
        if group~=section then
            section=group
            local head=Theme.CreateText(list,"GameFontNormalSmall",group=="ai" and "accent" or "muted")
            head:SetPoint("TOPLEFT",2,-y-(y>0 and 8 or 0)); head:SetText(T("HELP_SEC_"..group))
            y=y+18+(y>0 and 8 or 0)
        end
        local b=Theme.CreateButton(list,topicText(topic)[1],204,22,"default",function() H.Select(view,topic.id) end)
        b.id=topic.id
        Theme.SetTip(b,T("TIP_HELP_TOPIC"))
        b:SetPoint("TOPLEFT",0,-y)
        y=y+24
        view.buttons[#view.buttons+1]=b
    end
    list:SetHeight(y)
    local card=Theme.CreateCard(view)
    card:SetPoint("TOPLEFT",238,-48); card:SetPoint("BOTTOMRIGHT",0,0)
    view.card=card
    local title=Theme.CreateText(card,"GameFontNormalLarge","text")
    title:SetPoint("TOPLEFT",14,-12); title:SetPoint("RIGHT",-14,0); title:SetJustifyH("LEFT")
    view.title=title
    local body=Theme.CreateScrollText(card,nil,"GameFontHighlight")
    body:SetPoint("TOPLEFT",8,-40); body:SetPoint("BOTTOMRIGHT",-8,44)
    view.body=body
    local open=Theme.CreateButton(card,"",240,24,"primary",function()
        if view.topic=="lessons" then ns.UI.Lessons.Open(); return end
        if view.topic=="tour" then ns.UI.Tour.Start(); return end
        for _,t in ipairs(H.TOPICS) do if t.id==view.topic and t.guide then S.OpenAIGuide(); return end end
        for _,t in ipairs(H.TOPICS) do if t.id==view.topic and t.page then S.Select(t.page) end end
    end)
    open:SetPoint("BOTTOMLEFT",12,12)
    view.open=open
    view.prompts=Theme.CreateButton(card,T("HELP_PROMPTS"),200,24,"default",function()
        if ns.UI.CopyWindow and ns.UI.CopyWindow.ShowText then ns.UI.CopyWindow:ShowText(ns.UI.AIHelp.prompt(view.topic),T("HELP_PROMPTS")) end
    end)
    view.prompts:SetPoint("LEFT",open,"RIGHT",8,0)
    -- QA-075: the way to the download stands where the Companion is explained
    view.link=Theme.CreateButton(card,T("HELP_LINK"),200,24,"default",function()
        if ns.UI.CopyWindow and ns.UI.CopyWindow.ShowText then ns.UI.CopyWindow:ShowText(ns.constants.COMPANION_URL or "",T("HELP_LINK")) end
    end)
    view.link:SetPoint("LEFT",open,"RIGHT",8,0)
end
local function refresh(view)
    local ui=type(OmniViewDB)=="table" and type(OmniViewDB.ui)=="table" and OmniViewDB.ui or {}
    H.Select(view,view.topic or ui.helpTopic)
end
S.RegisterPage("help","NAV_HELP",build,refresh)
