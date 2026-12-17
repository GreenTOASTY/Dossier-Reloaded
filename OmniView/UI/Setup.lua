local _,ns=...
-- R4-80/R4-110/R4-132 (owner 13./14.12.2026): first setup. Step by step, with more explanation than the
-- Recording page: how explanations open, a recording profile, then the large areas one by one with their
-- storage need, the capital-city mode and a summary. Since 16.12.2026 (R4-140) the very first question is what
-- kind of player you are: it sets a fitting recording, and the end offers the matching page and lessons. Shown once when OmniView first opens; again from the
-- options. Every step changes the setting at once; closing keeps what was chosen so far.
local S=ns.UI.Standalone
local Setup={}
ns.UI.Setup=Setup

local TEXT={
    de={
        SETUP_TITLE="Ersteinrichtung",SETUP_STEP="Schritt %d von %d",
        SETUP_NEXT="Weiter",SETUP_BACK="Zurück",SETUP_DONE="Fertig",SETUP_SKIP="Später",SETUP_FINISH_PROFILE="Einrichtung abschließen",
        SETUP_CURRENT="Aktiv: %s · %s",
        SETUP_AGAIN="Ersteinrichtung starten",TIP_OPT_SETUP="Führt noch einmal Schritt für Schritt durch Erklärungen, Aufzeichnungsumfang und Städte.",
        SETUP_HOUR="etwa %s je Spielstunde",SETUP_HOUR_NONE="kaum Speicher",SETUP_HOUR_UNKNOWN="Speicherbedarf noch nicht gemessen",
        TIP_SETUP_TYPE="Stellt die Aufzeichnung passend ein und sortiert Lektionen und Beispiele danach. Jede Datenart bleibt einzeln änderbar.",TIP_SETUP_PAGE="Öffnet die Vorlagenseiten für deinen Spielstil mit Sitzungswerten und Verläufen.",
        SETUP_type_H="Willkommen bei OmniView",
        SETUP_type="OmniView schreibt mit, was du im Spiel erlebst, und macht daraus Zahlen, Diagramme und Karten. Auch deine KI kann damit arbeiten.\n\nZuerst: Was machst du am liebsten? Danach richten sich Aufzeichnung, Beispiele und Lektionen. Alles bleibt einzeln änderbar.",
        SETUP_T_mixed="Von allem etwas",
        SETUP_T_mixed_D="Zeichnet alles auf. Richtig, wenn du unsicher bist.",
        SETUP_T_farmer="Farmer",
        SETUP_T_farmer_D="Beute, Rohstoffe, Gold pro Stunde, gute Stellen.",
        SETUP_T_trader="Händler",
        SETUP_T_trader_D="Auktionshaus, Preise, Einnahmen und Ausgaben.",
        SETUP_T_pve="PvE und Leveln",
        SETUP_T_pve_D="Kämpfe, Bosse, Dungeons, Erfahrung, Quests.",
        SETUP_T_traveller="Reisender",
        SETUP_T_traveller_D="Wege, Gebiete, Entdeckungen, Geschwindigkeit.",
        SETUP_T_collector="Sammler",
        SETUP_T_collector_D="Sammlungen, Aussehen, Erfolge, Fundorte.",
        SETUP_T_pvp="Spieler gegen Spieler",
        SETUP_T_pvp_D="Schlachtfelder, Ehre, Duelle, Gegner.",
        SETUP_TYPE_NOW="Passend für: %s",
        SETUP_TYPE_WARN="Eine Auswahl ersetzt deine bisherigen Aufzeichnungseinstellungen.",
        SETUP_life_H="Charakter und Quests",
        SETUP_life="Was dein Charakter kann und tut, und was du für Quests erledigst.",
        SETUP_people_H="Andere Spieler, Meldungen, Add-ons",
        SETUP_people="Gruppe, Gilde und Chat, dazu Meldungen des Spiels und Daten anderer Add-ons. Alles bleibt auf deinem Rechner.",
        SETUP_END_PAGE="Vorlagenseite öffnen: %s",SETUP_END_MIXED="Alle sechs Vorlagenseiten öffnen",
        SETUP_END_LESSONS="Lektionen ansehen",
        SETUP_L_world_3="Dazu Kartenpunkte und Spieluhr.",
        SETUP_L_world_2="Dazu dein Weg, Flugpunkte, Ruhestein, Instanzsperren. Für Wegkarten, Strecke, Tempo.",
        SETUP_L_world_1="Nur Gebietswechsel und seltene Gegner, kein Weg. Für „Zeit je Gebiet“.",
        SETUP_L_world_0="Kein Weg, keine Gebiete.",
        SETUP_L_combat_3="Dazu Bedrohung und Zielmarkierungen.",
        SETUP_L_combat_2="Dazu gesehene Gegner und Spieler, letzter Schlag, Ausweichen, Duelle. Für „Wer hat mich getötet?“.",
        SETUP_L_combat_1="Kills, eigene Tode, Kämpfe, Bosse, Schlachtfelder, Ehre. Für „häufigste Gegner“.",
        SETUP_L_combat_0="Keine Kills, keine Kämpfe.",
        SETUP_L_items_3="Dazu Tooltips, Itembewertungen, Sammlungslisten. Braucht spürbar Platz.",
        SETUP_L_items_2="Dazu Tascheninhalt, Bank, Munition, Beuteort, Transmog. Für „Was ist mein Besitz wert?“.",
        SETUP_L_items_1="Beute mit Quelle, benutzte Gegenstände, Würfe, neu Gesammeltes.",
        SETUP_L_items_0="Keine Beute, keine Taschen.",
        SETUP_L_economy_3="Dazu gesehene Auktionsseiten. Für eigene Preisvergleiche.",
        SETUP_L_economy_2="Dazu jeder Gegenstand eines Geschäfts, Händlerangebote, Preise aus Preis-Add-ons.",
        SETUP_L_economy_1="Goldstand, jede Änderung mit Anlass, Auktionen, Post, Handel. Für „Gold pro Stunde“.",
        SETUP_L_economy_0="Kein Gold, keine Auktionen.",
        SETUP_L_character_3="Dazu Tastenbelegung, Aktionsleisten, Makros, Statistiken. Für „Zauber je Taste“.",
        SETUP_L_character_2="Dazu eigene Zauber, Auren, Abklingzeiten, Rezepte, Begleiter.",
        SETUP_L_character_1="Ausrüstung, Talente, Erfahrung, Spielzeit, Erfolge.",
        SETUP_L_character_0="Nichts über deinen Charakter, auch keine Erfahrung.",
        SETUP_L_quests_3="Dazu Gespräche mit NPCs und Lehrerangebote.",
        SETUP_L_quests_2="Dazu jedes Questziel und die Questtexte.",
        SETUP_L_quests_1="Angenommen, abgegeben, abgebrochen, Belohnung.",
        SETUP_L_quests_0="Keine Quests.",
        SETUP_L_social_3="Dazu Gilden- und Freundesliste, /wer, Ausrüstung angesehener Spieler, Herstellungsmeldungen.",
        SETUP_L_social_2="Dazu Chat, Gildennachrichten, Anfragen, Talente angesehener Spieler.",
        SETUP_L_social_1="Gruppenmitglieder und eigene Gilde.",
        SETUP_L_social_0="Nichts über andere Spieler.",
        SETUP_L_notices_3="Systemmeldungen des Spiels.",
        SETUP_L_notices_0="Keine Systemmeldungen.",
        SETUP_L_addons_3="Installierte Add-ons und Daten, die sie anbieten.",
        SETUP_L_addons_0="Keine Daten anderer Add-ons.",
        SETUP_WELCOME_H="Erklärungen",
        SETUP_WELCOME="Fast jeder Knopf und Eintrag hat eine kurze Erklärung. Wie soll sie aufgehen?",
        SETUP_PROFILE_H="Wie viel soll OmniView aufzeichnen?",
        SETUP_PROFILE="Die Stufen gelten innerhalb deines gewählten Spielertyps. Unten siehst du die Quellen und kannst sie einzeln ändern. Die Größen sind gemessene Durchschnittswerte je Spielstunde. Ältere Daten packt OmniView zusammen, sie brauchen dann deutlich weniger.",
        SETUP_TIER_complete="Alle Quellen für diesen Spielertyp.",SETUP_TIER_detailed="Wichtige und detaillierte Quellen für diesen Spielertyp.",SETUP_TIER_compact="Grundlagen und die wichtigsten Verläufe für diesen Spielertyp.",
        SETUP_ai_H="Mit KI bauen und auswerten",SETUP_ai="Anzeigen im Spiel: Beschreibe deiner KI, was du sehen willst. Gib ihr die OmniView-Spezifikation und füge ihre Antwort über Importieren ein.\n\nAuswertung außerhalb des Spiels: Erstelle unter KI-Export einen Text oder mit dem Companion eine Datei. Lade sie bei deiner KI hoch und stelle deine Frage.",
        SETUP_AI_BUILD="Anzeigen mit KI bauen",SETUP_AI_ANALYZE="KI-Auswertung erklärt",TIP_SETUP_AI_BUILD="Öffnet die Anleitung: So beschreibt eine KI wie ChatGPT, Claude oder Gemini eine Anzeige, die du nur noch einfügst.",TIP_SETUP_AI_ANALYZE="Öffnet die Hilfe mit fertigen Fragen, die du zusammen mit deinem Export an eine KI schicken kannst.",
        SETUP_OUT_H="Das kannst du mit deiner Auswahl auswerten:",SETUP_OUT_yes="Möglich",SETUP_OUT_part="Nur teilweise möglich. Ausgeschaltet: %s",SETUP_OUT_no="Nicht möglich. Ausgeschaltet: %s",SETUP_OUT_HINT="%d möglich, %d eingeschränkt, %d nicht möglich. Fahre über eine Zeile, um zu sehen, was fehlt.",SETUP_TIER_LOSS="Damit nicht oder nur teilweise möglich:",SETUP_TIER_ALL="Damit sind alle Auswertungen auf der letzten Seite möglich.",SETUP_LOG_BYTES="Externes WoW-Kampflog: %s Originaldaten an %d erfassten Tagen.",SETUP_LOG_UNKNOWN="Externes WoW-Kampflog: noch keine Größenmessung aus dem Companion.",SETUP_LOG_NEEDED="Schaden nach Fähigkeit und Einzeltreffer brauchen das WoW-Kampflog und die Aufbereitung durch den Companion.",
        SETUP_CHECK_1="Gold: Einnahmen und Ausgaben",SETUP_CHECK_2="Welche Gegner sich lohnen",SETUP_CHECK_3="Auktionen und Gebühren",SETUP_CHECK_4="Woran du gestorben bist",SETUP_CHECK_5="Laufwege und Farmrouten",SETUP_CHECK_6="Wie du deine Zeit verbringst",SETUP_CHECK_7="Ungenutzte Zauber",SETUP_CHECK_8="Beste Tage und Uhrzeiten",SETUP_CHECK_9="Begegnungen mit Gegnern",SETUP_CHECK_10="Volle Taschen und Händlerwege",SETUP_CHECK_11="Sammeln und Quests im Vergleich",SETUP_CHECK_12="Spielabend als Geschichte",
        SETUP_P_complete="Alles",SETUP_P_complete_D="Jedes Detail, das Add-ons erfassen dürfen. Für große Festplatten und lange Auswertungen.",
        SETUP_P_detailed="Detailliert",SETUP_P_detailed_D="Spielverlauf ohne Rohereignisse und Rohabfragen. Fünf Wegpunkte je Sekunde.",
        SETUP_P_compact="Das Wichtigste",SETUP_P_compact_D="Kills, Gold, Beute, Quests und ein Wegpunkt je Sekunde.",
        SETUP_P_minimal="Nur Technik",SETUP_P_minimal_D="Nur notwendige Rahmendaten, etwa Sitzungszeiten.",
        SETUP_LEVEL_3="Alles",SETUP_LEVEL_2="Detailliert",SETUP_LEVEL_1="Das Wichtigste",SETUP_LEVEL_0="Nichts",
        SETUP_LEVEL_MIXED="Benutzerdefiniert",
        SETUP_world_H="Bewegung und Welt",
        SETUP_world="Der Abtastregler entscheidet, wie groß deine Wegaufzeichnung wird. Die Stufen kommen mit unterschiedlichen Weltereignissen. Bei ähnlichen Größen bleibt der Weg meist der größte Anteil.",
        SETUP_MOVE="Wie oft deine Position gespeichert wird. Öfter heißt genauere Wege und mehr Platz.",
        SETUP_combat_H="Kampf",
        SETUP_combat="OmniView erfasst Kills, Gegner, Buffs und PvP im Journal. WoW schreibt detaillierte Treffer und Heilung in ein separates Kampflog, das der Companion aufbereitet. Die Schätzung unten gilt für das Journal. Die Kampflog-Datei hängt von der Anzahl der Treffer ab.",
        SETUP_items_H="Gegenstände",
        SETUP_items="Taschen, Bank, Beute, Herstellen und Sammlung.",
        SETUP_economy_H="Wirtschaft",
        SETUP_economy="Gold, Händler, Auktionshaus, Post und Handel. Die Grundlage für jede Gold-Auswertung.",
        SETUP_city_H="Hauptstädte",
        SETUP_city="In einer vollen Hauptstadt stehen hundert und mehr Spieler um dich. Jeden einzelnen abzufragen kostet Rechenzeit und kann das Spiel bremsen.\n\n„Sparsam“ lässt dort Sichtungen anderer Spieler und Kreaturen über Namensplaketten aus. Es fehlt dann nur, wer in der Stadt herumstand. Dein Charakter, dein Ziel, Gold, Auktionshaus, Post und Chat werden weiter erfasst.\n\nÜberall sonst, auch in Schlachtfeldern und Schlachtzügen, gilt deine normale Einstellung. Jede Abfrage einzeln, für Städte und für draußen, findest du später unter „Aufzeichnung“.",
        SETUP_end_H="Fertig eingerichtet",
        SETUP_end="So zeichnet OmniView jetzt auf: %s.\n\nÄndern kannst du das jederzeit auf der Seite „Aufzeichnung“ und unter „Optionen“ (diese Einrichtung erneut).\n\nWas möchtest du als Nächstes?",
        SETUP_TRIGGER_hover="Maus kurz ruhig halten",SETUP_TRIGGER_middle="Mittlere Maustaste drücken",
        SETUP_SAMPLE="Hier ausprobieren",
        SETUP_SAMPLE_hover="Halte die Maus kurz auf „Hier ausprobieren“.",
        SETUP_SAMPLE_middle="Drücke auf „Hier ausprobieren“ die mittlere Maustaste.",
        SETUP_SAMPLE_TIP="So sieht eine Erklärung in OmniView aus. Sie hilft dir bei Knöpfen und Einträgen.",
    },
    en={
        SETUP_TITLE="First setup",SETUP_STEP="Step %d of %d",
        SETUP_NEXT="Next",SETUP_BACK="Back",SETUP_DONE="Done",SETUP_SKIP="Later",SETUP_FINISH_PROFILE="Finish setup",
        SETUP_CURRENT="Active: %s · %s",
        SETUP_AGAIN="Run first setup",TIP_OPT_SETUP="Walks you through explanations, recording scope and cities again, step by step.",
        SETUP_HOUR="about %s per hour of play",SETUP_HOUR_NONE="hardly any storage",SETUP_HOUR_UNKNOWN="storage need not measured yet",
        TIP_SETUP_TYPE="Sets the recording to match and sorts lessons and examples accordingly. Every kind of data can still be changed on its own.",TIP_SETUP_PAGE="Opens starter pages for your play style with session values and history.",
        SETUP_type_H="Welcome to OmniView",
        SETUP_type="OmniView records what you experience in the game and turns it into numbers, charts and maps. Your AI can work with it too.\n\nFirst: what do you like doing most? Recording, examples and lessons follow your choice. Every part stays adjustable.",
        SETUP_T_mixed="A bit of everything",
        SETUP_T_mixed_D="Records everything. Right if you are unsure.",
        SETUP_T_farmer="Farmer",
        SETUP_T_farmer_D="Loot, resources, gold per hour, good spots.",
        SETUP_T_trader="Trader",
        SETUP_T_trader_D="Auction house, prices, income and expenses.",
        SETUP_T_pve="PvE and levelling",
        SETUP_T_pve_D="Fights, bosses, dungeons, experience, quests.",
        SETUP_T_traveller="Traveller",
        SETUP_T_traveller_D="Trails, zones, discoveries, speed.",
        SETUP_T_collector="Collector",
        SETUP_T_collector_D="Collections, appearances, achievements, where things were found.",
        SETUP_T_pvp="Player versus player",
        SETUP_T_pvp_D="Battlegrounds, honor, duels, opponents.",
        SETUP_TYPE_NOW="Fits: %s",
        SETUP_TYPE_WARN="A choice replaces your current recording settings.",
        SETUP_life_H="Character and quests",
        SETUP_life="What your character can do and does, and what you do for quests.",
        SETUP_people_H="Other players, messages, add-ons",
        SETUP_people="Group, guild and chat, plus messages of the game and data of other add-ons. Everything stays on your computer.",
        SETUP_END_PAGE="Open starter page: %s",SETUP_END_MIXED="Open all six starter pages",
        SETUP_END_LESSONS="Show the lessons",
        SETUP_L_world_3="Adds map points and the game clock.",
        SETUP_L_world_2="Adds your trail, flight points, hearthstone, instance locks. For trail maps, distance, speed.",
        SETUP_L_world_1="Only zone changes and rare enemies, no trail. For \"time by zone\".",
        SETUP_L_world_0="No trail, no zones.",
        SETUP_L_combat_3="Adds threat and target markers.",
        SETUP_L_combat_2="Adds enemies and players seen, killing blows, dodges, duels. For \"Who killed me?\".",
        SETUP_L_combat_1="Kills, own deaths, fights, bosses, battlegrounds, honor. For \"most frequent enemies\".",
        SETUP_L_combat_0="No kills, no fights.",
        SETUP_L_items_3="Adds tooltips, item ratings, collection lists. Takes noticeable space.",
        SETUP_L_items_2="Adds bags, bank, ammunition, loot places, transmog. For \"What are my items worth?\".",
        SETUP_L_items_1="Loot with its source, items used, rolls, newly collected things.",
        SETUP_L_items_0="No loot, no bags.",
        SETUP_L_economy_3="Adds auction pages you looked at. For your own price comparison.",
        SETUP_L_economy_2="Adds every item of a deal, merchant offers, prices from price add-ons.",
        SETUP_L_economy_1="Balance, every change with its cause, auctions, mail, trade. For \"gold per hour\".",
        SETUP_L_economy_0="No money, no auctions.",
        SETUP_L_character_3="Adds key bindings, action bars, macros, statistics. For \"casts by key\".",
        SETUP_L_character_2="Adds own casts, auras, cooldowns, recipes, pets.",
        SETUP_L_character_1="Gear, talents, experience, played time, achievements.",
        SETUP_L_character_0="Nothing about your character, not even experience.",
        SETUP_L_quests_3="Adds talks with NPCs and trainer offers.",
        SETUP_L_quests_2="Adds every quest objective and the quest texts.",
        SETUP_L_quests_1="Accepted, turned in, abandoned, rewards.",
        SETUP_L_quests_0="No quests.",
        SETUP_L_social_3="Adds guild and friends list, /who, gear of inspected players, crafting messages.",
        SETUP_L_social_2="Adds chat, guild messages, requests, talents of inspected players.",
        SETUP_L_social_1="Group members and own guild.",
        SETUP_L_social_0="Nothing about other players.",
        SETUP_L_notices_3="System messages of the game.",
        SETUP_L_notices_0="No system messages.",
        SETUP_L_addons_3="Installed add-ons and data they offer.",
        SETUP_L_addons_0="No data of other add-ons.",
        SETUP_WELCOME_H="Explanations",
        SETUP_WELCOME="Almost every button and entry has a short explanation. How should it open?",
        SETUP_PROFILE_H="How much should OmniView record?",
        SETUP_PROFILE="Each level applies to the play style you chose. The list shows the sources and lets you change them individually. Sizes are measured averages per hour of play. OmniView packs older data, which then needs much less.",
        SETUP_TIER_complete="All sources for this play style.",SETUP_TIER_detailed="Essential and detailed sources for this play style.",SETUP_TIER_compact="Basics and key activity for this play style.",
        SETUP_ai_H="Build and analyze with AI",SETUP_ai="In-game displays: Tell your AI what you want to see. Give it the OmniView specification and paste its answer into Import.\n\nAnalysis outside the game: Create text with AI Export or a file with the Companion. Upload it to your AI and ask a question.",
        SETUP_AI_BUILD="Build displays with AI",SETUP_AI_ANALYZE="How to analyze with AI",TIP_SETUP_AI_BUILD="Opens the guide: how an AI like ChatGPT, Claude or Gemini describes a display that you only paste in.",TIP_SETUP_AI_ANALYZE="Opens the help with ready questions you can send to an AI together with your export.",
        SETUP_OUT_H="What you can analyze with your selection:",SETUP_OUT_yes="Possible",SETUP_OUT_part="Only partly possible. Switched off: %s",SETUP_OUT_no="Not possible. Switched off: %s",SETUP_OUT_HINT="%d possible, %d limited, %d not possible. Hover over a line to see what is missing.",SETUP_TIER_LOSS="Not or only partly possible with this level:",SETUP_TIER_ALL="Every analysis on the last page is possible with this level.",SETUP_LOG_BYTES="Separate WoW combat log: %s of original data across %d recorded days.",SETUP_LOG_UNKNOWN="Separate WoW combat log: no size measurement from the Companion yet.",SETUP_LOG_NEEDED="Damage by ability and individual hits need the WoW combat log and processing by the Companion.",
        SETUP_CHECK_1="Gold: income and expenses",SETUP_CHECK_2="Which enemies are worth it",SETUP_CHECK_3="Auctions and fees",SETUP_CHECK_4="What you died of",SETUP_CHECK_5="Trails and farming routes",SETUP_CHECK_6="How you spend your time",SETUP_CHECK_7="Unused spells",SETUP_CHECK_8="Best days and hours",SETUP_CHECK_9="Encounters with enemy players",SETUP_CHECK_10="Full bags and merchant trips",SETUP_CHECK_11="Gathering compared to quests",SETUP_CHECK_12="An evening of play as a story",
        SETUP_P_complete="Everything",SETUP_P_complete_D="Every detail add-ons may capture. For large disks and long analyses.",
        SETUP_P_detailed="Detailed",SETUP_P_detailed_D="Gameplay history without raw events and queries. Five position samples per second.",
        SETUP_P_compact="The essentials",SETUP_P_compact_D="Kills, money, loot, quests and one position sample per second.",
        SETUP_P_minimal="Technical only",SETUP_P_minimal_D="Only required metadata, such as session times.",
        SETUP_LEVEL_3="Everything",SETUP_LEVEL_2="Detailed",SETUP_LEVEL_1="The essentials",SETUP_LEVEL_0="Nothing",
        SETUP_LEVEL_MIXED="Custom",
        SETUP_world_H="Movement and world",
        SETUP_world="The sampling slider determines the size of your recorded trail. The levels include different world events. When their sizes are similar, trail data usually makes up the largest share.",
        SETUP_MOVE="How often your position is saved. More often means more precise trails and more storage.",
        SETUP_combat_H="Combat",
        SETUP_combat="OmniView records kills, enemies, buffs and PvP in its journal. WoW writes detailed hits and healing to a separate log that the Companion processes. The estimate below covers the journal. Combat log size depends on the number of hits.",
        SETUP_items_H="Items",
        SETUP_items="Bags, bank, loot, crafting and collections.",
        SETUP_economy_H="Economy",
        SETUP_economy="Money, merchants, auction house, mail and trade. The base of every gold analysis.",
        SETUP_city_H="Capital cities",
        SETUP_city="In a busy capital city a hundred players and more stand around you. Asking about every one of them costs computing time and can slow the game down.\n\nLight omits sightings of other players and creatures by nameplate there. All that is missing then is who was standing around in the city. Your character, your target, money, auction house, mail and chat are still recorded.\n\nEverywhere else, including battlegrounds and raids, your normal setting applies. Every query on its own, for cities and for outside, is found later under \"Recording\".",
        SETUP_end_H="All set",
        SETUP_end="OmniView now records like this: %s.\n\nYou can change it any time on the \"Recording\" page and under \"Options\" (this setup again).\n\nWhat would you like to do next?",
        SETUP_TRIGGER_hover="Keep the mouse still briefly",SETUP_TRIGGER_middle="Press the middle mouse button",
        SETUP_SAMPLE="Try it here",
        SETUP_SAMPLE_hover="Keep the pointer still over “Try it here”.",
        SETUP_SAMPLE_middle="Press the middle mouse button over “Try it here”.",
        SETUP_SAMPLE_TIP="This is what a tooltip looks like in OmniView. It explains buttons and entries.",
    },
}
local L=ns.Locale
for lang,list in pairs(TEXT) do
    L.TEXT[lang]=L.TEXT[lang] or {}
    for k,v in pairs(list) do L.TEXT[lang][k]=v end
end
local function T(key,...) return L.get(key,...) end

Setup.GROUPS={life={"character","quests"},people={"social","notices","addons"}}
Setup.STEPS={"type","welcome","profile","world","combat","items","economy","life","people","city","ai","end"}

local function ui()
    if type(OmniViewDB)~="table" then return {} end
    OmniViewDB.ui=type(OmniViewDB.ui)=="table" and OmniViewDB.ui or {}
    return OmniViewDB.ui
end
function Setup.done() return ui().setupDone==true end
function Setup.markDone() ui().setupDone=true end

local function hourText(bytes)
    if bytes==nil then return T("SETUP_HOUR_UNKNOWN") end
    if bytes<1024 then return T("SETUP_HOUR_NONE") end
    return T("SETUP_HOUR",L.bytes(bytes))
end
Setup.hourText=hourText
-- Estimated bytes per active hour for a profile or for the current settings (profile nil).
function Setup.estimate(profile) return ns.Recording.estimate(profile) end

-- QA-069: one line per level: what it stores on top of the level below, what it is good for and what it needs
local function levelRows(parent,category,y,onChange)
    local R,Th=ns.Recording,ns.Theme
    local list={chips={},hours={}}
    for i,level in ipairs(R.levelsOf(category)) do
        local top=y-(i-1)*44
        local b=S.Chip(parent,T("SETUP_LEVEL_"..level),function()
            R.applyCategoryLevel(category,level)
            if onChange then onChange() end
        end,124)
        b:SetPoint("TOPLEFT",parent,"TOPLEFT",20,top)
        b.level=level
        local d=Th.CreateText(parent,"GameFontHighlightSmall","text")
        d:SetPoint("TOPLEFT",parent,"TOPLEFT",154,top); d:SetPoint("RIGHT",-20,0); d:SetJustifyH("LEFT")
        d:SetText(T("SETUP_L_"..category.."_"..level))
        local h=Th.CreateText(parent,"GameFontHighlightSmall","good")
        h:SetPoint("TOPLEFT",d,"BOTTOMLEFT",0,-2)
        list.chips[i],list.hours[i]=b,h
    end
    function list:Refresh()
        local current=R.categoryLevel(category)
        local active
        for _,b in ipairs(self.chips) do if current and not active and b.level<=current then active=b end end
        for i,b in ipairs(self.chips) do
            b:SetActive(b==active)
            self.hours[i]:SetText(b.level==0 and "" or hourText(R.levelRate(category,b.level)))
        end
    end
    return list
end
-- the recording in words: the kind of player while it still fits, else the profile, else "custom"
local function currentName()
    local R=ns.Recording
    local profile=R.profile()
    local kind,fits=R.playerType()
    if fits and kind~="mixed" then return T("SETUP_TYPE_NOW",T("SETUP_T_"..kind)) end
    return T(profile and "SETUP_P_"..profile or "SETUP_LEVEL_MIXED")
end

-- "yes", "part" or "no" for example question i, plus the names of the missing sources.
-- off (optional): the types a level would leave out
function Setup.outcome(i,off)
    local A=ns.UI.AIHelp
    local needs=A.QUESTIONS[i].needs
    local missing=A.missing(needs,off)
    return #missing==0 and "yes" or #missing<#needs and "part" or "no",missing
end
-- What a level can no longer answer, as explanation of its button
function Setup.tierTip(kind,tier)
    local off=ns.Recording.typeProfileOff(kind,tier)
    local out={}
    for i=1,#ns.UI.AIHelp.QUESTIONS do
        if Setup.outcome(i,off)~="yes" then out[#out+1]="· "..T("SETUP_CHECK_"..i) end
    end
    if #out==0 then return T("SETUP_TIER_ALL") end
    return T("SETUP_TIER_LOSS").."\n"..table.concat(out,"\n")
end

local function build()
    local Th=ns.Theme
    local w=Th.CreateWindow("OmniViewSetup",600,640)
    w:SetFrameStrata("DIALOG")
    w.header=Th.CreateHeader(w,"OmniView",T("SETUP_TITLE"))
    if w.header.close then w.header.close:SetScript("OnClick",function() Setup.Close() end) end
    w.header.logo:Hide(); w.header.title:Hide(); w.header.version:Hide(); w.header.subtitle:Hide()
    local wordmark=w.header:CreateTexture(nil,"ARTWORK")
    wordmark:SetTexture(Th.WordmarkPath())
    wordmark:SetSize(144,36)
    wordmark:SetPoint("CENTER")
    w.header.wordmark=wordmark
    w.language=Th.CreateButton(w.header,T("LANGUAGE",T("LANG_"..L.choice())),132,22,"default",function()
        L.cycle()
        S.Rebuild()
    end)
    w.language:SetPoint("RIGHT",w.header,"RIGHT",-38,0)
    Th.SetTip(w.language,T("TIP_OPT_LANG"))
    local top=-Th.HEADER_HEIGHT-14
    w.step=Th.CreateText(w,"GameFontHighlightSmall","muted")
    w.step:SetPoint("TOPRIGHT",-20,top)
    w.title=Th.CreateText(w,"GameFontNormalLarge","accent")
    w.title:SetPoint("TOPLEFT",20,top); w.title:SetPoint("RIGHT",w.step,"LEFT",-10,0); w.title:SetJustifyH("LEFT")
    w.body=Th.CreateText(w,"GameFontHighlight","text")
    w.body:SetPoint("TOPLEFT",20,top-28); w.body:SetPoint("RIGHT",-20,0); w.body:SetJustifyH("LEFT")
    w.pages={}
    w.back=Th.CreateButton(w,T("SETUP_BACK"),120,26,"default",function() Setup.Go(w.index-1) end)
    w.back:SetPoint("BOTTOMLEFT",20,16)
    w.skip=Th.CreateButton(w,T("SETUP_SKIP"),120,26,"ghost",function() Setup.Close() end)
    w.skip:SetPoint("LEFT",w.back,"RIGHT",8,0)
    w.next=Th.CreateButton(w,T("SETUP_NEXT"),160,26,"primary",function()
        if w.index>=#Setup.STEPS then Setup.Finish() else Setup.Go(w.index+1) end
    end)
    w.next:SetPoint("BOTTOMRIGHT",-20,16)
    w.finishProfile=Th.CreateButton(w,T("SETUP_FINISH_PROFILE"),192,26,"default",function() Setup.Go(#Setup.STEPS) end)
    w.finishProfile:SetPoint("LEFT",w.back,"RIGHT",8,0)
    -- every page is a frame below the text; its y offset follows the text height
    local function page(id)
        local p=CreateFrame("Frame",nil,w)
        p:SetPoint("LEFT",0,0); p:SetPoint("RIGHT",0,0); p:SetPoint("BOTTOM",0,52)
        p:Hide()
        w.pages[id]=p
        return p
    end
    local R=ns.Recording
    -- R4-140: the kind of player
    do
        local p=page("type")
        p.rows={}
        for i,t in ipairs(R.PLAYER_TYPES) do
            local y=-4-(i-1)*40
            local b=S.Chip(p,T("SETUP_T_"..t.id),function() R.applyPlayerType(t.id); p:Refresh() end,170)
            b:SetPoint("TOPLEFT",20,y); b.id=t.id
            Th.SetTip(b,T("TIP_SETUP_TYPE"))
            local d=Th.CreateText(p,"GameFontHighlightSmall","text")
            d:SetPoint("TOPLEFT",p,"TOPLEFT",200,y); d:SetPoint("RIGHT",-20,0); d:SetJustifyH("LEFT")
            d:SetText(T("SETUP_T_"..t.id.."_D"))
            local h=Th.CreateText(p,"GameFontHighlightSmall","good")
            h:SetPoint("TOPLEFT",d,"BOTTOMLEFT",0,-2)
            p.rows[i]={button=b,desc=d,hour=h,id=t.id}
        end
        p.warn=Th.CreateText(p,"GameFontHighlightSmall","muted")
        p.warn:SetPoint("TOPLEFT",20,-8-#R.PLAYER_TYPES*40); p.warn:SetPoint("RIGHT",-20,0); p.warn:SetJustifyH("LEFT")
        p.warn:SetText(T("SETUP_TYPE_WARN"))
        function p:Refresh()
            local chosen=R.playerType()
            for _,row in ipairs(self.rows) do
                row.button:SetActive(row.id==chosen)
                row.hour:SetText(hourText(R.typeEstimate(row.id)))
            end
        end
    end
    -- welcome: how explanations open
    do
        local p=page("welcome")
        p.chips={}
        for i,v in ipairs(Th.TIP_TRIGGERS) do
            local b=S.Chip(p,T("SETUP_TRIGGER_"..v),function() Th.SetTipTrigger(v); p:Refresh() end,250)
            b:SetPoint("TOPLEFT",20+(i-1)*258,-4); b.value=v
            p.chips[i]=b
        end
        p.sample=S.Chip(p,T("SETUP_SAMPLE"),function() end,160)
        p.sample:SetPoint("TOPLEFT",20,-52)
        Th.SetTip(p.sample,T("SETUP_SAMPLE_TIP"))
        p.instruction=Th.CreateText(p,"GameFontHighlightSmall","muted")
        p.instruction:SetPoint("LEFT",p.sample,"RIGHT",10,0)
        p.instruction:SetPoint("RIGHT",-20,0)
        function p:Refresh()
            local mode=Th.TipTrigger()
            for _,b in ipairs(self.chips) do b:SetActive(b.value==mode) end
            self.instruction:SetText(T("SETUP_SAMPLE_"..mode))
        end
    end
    -- profile
    do
        local p=page("profile")
        p.rows={}
        for i,id in ipairs(R.TYPE_PROFILES) do
            local b=S.Chip(p,T("SETUP_P_"..id),function() R.applyTypeProfile(R.playerType(),id); p:Refresh() end,150)
            b:SetPoint("TOPLEFT",20,-4-(i-1)*44); b.id=id
            local d=Th.CreateText(p,"GameFontHighlightSmall","muted")
            d:SetPoint("TOPLEFT",b,"TOPRIGHT",10,0); d:SetPoint("RIGHT",-20,0); d:SetJustifyH("LEFT")
            local h=Th.CreateText(p,"GameFontHighlightSmall","good")
            h:SetPoint("TOPLEFT",d,"BOTTOMLEFT",0,-2)
            local bar=p:CreateTexture(nil,"ARTWORK")
            bar:SetColorTexture(Th.Color("accent"))
            bar:SetHeight(3)
            bar:SetPoint("BOTTOMLEFT",h,"BOTTOMLEFT",0,-5)
            p.rows[i]={button=b,desc=d,hour=h,bar=bar,id=id}
        end
        p.summary=Th.CreateText(p,"GameFontHighlightSmall","text")
        p.summary:SetPoint("TOPLEFT",20,-184)
        p.tree=ns.UI.Tree.Create(p,{
            state=function(node)
                if node.category then return R.categoryState(node.category) end
                if ns.Catalog.types[node.kind].essential then return "locked" end
                return R.state(node.kind) and "on" or "off"
            end,
            toggle=function(node)
                if node.category then
                    local state=R.categoryState(node.category)
                    if state=="locked" then return end
                    R.setCategory(node.category,state~="on")
                elseif not ns.Catalog.types[node.kind].essential then
                    R.set({node.kind},not R.own(node.kind))
                end
                p:RefreshSummary()
            end,
        })
        p.tree.box:SetPoint("TOPLEFT",20,-205)
        p.tree.box:SetPoint("BOTTOMRIGHT",-20,0)
        function p:RefreshSummary()
            local current=R.typeProfile(R.playerType())
            self.summary:SetText(T("SETUP_CURRENT",currentName(),hourText(Setup.estimate())))
            for _,r in ipairs(self.rows) do r.button:SetActive(r.id==current) end
        end
        function p:Refresh()
            self:RefreshSummary()
            self.tree:Refresh()
            local kind=R.playerType() or "mixed"
            local maximum=R.typeEstimate(kind,"complete") or 0
            for _,r in ipairs(self.rows) do
                local estimate=r.id=="complete" and maximum or R.typeEstimate(kind,r.id)
                r.desc:SetText(T("SETUP_TIER_"..r.id))
                Th.SetTip(r.button,Setup.tierTip(kind,r.id))
                r.hour:SetText(hourText(estimate))
                if estimate and maximum>0 then
                    r.bar:SetWidth(math.max(1,240*estimate/maximum))
                    r.bar:Show()
                else r.bar:Hide() end
            end
        end
    end
    -- one page per large area
    for _,category in ipairs({"world","combat","items","economy"}) do
        local p=page(category)
        p.row=levelRows(p,category,-4,function() p:Refresh() end)
        p.hour=Th.CreateText(p,"GameFontHighlightSmall","muted")
        p.hour:SetPoint("TOPLEFT",20,-8-#p.row.chips*44)
        if category=="combat" then
            p.logSize=Th.CreateText(p,"GameFontHighlightSmall","text")
            p.logSize:SetPoint("TOPLEFT",p.hour,"BOTTOMLEFT",0,-10)
            p.logSize:SetPoint("RIGHT",-20,0)
        elseif category=="world" then
            p.moveText=Th.CreateText(p,"GameFontHighlightSmall","text")
            p.moveText:SetPoint("TOPLEFT",20,-36-#p.row.chips*44); p.moveText:SetPoint("RIGHT",-20,0); p.moveText:SetJustifyH("LEFT")
            p.moveText:SetText(T("SETUP_MOVE"))
            p.move=S.MovementSlider(p,310,function() p:Refresh() end)
            p.move:SetPoint("TOPLEFT",20,-64-#p.row.chips*44)
        end
        function p:Refresh()
            self.row:Refresh()
            local level=R.categoryLevel(category)
            self.hour:SetText(T("SETUP_CURRENT",T("SETUP_LEVEL_"..(level or "MIXED")),hourText(R.categoryRate(category))))
            if category=="world" then self.move:Refresh() end
            if category=="combat" then
                local bytes,days=0,0
                local logs=ns.LogEvents and ns.LogEvents.days()
                for _,d in ipairs(logs or {}) do
                    if type(d.rawBytes)=="number" and d.rawBytes>=0 then bytes=bytes+d.rawBytes; days=days+1 end
                end
                self.logSize:SetText(days>0 and T("SETUP_LOG_BYTES",L.bytes(bytes),days) or T("SETUP_LOG_UNKNOWN"))
            end
        end
    end
    -- the smaller areas, two and three together
    for id,list in pairs(Setup.GROUPS) do
        local p=page(id)
        p.rows={}
        local y=-4
        for i,category in ipairs(list) do
            local name=Th.CreateText(p,"GameFontNormalSmall","accent")
            name:SetPoint("TOPLEFT",20,y)
            name:SetText(L.label(ns.Catalog.categories[category]))
            local row=levelRows(p,category,y-18,function() p:Refresh() end)
            row.category=category
            p.rows[i]=row
            y=y-26-#row.chips*44
        end
        function p:Refresh() for _,row in ipairs(self.rows) do row:Refresh() end end
    end
    -- capital cities (R4-121); answering here replaces the question in the city
    do
        local p=page("city")
        p.chips={}
        for i,v in ipairs({"light","full"}) do
            local b=S.Chip(p,T("REC_CITY_"..v.."_LONG"),function() R.setCityMode(v); R.markCityAsked(); p:Refresh() end,270)
            b:SetPoint("TOPLEFT",20+(i-1)*278,-4); b.value=v
            p.chips[i]=b
        end
        function p:Refresh() for _,b in ipairs(self.chips) do b:SetActive(R.cityChosen() and b.value==R.cityMode()) end end
    end
    do
        local p=page("ai")
        p.build=Th.CreateButton(p,T("SETUP_AI_BUILD"),230,26,"default",function()
            Setup.Close()
            S.OpenAIGuide()
        end)
        p.build:SetPoint("TOPLEFT",20,-8)
        p.analyze=Th.CreateButton(p,T("SETUP_AI_ANALYZE"),230,26,"default",function()
            Setup.Close()
            S.Show("help")
            ns.UI.Help.Select(S.views.help,"ai_ask")
        end)
        p.analyze:SetPoint("TOPLEFT",20,-42)
        Th.SetTip(p.build,T("TIP_SETUP_AI_BUILD")); Th.SetTip(p.analyze,T("TIP_SETUP_AI_ANALYZE"))
        function p:Refresh() end
    end
    do
        local p=page("end")
        -- R4-03: the tour is offered, never started on its own
        p.tour=Th.CreateButton(p,T("TOUR_START"),320,26,"default",function() Setup.Finish(); ns.UI.Tour.Start() end)
        p.tour:SetPoint("TOPLEFT",20,-68)
        p.make=Th.CreateButton(p,"",320,26,"default",function()
            Setup.Finish()
        end)
        p.make:SetPoint("TOPLEFT",20,-4)
        Th.SetTip(p.make,T("TIP_SETUP_PAGE"))
        p.lessons=Th.CreateButton(p,T("SETUP_END_LESSONS"),320,26,"default",function() Setup.Finish(); ns.UI.Lessons.Open() end)
        p.lessons:SetPoint("TOPLEFT",20,-36)
        -- QA-120: every example question with what the present selection allows
        p.outcomes=Th.CreateText(p,"GameFontHighlight","accent")
        p.outcomes:SetPoint("TOPLEFT",20,-108); p.outcomes:SetText(T("SETUP_OUT_H"))
        p.checks={}
        for i=1,#ns.UI.AIHelp.QUESTIONS do
            local f=CreateFrame("Frame",nil,p)
            f:SetSize(272,18)
            f:SetPoint("TOPLEFT",20+((i-1)%2)*282,-128-math.floor((i-1)/2)*19)
            f:EnableMouse(true)
            f.mark=f:CreateTexture(nil,"ARTWORK")
            f.mark:SetSize(8,8); f.mark:SetPoint("LEFT",2,0)
            f.label=Th.CreateText(f,"GameFontHighlightSmall","text")
            f.label:SetPoint("LEFT",f.mark,"RIGHT",7,0); f.label:SetPoint("RIGHT",0,0); f.label:SetJustifyH("LEFT")
            p.checks[i]=f
        end
        p.hint=Th.CreateText(p,"GameFontHighlightSmall","muted")
        p.hint:SetPoint("TOPLEFT",20,-132-math.ceil(#p.checks/2)*19); p.hint:SetPoint("RIGHT",-20,0); p.hint:SetJustifyH("LEFT")
        function p:Refresh()
            local count={yes=0,part=0,no=0}
            for i,f in ipairs(self.checks) do
                local state,missing=Setup.outcome(i)
                count[state]=count[state]+1
                local c=state=="yes" and "good" or state=="part" and "warning" or "danger"
                f.state=state
                f.mark:SetColorTexture(Th.Color(c))
                f.label:SetText(T("SETUP_CHECK_"..i))
                f.label:SetTextColor(Th.Color(state=="yes" and "text" or "muted"))
                Th.SetTip(f,state=="yes" and T("SETUP_OUT_yes") or T("SETUP_OUT_"..state,table.concat(missing,", ")))
            end
            self.hint:SetText(T("SETUP_OUT_HINT",count.yes,count.part,count.no).."\n\n"..T("SETUP_LOG_NEEDED"))
            local kind=R.playerType()
            local Spec=ns.WorkspaceSpec
            local ready=kind=="mixed" or kind and Spec.starter(kind)~=nil
            self.make:SetShown(ready and true or false)
            if ready then
                self.make:SetLabel(kind=="mixed" and T("SETUP_END_MIXED") or T("SETUP_END_PAGE",T("SETUP_T_"..kind)))
            end
        end
    end
    return w
end

local function bodyText(id)
    if id=="welcome" then return T("SETUP_WELCOME_H"),T("SETUP_WELCOME") end
    if id=="end" then
        local what=currentName().." · "..hourText(Setup.estimate())
        return T("SETUP_end_H"),T("SETUP_end",what)
    end
    if id=="profile" then return T("SETUP_PROFILE_H"),T("SETUP_PROFILE") end
    return T("SETUP_"..id.."_H"),T("SETUP_"..id)
end

function Setup.Go(index)
    local w=Setup.window
    if not w then return end
    index=math.max(1,math.min(#Setup.STEPS,index))
    w.index=index
    local id=Setup.STEPS[index]
    w.language:SetShown(index==1)
    local title,body=bodyText(id)
    w.title:SetText(title); w.body:SetText(body)
    w.step:SetText(T("SETUP_STEP",index,#Setup.STEPS))
    local h=w.body.GetStringHeight and w.body:GetStringHeight()
    h=type(h)=="number" and h>0 and h or 60
    for pid,p in pairs(w.pages) do
        if pid==id then
            p:ClearAllPoints()
            p:SetPoint("TOPLEFT",w,"TOPLEFT",0,-ns.Theme.HEADER_HEIGHT-14-28-h-14)
            p:SetPoint("BOTTOMRIGHT",w,"BOTTOMRIGHT",0,52)
            p:Show(); p:Refresh()
        else p:Hide() end
    end
    if index>1 then w.back:Enable() else w.back:Disable() end
    if index>2 and index<#Setup.STEPS then w.skip:Hide(); w.finishProfile:Show()
    else
        w.finishProfile:Hide()
        if index<#Setup.STEPS then w.skip:Show() else w.skip:Hide() end
    end
    w.next:SetLabel(T(index>=#Setup.STEPS and "SETUP_DONE" or "SETUP_NEXT"))
    w.current=id
end

function Setup.Open(index)
    if type(CreateFrame)~="function" or not UIParent or not ns.Recording then return nil end
    if not Setup.window then Setup.window=build() end
    Setup.window:Show(); if Setup.window.Raise then Setup.window:Raise() end
    Setup.Go(index or 1)
    return Setup.window
end
-- Closing at any step counts as done: the window does not come back on its own.
function Setup.Close()
    Setup.markDone()
    if Setup.window then Setup.window:Hide() end
    if S.active=="recording" then S.Select("recording") end
end
function Setup.Finish()
    local kind=ns.Recording.playerType()
    local first=not Setup.done()
    Setup.Close()
    if kind then S.OpenStarterWorkspaces(kind,first) end
end

-- Opened once, the first time the OmniView window is shown.
function Setup.MaybeOpen()
    if Setup.done() or (Setup.window and Setup.window:IsShown()) then return end
    Setup.Open(1)
end
-- Language or colour change rebuilds windows; the setup is built anew the next time.
function Setup.Reset()
    if Setup.window then Setup.window:Hide() end
    Setup.window=nil
end
