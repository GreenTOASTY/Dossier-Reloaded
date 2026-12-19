local _,ns=...
-- QA-094/QA-095 (owner 16.12.2026): the AI is the recommended way to use OmniView. Help topics that explain
-- every way step by step, with questions to copy. Every example names the recordings it needs, and the page
-- shows which of them are switched off for this player, so nobody expects an answer the data cannot give.
local H=ns.UI.Help
local L=ns.Locale
local A={}
ns.UI.AIHelp=A
local function lang() return L.lang()=="en" and "en" or "de" end
local function i() return lang()=="en" and 2 or 1 end

-- needs = recorded types, level = smallest export profile that holds them in detail, file = Companion only
A.QUESTIONS={
    {needs={"economy.delta","economy.receipt"},
     "Womit habe ich in diesem Zeitraum am meisten Gold verdient, und wofür habe ich es ausgegeben? Zeig mir beides als Diagramm und nenne mir drei Dinge, die ich ändern sollte.",
     "What earned me the most money in this period, and what did I spend it on? Show both as a chart and name three things I should change."},
    {needs={"combat.kill","player.xp","item.batch"},
     "Welche Gegner haben sich für mich wirklich gelohnt? Rechne Gold, Beute und Erfahrung pro Minute aus und sortiere die Liste.",
     "Which enemies were really worth it for me? Work out gold, loot and experience per minute and sort the list."},
    {needs={"economy.auction","economy.invoice"},
     "Welche meiner Auktionen laufen immer wieder ab und kosten mich nur Gebühren? Was sollte ich nicht mehr einstellen?",
     "Which of my auctions keep expiring and only cost me fees? What should I stop posting?"},
    {needs={"player.life","player.cast","player.aura"},
     "Woran bin ich gestorben? Beschreibe für jeden Tod, was in den 30 Sekunden davor passiert ist und was ich hätte anders machen können.",
     "What did I die of? For every death describe what happened in the 30 seconds before it and what I could have done differently."},
    {needs={"movement.block","world.zone","item.lootposition"},
     "Zeichne meine Laufwege auf und zeig mir, wo ich Zeit verloren habe. Schlag mir eine kürzere Farmroute vor.",
     "Draw my trails and show me where I lost time. Suggest a shorter farming route."},
    {needs={"movement.block","combat.state","world.zone"},
     "Wie viel meiner Spielzeit verbringe ich im Kampf, beim Laufen, in Städten und mit Herumstehen? Zeig es als Kreisdiagramm.",
     "How much of my playing time do I spend fighting, running, in cities and standing around? Show it as a pie chart."},
    {needs={"character.actions","player.cast"},
     "Welche Zauber liegen auf meinen Leisten, die ich nie benutze? Welche benutze ich zu selten?",
     "Which spells are on my bars that I never use? Which do I use too rarely?"},
    {needs={"economy.delta","combat.kill"},
     "An welchen Wochentagen und zu welcher Uhrzeit läuft es für mich am besten? Werde ich nach zwei Stunden schlechter?",
     "On which weekdays and at what time do I do best? Do I get worse after two hours?"},
    {needs={"combat.player"},
     "Wo und wann treffe ich die meisten Spieler der gegnerischen Fraktion? Wann ist meine Farmstelle leer?",
     "Where and when do I meet most players of the other faction? When is my farming spot empty?"},
    {needs={"item.bagspace","economy.interaction"},
     "Wie oft musste ich zum Händler, weil meine Taschen voll waren, und wie viel Zeit hat mich das gekostet?",
     "How often did I have to visit a merchant because my bags were full, and how much time did it cost me?"},
    {needs={"item.lootsource","economy.receipt","quest.state"},
     "Ich glaube, dass ich mit Kräutern mehr verdiene als mit Quests. Prüfe das mit meinen Daten und sag mir ehrlich, ob es stimmt.",
     "I believe I earn more with herbs than with quests. Check it with my data and tell me honestly whether it is true."},
    {needs={"quest.state","world.zone","combat.kill"},
     "Erzähl meinen letzten Spielabend als kurze Abenteuergeschichte. Benutze nur, was wirklich in den Daten steht.",
     "Tell my last evening of play as a short adventure story. Use only what is really in the data."},
}
A.LOGQUESTIONS={
    {"Welche Fähigkeit macht bei mir wie viel Schaden, wie oft trifft sie kritisch, und was sollte ich öfter benutzen?",
     "How much damage does each of my abilities do, how often does it crit, and what should I use more often?"},
    {"Vergleiche meinen letzten Monat mit dem davor: Gold, Erfahrung, Tode und Schaden. Was hat sich verbessert?",
     "Compare my last month with the one before: money, experience, deaths and damage. What improved?"},
    {"Wer hat in unserem letzten Bosskampf wie viel Schaden und Heilung beigetragen, und woran ist der Versuch gescheitert?",
     "Who contributed how much damage and healing in our last boss fight, and why did the attempt fail?"},
    {"Geh alle Tabellen durch und such etwas Überraschendes, nach dem ich nie gefragt hätte. Zeig mir die drei spannendsten Funde mit Belegen.",
     "Go through all tables and look for something surprising I would never have asked about. Show me the three most interesting finds with evidence."},
}
local RULES={"Benutze nur die mitgeschickten Daten. Wenn etwas darin fehlt, sag mir das, statt zu raten. Erkläre alles in einfachen Worten.",
    "Use only the data I sent. If something is missing, say so instead of guessing. Explain everything in plain words."}

-- Recorded types of a list that are switched off right now, as names
-- off (optional): the types a level would leave out, instead of the present settings
function A.missing(needs)
    local R,K=ns.Recording,ns.Catalog
    local out={}
    for _,kind in ipairs(needs or {}) do
        local t=K and K.types[kind]
        local gone=R and R.enabled and not R.enabled(kind)
        if t and gone then out[#out+1]=lang()=="en" and t.en or t.de end
    end
    return out
end
function A.questionText()
    local de=lang()=="de"
    local out={}
    for n,q in ipairs(A.QUESTIONS) do
        local missing=A.missing(q.needs)
        out[#out+1]=n..". "..q[i()]
        if #missing>0 then
            out[#out+1]="     "..(de and "Geht bei dir gerade nicht vollständig. Ausgeschaltet ist: " or "Not fully possible for you right now. Switched off: ")..table.concat(missing,", ")
        end
    end
    return table.concat(out,"\n")
end
function A.missingText()
    local de=lang()=="de"
    local R,K=ns.Recording,ns.Catalog
    if not (R and K and R.typesOf) then return "" end
    local off={}
    for _,kind in ipairs(R.typesOf("all")) do
        local t=K.types[kind]
        if not t.essential and not R.enabled(kind) then off[#off+1]=de and t.de or t.en end
    end
    if #off==0 then return de and "Bei dir ist gerade alles eingeschaltet. Sehr gut für ungewöhnliche Fragen." or "Everything is switched on for you right now. Very good for unusual questions." end
    table.sort(off)
    local shown={}
    for n=1,math.min(#off,12) do shown[n]=off[n] end
    local text=(de and "Bei dir ausgeschaltet (%d): " or "Switched off for you (%d): "):format(#off)..table.concat(shown,", ")
    if #off>12 then text=text..(de and " und weitere." or " and more.") end
    return text.."\n"..(de and "Fragen dazu kann die KI nicht beantworten. Einschalten kannst du alles unter „Aufzeichnung“; es zählt ab diesem Moment."
        or "The AI cannot answer questions about these. Switch them on under \"Recording\"; they count from that moment.")
end
-- Ready text to paste into the AI
function A.prompt(id)
    local list=id=="ai_companion" and A.LOGQUESTIONS or A.QUESTIONS
    local out={lang()=="de" and "Such dir eine Frage aus, lösche die anderen und füge sie zusammen mit deinem Export bei der KI ein.\n" or "Pick one question, delete the others and paste it into the AI together with your export.\n"}
    for _,q in ipairs(list) do out[#out+1]="· "..q[i()].." "..RULES[i()] end
    return table.concat(out,"\n\n")
end

local TOPICS={
    {id="ai",section="ai",page="workspace",library=true,
     de={"Der leichteste Weg: deine KI","Du musst nichts selbst bauen. Die besten Ergebnisse bekommst du meistens, wenn du einer KI wie ChatGPT, Claude oder Gemini sagst, was du willst, und danach nur noch Kleinigkeiten änderst.\n\nDafür gibt es zwei Wege\n\n1. Die KI baut dir eine Anzeige.\nDu schreibst zum Beispiel: „Ich will mein Gold pro Stunde groß auf dem Bildschirm, darunter meine letzten fünf Beutestücke.“ Die KI liefert einen Text, du fügst ihn ein, fertig.\n› Thema „KI: Anzeige bauen lassen“\n\n2. Die KI wertet deine Daten aus.\nDu gibst ihr deinen Export und fragst sie aus: „Was mache ich falsch? Wo verschenke ich Gold?“\n› Themen „KI: Daten auswerten“ und „KI: mit dem Companion“\n\nWarum das mit OmniView so gut geht: Viele Add-ons zeigen dir eine Sache. OmniView schreibt fast alles mit, was ein Add-on sehen darf. Deshalb kannst du auch Fragen stellen, an die vorher niemand gedacht hat.\n\nUnd der Baukasten? Der ist für alle, die gern selbst tüfteln. Alles, was die KI baut, kannst du darin nachbearbeiten."},
     en={"The easiest way: your AI","You do not have to build anything yourself. You usually get the best results by telling an AI such as ChatGPT, Claude or Gemini what you want, and then changing only small things.\n\nThere are two ways\n\n1. The AI builds a display for you.\nYou write, for example: \"I want my gold per hour large on my screen, with my last five loot items below.\" The AI gives you a text, you paste it, done.\n› Topic \"AI: have a display built\"\n\n2. The AI evaluates your data.\nYou hand it your export and ask away: \"What am I doing wrong? Where do I waste money?\"\n› Topics \"AI: evaluate your data\" and \"AI: with the Companion\"\n\nWhy this works so well with OmniView: many add-ons show you one thing. OmniView records almost everything an add-on may see. So you can ask questions nobody thought of before.\n\nAnd the creator? It is for everyone who likes to tinker. Whatever the AI builds, you can refine there."}},
    {id="ai_build",section="ai",guide=true,
     de={"KI: Anzeige bauen lassen","1. Klicke unten auf „Anleitung öffnen“ und dort auf „Spezifikation kopieren“. Der Text ist schon markiert.\n2. Drücke Strg+C.\n3. Öffne im Browser deine KI und starte einen neuen Chat.\n4. Klicke ins Eingabefeld und drücke Strg+V. Das ist der Bauplan. Du musst ihn nicht lesen. Füge die Spezifikation einmal ein.\n5. Schreibe darunter, was du haben willst. Ganz normal, wie an einen Freund.\n6. Die KI antwortet mit einem Codeblock, von { bis }. Kopiere ihn mit dem Kopierknopf.\n7. Zurück im Spiel: „Bibliothek“ › „Importieren“ › Strg+V › „Prüfen“ › „In aktuellen Workspace“.\n\nSätze, die funktionieren\n· „Zeig mir mein Gold pro Stunde als große Zahl, grün wenn es über 50 Gold liegt.“\n· „Eine Tabelle: Welche Gegner geben mir am meisten Gold? Die besten zehn.“\n· „Eine Karte mit allen Stellen, an denen ich heute Kräuter gefunden habe.“\n· „Baue mir eine ganze Seite für Schlachtfelder: Ehre, Siege, Tode und wie lange ich warte.“\n· „Ein kleiner Kreis für den Bildschirm: Wie lange bin ich schon in diesem Gebiet?“\n\nPasst etwas nicht?\nSchreib es der KI einfach: „Mach die Schrift größer“, „Nur diese Woche“, „Andere Farbe“. Sie schickt eine neue Fassung, die du wieder einfügst. Zeigt OmniView beim Prüfen einen Fehler, kopiere die Meldung und gib sie der KI.\n\nDie KI sieht dabei nichts aus deinem Spiel. Die Anzeige füllt sich erst bei dir mit deinen Daten."},
     en={"AI: have a display built","1. Click \"Open the guide\" below and there \"Copy specification\". The text is already selected.\n2. Press Ctrl+C.\n3. Open your AI in the browser and start a new chat.\n4. Click into the input field and press Ctrl+V. This is the building plan. You do not need to read it. Paste the specification once.\n5. Write below it what you want. Plainly, as if to a friend.\n6. The AI answers with a code block, from { to }. Copy it with the copy button.\n7. Back in the game: \"Library\" › \"Import\" › Ctrl+V › \"Check\" › \"Into current workspace\".\n\nSentences that work\n· \"Show my gold per hour as a large number, green when it is above 50 gold.\"\n· \"A table: which enemies give me the most money? The best ten.\"\n· \"A map with all spots where I found herbs today.\"\n· \"Build me a whole page for battlegrounds: honor, wins, deaths and how long I wait.\"\n· \"A small circle for my screen: how long have I been in this zone?\"\n\nSomething is off?\nJust tell the AI: \"Make the text larger\", \"This week only\", \"Another colour\". It sends a new version you paste again. If OmniView shows an error while checking, copy the message and give it to the AI.\n\nThe AI sees nothing from your game. The display fills with your data only on your side."}},
    {id="ai_data",section="ai",page="export",
     de={"KI: Daten auswerten","So geht es ohne Companion, nur mit dem Spiel\n\n1. Öffne links „KI-Export“.\n2. Kombiniere Themen wie Gold & Handel und Beute & Farmen. Jedes Thema bringt alle seine Datenquellen mit; welche das sind, zeigt der Tipp am Thema. Prüfe rechts mögliche Fragen und passe bei Bedarf einzelne Quellen an.\n3. Wähle den Zeitraum im Kalender. Aktiviere bei Bedarf „Namen pseudonymisieren“.\n4. Prüfe den Zeitraum auf der Exportseite. Ist er zu groß, wähle „Zeitraum optimieren“ oder ändere deine Auswahl. OmniView zeigt den passenden Zeitraum an, bevor du „KI-Export erstellen“ anklickst.\n5. Drücke Strg+C, füge den markierten Text bei deiner KI ein und schreibe deine Frage darunter.\n\nLängere Zeiträume in mehreren Nachrichten\n\nWenn deine KI Textchats als Gast anbietet, geht das auch ohne Konto, Abo oder Companion. Setze im KI-Export das Häkchen „In mehrere Teile aufteilen“ und erstelle den Export. Neben dem Häkchen steht die nötige Zahl an Teilen; die Pfeile ändern sie. Reichen die Teile nicht, wählst du „Ende behalten“ oder „Anfang behalten“. Die Erklärungen stehen nur in Teil 1, die weiteren Teile enthalten nur Daten. Kopiere Teil 1 mit Strg+C, füge ihn mit Strg+V in deinen KI-Chat ein und sende ihn ab. Kehre zum Kopierfenster zurück, klicke „Nächster Teil“ und wiederhole das für jeden Teil in Reihenfolge. Prüfe nach dem Einfügen, ob am Ende @end steht.\n\nSende jeden Abschnitt im selben Chat mit derselben Frage. Lass die KI nach jedem Teil kurz das Zwischenergebnis festhalten. Bitte am Ende um die Gesamtauswertung anhand dieser Tabellen. Für Gold pro Stunde soll sie das gesamte Gold durch die gesamte aktive Spielzeit teilen.\n\nEin Gastchat hat Nutzungs- und Längengrenzen. Kopiere bei langen Reihen die Zwischentabellen separat, damit du in einem neuen Chat mit ihnen weiterarbeiten kannst. Pseudonyme können sich zwischen Exporten unterscheiden. Verwende sie daher nicht, um Spieler über mehrere Abschnitte hinweg zuzuordnen.\n\nWas du dazuschreiben kannst\n· „Das sind meine Daten aus World of Warcraft. Was fällt dir auf?“\n· „Wofür gebe ich zu viel Gold aus?“\n· „Mach daraus ein Diagramm je Tag.“\n· „Stimmt es, dass ich abends mehr verdiene? Prüfe das.“\n\nDu kannst danach weiterfragen, ohne alles neu einzufügen: „Und nur die letzten zwei Tage?“, „Warum?“, „Zeig mir die Rechnung.“\n\nFertige Fragen findest du im Thema „KI: Was du fragen kannst“."},
     en={"AI: evaluate your data","How it works without the Companion, with the game alone\n\n1. Open \"AI export\" on the left.\n2. Combine topics such as Gold & trade and Loot & farming. Each topic brings all of its data sources; its tooltip lists them. Check the example questions and adjust individual sources if needed.\n3. Choose the dates in the calendar. Enable \"Pseudonymize names\" if needed.\n4. Check the period on the export page. If it is too large, click \"Optimize period\" or change your selection. OmniView shows the period that fits before you click \"Create AI export\".\n5. Press Ctrl+C, paste the selected text into your AI and add your question below it.\n\nLonger periods across multiple messages\n\nIf your AI offers guest text chats, you can do this without an account, subscription or the Companion. Check Split into multiple parts on the export page and create the export. The number of parts needed is shown next to the checkbox; the arrows change it. If the parts are not enough, choose Keep the end or Keep the start. Explanations are in part 1 only, the other parts hold data only. Copy part 1 with Ctrl+C, paste it into your AI chat with Ctrl+V and send it. Return to the copy window, click Next part, and repeat for each part in order. Check that the last line after pasting is @end.\n\nSend each section in the same chat with the same question. After each part, ask the AI for a short table with the period and intermediate results, such as income, expenses and active playtime. At the end, ask for a combined result based on those tables. For gold per hour, divide the combined gold by the combined active playtime.\n\nGuest chats have usage and length limits. For a long series, save the intermediate tables separately so you can continue with them in a new chat. Pseudonyms may differ between exports, so avoid using them to match players across sections.\n\nWhat you can write\n· \"This is my data from World of Warcraft. What stands out?\"\n· \"What do I spend too much money on?\"\n· \"Turn it into a chart per day.\"\n· \"Is it true that I earn more in the evening? Check it.\"\n\nYou can keep asking without pasting everything again: \"And only the last two days?\", \"Why?\", \"Show me the calculation.\"\n\nReady-made questions are in the topic \"AI: what you can ask\"."}},
    {id="ai_ask",section="ai",prompt=true,
     de={"KI: Was du fragen kannst","Viel mehr als „Wie viel Gold habe ich?“. Die KI kann rechnen, vergleichen, zeichnen, deine Vermutungen prüfen und Zusammenhänge suchen. Diese Fragen kannst du so übernehmen:\n\n%QUESTIONS%\n\nDrei Tipps\n· Sag dazu, was du sehen willst: Diagramm, Tabelle, Karte oder kurze Antwort.\n· Lass sie prüfen statt raten: „Zeig mir, woran du das erkennst.“\n· Frag nach dem Unerwarteten: „Was würdest du an meiner Stelle als Nächstes untersuchen?“\n\nFür Fragen zu besonders umfangreichen Daten wie dichten Laufwegen hake „Alle Themen“ an und nutze „In mehrere Teile aufteilen“."},
     en={"AI: what you can ask","Much more than \"How much gold do I have?\". The AI can calculate, compare, draw, check your hunches and look for connections. You can use these questions as they are:\n\n%QUESTIONS%\n\nThree tips\n· Say what you want to see: chart, table, map or a short answer.\n· Let it check instead of guess: \"Show me how you can tell.\"\n· Ask for the unexpected: \"What would you look into next in my place?\"\n\nFor data-heavy questions such as dense movement tracks, tick All topics and use Split into multiple parts."}},
    {id="ai_companion",section="ai",page="export",prompt=true,
     de={"KI: mit dem Companion","Mit dem OmniView Companion für Windows geht mehr: Monate statt Tage, jeder einzelne Treffer aus dem Kampflog und eine richtige Datenbank als Datei.\n\nSo erstellst du die Datei\n1. Schließe WoW. Erst dann sind alle Daten geschrieben.\n2. Öffne den Companion und klicke auf „Exporte“.\n3. Wähle das Format. Für die meisten Fragen: „SQLite-Datenbank (empfohlen)“.\n4. Wähle den Zeitraum.\n5. Klicke auf „Export erstellen“ und warte auf die Meldung.\n6. Klicke auf „Ordner öffnen“. Dort liegt die Datei.\n\nSo gibst du sie der KI\n1. Öffne deine KI im Browser und starte einen neuen Chat.\n2. Ziehe die Datei mit der Maus in das Chatfenster oder nimm die Büroklammer oder das Plus neben dem Eingabefeld.\n3. Schreibe dazu: „Das ist eine SQLite-Datenbank mit meinen Daten aus World of Warcraft. Sieh dir zuerst an, welche Tabellen es gibt. Dann beantworte mir: …“\n4. Nimmt deine KI die Datei nicht an? Packe sie im Companion als ZIP oder nimm stattdessen das Format „Textdatei“. Für die Datenbank muss die KI Dateien auswerten können; das bieten nicht alle kostenlosen Zugänge.\n\nWas dann möglich wird\n· „Welche Fähigkeit macht bei mir wie viel Schaden?“\n· „Vergleiche diesen Monat mit dem letzten.“\n· „Wer hat im letzten Bosskampf was beigetragen?“\n· „Such etwas Überraschendes, nach dem ich nie gefragt hätte.“\n\nGut zu wissen: Kampfdaten gibt es nur, wenn beim Spielen das Kampflog lief. Und der Companion kann nur so weit zurückblicken, wie du schon aufzeichnest."},
     en={"AI: with the Companion","The OmniView Companion for Windows takes you further: months instead of days, every single hit from the combat log, and a real database as a file.\n\nHow to create the file\n1. Close WoW. Only then is all data written.\n2. Open the Companion and click \"Exports\".\n3. Pick the format. For most questions: \"SQLite database (recommended)\".\n4. Pick the period.\n5. Click \"Create export\" and wait for the message.\n6. Click \"Open folder\". The file is there.\n\nHow to hand it to the AI\n1. Open your AI in the browser and start a new chat.\n2. Drag the file into the chat window, or use the paper clip or plus next to the input field.\n3. Write: \"This is an SQLite database with my data from World of Warcraft. First look at which tables there are. Then answer this: …\"\n4. Your AI does not accept the file? Pack it as a ZIP in the Companion or use the format \"Text file\" instead. For the database the AI has to be able to work with files; not every free plan offers that.\n\nWhat becomes possible\n· \"How much damage does each of my abilities do?\"\n· \"Compare this month with the last one.\"\n· \"Who contributed what in the last boss fight?\"\n· \"Look for something surprising I would never have asked about.\"\n\nGood to know: combat data exists only if the combat log was running while you played. And the Companion can only look back as far as you have been recording."}},
    {id="ai_formats",section="ai",page="export",
     de={"KI: Welcher Export wofür?","Jede Datenquelle gehört zu einem Thema. Ein Häkchen am Thema wählt alle seine Quellen, ohne Häkchen fallen sie weg; der Tipp am Thema zählt sie auf. „Alle Themen“ wählt alles. „Leicht-Auswahl“ hakt nur die Quellen für eine Geschichte an (Quests, Gold, Gebiete, Ziele, Kills, Fähigkeiten, Erfahrung, Beute), etwa 40.000 Zeichen je Spielstunde. Einzelne Quellen kannst du darunter weiter an- und abwählen.\n\nJeder Export nennt am Anfang, welche nicht gewählten Quellen im Zeitraum Daten haben, mit Anzahl und Größe. Fang ruhig klein an: Fehlt der KI etwas, sagt sie dir, welches Thema du nachexportieren sollst.\n\nDie Vorauswahl hat alle Themen außer „Technik“ und „Schadensmesser“ angehakt. Die Spielereignisse und Spielabfragen mit allen Einzelwerten stehen jeweils bei ihrem Thema. Weil sie schnell eine ganze Nachricht füllen, sind sie in der Vorauswahl noch aus; ein Klick auf das Thema nimmt sie dazu.\n\nPasst nicht alles in eine Nachricht, nimm „Zeitraum optimieren“ oder „In mehrere Teile aufteilen“. In mehreren Teilen kommt alles vollständig mit: Ein Eintrag, der größer als ein Teil ist, wird in Stücke (@cont) geteilt, die die KI wieder zusammensetzt. Nur ein einzelner Export ohne Teile muss so einen Eintrag auslassen und sagt das an.\n\nDer erweiterte Export mit dem Companion berücksichtigt auch archivierte Daten. Für große Zeiträume oder einzelne Kampflog-Treffer kannst du im Companion eine SQLite-Datei erstellen."},
     en={"AI: which export for what?","Every data source belongs to a topic. Ticking a topic selects all of its sources, unticking drops them; the topic's tooltip lists them. All topics selects everything. Light choice ticks only the sources for a story (quests, gold, zones, targets, kills, abilities, experience, loot), about 40,000 characters per hour of play. You can still add or remove individual sources below.\n\nEvery export starts with a list of the unchosen sources that hold data in the period, with count and size. Feel free to start small: if the AI misses something, it tells you which topic to export as well.\n\nThe preset ticks every topic except Technical and Damage meter. The game events and game queries with every single value are listed with their topic. They quickly fill a whole message, so the preset leaves them off; clicking the topic takes them in.\n\nIf it does not fit in one message, use Optimize period or Split into multiple parts. With parts everything comes along complete: an entry larger than one part is cut into pieces (@cont) that the AI joins again. Only a single export without parts has to leave such an entry out, and says so.\n\nThe extended Companion export includes archived data. For long periods or individual combat log hits, use the Companion's SQLite export."}},
    {id="ai_limits",section="ai",page="recording",
     de={"KI: Was nicht geht","Die KI kann nur beantworten, was bei dir aufgezeichnet wurde. Das ist viel, aber nicht alles.\n\n%MISSING%\n\nAußerdem gilt\n· Aus der Zeit vor OmniView gibt es keine Daten.\n· Schaden und Heilung im Einzelnen brauchen das Kampflog und den Companion.\n· Auktionspreise gibt es nur mit einem Preis-Add-on.\n· Was du gelöscht hast, bleibt weg.\n· Manche Angaben hält das Spiel absichtlich zurück, etwa den Wortlaut mancher Meldungen.\n\nKIs können sich irren. Bei wichtigen Zahlen frag nach: „Zeig mir die Einträge, aus denen du das hast.“ Fehlt etwas, soll sie das sagen statt zu raten. In den fertigen Fragen steht das schon drin.\n\nUnd deine Daten? OmniView schickt nichts von selbst. Erst wenn du etwas bei einer KI einfügst oder hochlädst, hat dieser Anbieter es. Lass deshalb „Namen pseudonymisieren“ an."},
     en={"AI: what does not work","The AI can only answer what was recorded on your side. That is a lot, but not everything.\n\n%MISSING%\n\nAlso\n· There is no data from before you used OmniView.\n· Damage and healing in detail need the combat log and the Companion.\n· Auction prices exist only with a price add-on.\n· What you deleted stays gone.\n· Some information is withheld by the game on purpose, such as the wording of some messages.\n\nAIs can be wrong. For important numbers ask back: \"Show me the entries you got this from.\" If something is missing it should say so instead of guessing. The ready-made questions already contain that.\n\nAnd your data? OmniView sends nothing by itself. Only when you paste or upload something does that provider have it. So leave \"Pseudonymize names\" on."}},
}
A.TOPICS=TOPICS
-- order of the page: first steps, the AI block, then everything else
local at=3
for n,t in ipairs(H.TOPICS) do if t.id=="tour" then at=n end end
for n,t in ipairs(TOPICS) do table.insert(H.TOPICS,at+n,t) end
