local _,ns=...
-- In-game AI export and orders for the Companion.
local S=ns.UI.Standalone
local L=ns.Locale
local X=ns.AIBrief
local function T(key,...) return L.get(key,...) end

local TEXT={
    de={
        EX_DETAIL="Detailstufe",PROFILE_compact="Leicht",PROFILE_detailed="Mittel",PROFILE_complete="Alle Quellen",
        EX_WHY_compact="Datentypen mit geringem Platzbedarf. Chat und Marktbeobachtungen können schon hier enthalten sein, wenn sie wenig Platz brauchen.",
        EX_WHY_detailed="Zusätzlich Datentypen mit mittlerem Platzbedarf, etwa dichter Chat oder viele Zauberaufzeichnungen.",
        EX_WHY_complete="Zusätzlich besonders große Datenquellen, etwa dichte Wegaufzeichnungen und gepackte Client-Daten.",
        EX_PERIOD_HEAD="Zeitraum",EX_PERIOD_ALL="Gesamter Zeitraum",EX_PERIOD_RESET="Alles",
        EX_ACTUAL="Geprüfter Exportzeitraum: %s",EX_PERIOD_CHANGE="Kalender öffnen und Anfang und Ende wählen.",
        EX_SOURCE_COUNT="%d von %d Datenquellen ausgewählt",EX_SOURCE_SEARCH="Datenquellen suchen",
        EX_SOURCE_RESET="Vorauswahl wiederherstellen",
        EX_TOPICS="Themen",EX_TOPIC_DEFAULT="Themen · Profilvorauswahl aktiv",
        EX_TOPIC_TIP="Wähle ein oder mehrere Themen. Die Detailstufe steuert Zusatzquellen; einzelne Häkchen unten kannst du weiter ändern.",
        EX_TOPIC_ALL="Alle Themen",EX_TOPIC_ALL_TIP="Wählt alle Themen auf einmal. Mit „Alle Quellen“ umfasst das auch große Datensätze. Einzelne Quellen kannst du unten weiter an- und abwählen.",
        EX_TOPIC_gold="Gold & Handel",EX_TOPIC_loot="Beute & Farmen",EX_TOPIC_progress="Fortschritt",
        EX_TOPIC_combat="Kampf & PvP",EX_TOPIC_world="Wege & Welt",EX_TOPIC_social="Chat & Mitspieler",
        EX_TOPIC_messages="Spielmeldungen",EX_TOPIC_addons="Andere Add-ons",EX_TOPIC_technical="Technik",
        EX_TOPIC_TIP_messages="Systemmeldungen und NPC-Sprache zeigen zum Beispiel, was das Spiel gemeldet oder ein NPC gesagt hat.",
        EX_TOPIC_TIP_addons="Zeigt, welche Add-ons Daten liefern. Je nach Detailstufe kommen zum Beispiel Marktpreise oder Kampfstatistiken hinzu.",
        EX_TOPIC_TIP_technical="Hilft bei Fragen zu Aufzeichnungslücken, Client-Problemen und Leistung. Große Rohdaten hängen von der Detailstufe ab.",
        EX_Q_LOOT="Was habe ich wo erbeutet?",EX_Q_WORLD="Wo war ich unterwegs?",
        EX_OPTIMIZE="Zeitraum optimieren",EX_OPTIMIZING="Suche passenden Abschnitt …",
        EX_TOO_LARGE="Zu groß für eine Nachricht. Optimiere den Zeitraum oder aktiviere mehrere Teile.",
        EX_FITS="Passt in eine Chatnachricht",EX_OPTIMIZED="Optimierter Zeitraum übernommen",
        EX_QUESTIONS="Was lässt sich damit beantworten?",
        EX_Q_ADVENTURE="Wie lief mein Abenteuer ab? Erzähle es als Geschichte.",
        EX_Q_MONEY="Wie viel Gold kam rein oder ging raus?",EX_Q_PROGRESS="Was habe ich geschafft (Kills, EP, Quests)?",
        EX_Q_CHAT="Was wurde im Chat gesagt?",EX_Q_CAST="Welche Zauber habe ich gewirkt?",
        EX_Q_PLAYERS="Wann bin ich welchen Spielern begegnet?",
        EX_Q_MESSAGES="Was haben das Spiel und NPCs gemeldet?",
        EX_Q_ADDONS="Welche Add-on-Anbindungen waren aktiv?",
        EX_Q_TECHNICAL="Wo gab es Aufzeichnungslücken?",
        EX_Q_ON="Quellen dabei",EX_Q_PART="Teilweise · fehlt: %s",EX_Q_OFF="Fehlt: %s",EX_Q_EMPTY="Im Zeitraum fehlen Daten: %s",
        EX_PERIOD_TEXT="%s bis %s",EX_PSEUDO="Namen pseudonymisieren",
        EX_RUN="KI-Export erstellen",EX_EXTENDED="Erweiterter Export …",EX_ASK_AI="Hilfe zum KI-Export",
        EX_SPLIT_TIP="Größere Zeiträume kannst du in Teilen im selben Chat auswerten. Das geht auch ohne Abo und Companion, wenn deine KI Textchats im Gastmodus anbietet.",
        EX_FITTING="Prüfe den gewählten Zeitraum …",EX_EMPTY="Für diese Quellen liegen im gewählten Zeitraum keine Ereignisse vor.",
        EX_NO_OPTIMUM="Die aufgezeichneten Einträge sind für eine Chatnachricht zu groß. Wähle eine niedrigere Detailstufe oder nutze den erweiterten Export.",
        EX_FAILED="Export fehlgeschlagen: %s",EX_CHANGED="Die Auswahl hat sich geändert. Wähle den Zeitraum erneut.",
        EX_DONE="%s Ereignisse · %s",EX_SKIPPED_ONE="1 Eintrag wegen Größe ausgelassen",
        EX_SKIPPED="%s Einträge wegen Größe ausgelassen",EX_COPY="Alles ist markiert. Strg+C kopiert den Text.",
        EX_WINDOW="OmniView KI-Export",EX_COPY_REJECTED="Das Spiel hat den Text abgelehnt.",EX_JOURNAL="Das Journal ist noch nicht bereit.",
        EX_MULTIPART="In mehrere Teile aufteilen",
        EX_MULTIPART_TIP="Kopiere jeden Teil mit Strg+C. Füge ihn mit Strg+V als eigene Nachricht in denselben KI-Chat ein. Kehre zurück und klicke auf „Nächster Teil“. Stelle deine Gesamtfrage nach dem letzten Teil.",
        EX_MULTIPART_READY="%d Teile zum Kopieren",
        EX_PART_TITLE="KI-Export · Teil %d von %d",
        EX_PART_COPY="Drücke Strg+C und sende diesen Teil mit Strg+V als eigene Nachricht im selben KI-Chat.",
        EX_PART_NEXT="Kehre danach zu OmniView zurück und klicke auf „Nächster Teil“.",
        EX_PART_LAST="Wenn du diesen letzten Teil gesendet hast, stelle im Chat deine Frage zum gesamten Export.",
        EX_PART_TOO_LARGE="Ein Teil passt nicht in eine Nachricht. Wähle weniger Quellen oder nutze den erweiterten Export.",
        EX_ARCHIVE="Für archivierte Daten, einzelne Kampflog-Treffer und große Dateien gibt es den erweiterten Export mit dem Companion.",
        DLG_TITLE="Erweiterter Export mit dem OmniView Companion",
        DLG_TEXT="Größere Exporte, archivierte Daten und Dateien erstellt der OmniView Companion (Windows) außerhalb des Spiels. Add-ons dürfen keine Webseiten öffnen: Der Link unten ist markiert, mit Strg+C kopieren und im Browser einfügen.\n\nDein Exportauftrag wird in den gespeicherten Add-on-Daten abgelegt. Das Spiel schreibt diese Daten erst beim Neuladen der Oberfläche oder beim Ausloggen; danach findet der Companion den Auftrag.",
        DLG_RETRY="Jetzt Oberfläche neu laden",DLG_CLOSE="Schließen",
        DLG_QUEUED="Auftrag angelegt. Bleibt dieses Fenster offen, nach dem Kampf neu laden oder /reload eingeben. Danach im Companion „Offene Exportaufträge ausführen“ wählen.",
        DLG_QUEUE_RELOAD="Exportauftrag anlegen und neu laden",
        DLG_RELOAD_HINT="Ein Klick legt den Auftrag an und lädt die Oberfläche neu (wie /reload). Danach den Companion starten."},
    en={
        EX_DETAIL="Detail level",PROFILE_compact="Light",PROFILE_detailed="Medium",PROFILE_complete="All sources",
        EX_WHY_compact="Sources with a small footprint. Chat and market observations can be included here when they use little space.",
        EX_WHY_detailed="Adds sources with a medium footprint, such as busy chat or frequent spell casts.",
        EX_WHY_complete="Adds the largest sources, such as dense movement tracks and packed client data.",
        EX_PERIOD_HEAD="Period",EX_PERIOD_ALL="All dates",EX_PERIOD_RESET="Reset dates",
        EX_ACTUAL="Checked export period: %s",EX_PERIOD_CHANGE="Open the calendar and choose a start and end.",
        EX_SOURCE_COUNT="%d of %d sources selected",EX_SOURCE_SEARCH="Search sources",
        EX_SOURCE_RESET="Restore preset",
        EX_TOPICS="Topics",EX_TOPIC_DEFAULT="Topics · detail preset active",
        EX_TOPIC_TIP="Choose one or more topics. The detail level controls extra sources; you can also edit individual checkboxes below.",
        EX_TOPIC_ALL="All topics",EX_TOPIC_ALL_TIP="Selects every topic at once. Choose All sources to include large data sets too. You can still edit individual sources below.",
        EX_TOPIC_gold="Gold & trade",EX_TOPIC_loot="Loot & farming",EX_TOPIC_progress="Progress",
        EX_TOPIC_combat="Combat & PvP",EX_TOPIC_world="Travel & world",EX_TOPIC_social="Chat & players",
        EX_TOPIC_messages="Game messages",EX_TOPIC_addons="Other add-ons",EX_TOPIC_technical="Technical",
        EX_TOPIC_TIP_messages="System messages and NPC speech show what the game reported or what an NPC said.",
        EX_TOPIC_TIP_addons="Shows which add-ons provide data. Depending on the detail level, this can include market prices or combat statistics.",
        EX_TOPIC_TIP_technical="Helps investigate recording gaps, client issues and performance. Large raw data sets depend on the detail level.",
        EX_Q_LOOT="What did I loot and where?",EX_Q_WORLD="Where did I travel?",
        EX_OPTIMIZE="Optimize period",EX_OPTIMIZING="Finding a period that fits …",
        EX_TOO_LARGE="Too large for one message. Optimize the period or turn on multipart export.",
        EX_FITS="Fits in one chat message",EX_OPTIMIZED="Optimized period selected",
        EX_QUESTIONS="What can you answer?",
        EX_Q_ADVENTURE="What happened on my adventure? Tell it as a story.",
        EX_Q_MONEY="How much gold came in or went out?",EX_Q_PROGRESS="What did I achieve (kills, XP, quests)?",
        EX_Q_CHAT="What was said in chat?",EX_Q_CAST="Which spells did I cast?",
        EX_Q_PLAYERS="When did I encounter other players?",
        EX_Q_MESSAGES="What did the game and NPCs report?",
        EX_Q_ADDONS="Which add-on connections were active?",
        EX_Q_TECHNICAL="Where were there gaps in the recording?",
        EX_Q_ON="Sources included",EX_Q_PART="Partial · missing: %s",EX_Q_OFF="Missing: %s",EX_Q_EMPTY="No data in period: %s",
        EX_PERIOD_TEXT="%s to %s",EX_PSEUDO="Pseudonymize names",
        EX_RUN="Create AI export",EX_EXTENDED="Extended export …",EX_ASK_AI="AI export help",
        EX_SPLIT_TIP="Analyze longer periods in parts in the same chat. This also works without a subscription or the Companion if your AI offers guest text chats.",
        EX_FITTING="Checking the chosen period …",EX_EMPTY="There are no events from these sources in the selected period.",
        EX_NO_OPTIMUM="The recorded entries are too large for a chat message. Choose less detail or use the extended export.",
        EX_FAILED="Export failed: %s",EX_CHANGED="The selection changed. Select the period again.",
        EX_DONE="%s events · %s",EX_SKIPPED_ONE="1 oversized entry skipped",
        EX_SKIPPED="%s oversized entries skipped",EX_COPY="Everything is selected. Press Ctrl+C to copy.",
        EX_WINDOW="OmniView AI export",EX_COPY_REJECTED="The game rejected the text.",EX_JOURNAL="The journal is still loading.",
        EX_MULTIPART="Split into multiple parts",
        EX_MULTIPART_TIP="Copy each part with Ctrl+C. Paste and send it as a separate message in the same AI chat. Return and click Next part. Ask your overall question after sending the last part.",
        EX_MULTIPART_READY="%d parts ready to copy",
        EX_PART_TITLE="AI export · Part %d of %d",
        EX_PART_COPY="Press Ctrl+C, then paste and send this part as a separate message in the same AI chat.",
        EX_PART_NEXT="Return to OmniView and click Next part after sending it.",
        EX_PART_LAST="After sending this last part, ask your question about the whole export.",
        EX_PART_TOO_LARGE="A part cannot fit into one message. Choose fewer sources or use the extended export.",
        EX_ARCHIVE="Use the extended Companion export for archived data, individual combat log hits and large files.",
        DLG_TITLE="Extended export with the OmniView Companion",
        DLG_TEXT="Larger exports, archived data and files are created by the OmniView Companion (Windows) outside the game. Add-ons may not open web pages: the link below is selected, copy it with Ctrl+C and paste it into your browser.\n\nYour export order is stored in the saved add-on data. The game writes that data only when the interface reloads or you log out; the Companion finds the order afterwards.",
        DLG_RETRY="Reload interface now",DLG_CLOSE="Close",
        DLG_QUEUED="Order saved. If this window stays open, reload after combat or enter /reload. Then run the export orders in the Companion.",
        DLG_QUEUE_RELOAD="Create export order and reload",
        DLG_RELOAD_HINT="One click creates the order and reloads the interface (like /reload). Then start the Companion."},
}
for lang,t in pairs(TEXT) do for k,v in pairs(t) do L.TEXT[lang][k]=v end end

local function segment(parent,ids,prefix,onClick,width)
    local Theme=ns.Theme
    local buttons,prev={},nil
    for _,id in ipairs(ids) do
        local b=Theme.CreateButton(parent,T(prefix..id),width or 96,22,"default",function() onClick(id) end)
        if prev then b:SetPoint("LEFT",prev,"RIGHT",4,0) end
        b.selected=b:CreateTexture(nil,"OVERLAY")
        b.selected:SetColorTexture(Theme.Color("accent"))
        b.selected:SetPoint("BOTTOMLEFT",2,1)
        b.selected:SetPoint("BOTTOMRIGHT",-2,1)
        b.selected:SetHeight(2)
        b.id=id
        buttons[#buttons+1]=b
        prev=b
    end
    function buttons.mark(current)
        for _,b in ipairs(buttons) do
            b.selected:SetShown(b.id==current)
        end
    end
    return buttons
end

local function dialog()
    local Theme=ns.Theme
    if S.exportDialog then return S.exportDialog end
    local d=Theme.CreateWindow("OmniViewExportCompanionDialog",560,330)
    Theme.CreateHeader(d,T("DLG_TITLE"),"")
    local text=Theme.CreateText(d,"GameFontHighlightSmall","text")
    text:SetPoint("TOPLEFT",16,-Theme.HEADER_HEIGHT-12); text:SetPoint("RIGHT",-16,0)
    text:SetJustifyH("LEFT"); text:SetText(T("DLG_TEXT"))
    local link=CreateFrame("EditBox",nil,d,Theme.BACKDROP_TEMPLATE)
    link:SetSize(528,26); link:SetPoint("TOPLEFT",text,"BOTTOMLEFT",0,-14)
    Theme.ApplyBackdrop(link,"dark","accent")
    link:SetFontObject("GameFontHighlight"); link:SetTextInsets(8,8,0,0); link:SetAutoFocus(false)
    link:SetText(X.DOWNLOAD)
    link:SetScript("OnTextChanged",function(self,user) if user then self:SetText(X.DOWNLOAD); self:HighlightText() end end)
    link:SetScript("OnEditFocusGained",function(self) self:HighlightText() end)
    link:SetScript("OnEscapePressed",function(self) self:ClearFocus(); d:Hide() end)
    d.link=link
    local status=Theme.CreateText(d,"GameFontHighlightSmall","muted")
    status:SetPoint("BOTTOMLEFT",16,46); status:SetPoint("RIGHT",-16,0); status:SetJustifyH("LEFT")
    d.status=status
    local queue=Theme.CreateButton(d,T("DLG_QUEUE_RELOAD"),310,26,"primary",function(self)
        if not d.queued then
            d.queued=X.queueJob()
            self:SetLabel(T("DLG_RETRY"))
        end
        status:SetText(T("DLG_QUEUED"))
        if ns.ReloadButton then ns.ReloadButton.click() end
    end)
    queue:SetPoint("BOTTOMLEFT",16,12)
    local close=Theme.CreateButton(d,T("DLG_CLOSE"),110,26,"default",function() d:Hide() end)
    close:SetPoint("BOTTOMRIGHT",-16,12)
    d.queue=queue
    S.exportDialog=d
    return d
end
function S.ShowCompanionDialog()
    local d=dialog()
    S.ShowWindowChild(d)
    d.queued=false
    d.queue:SetLabel(T("DLG_QUEUE_RELOAD"))
    d.status:SetText(T("DLG_RELOAD_HINT"))
    d.link:SetFocus()
    d.link:HighlightText()
    return d
end

local function build(view)
    local Theme=ns.Theme
    local refresh,checkPeriod
    local preview,issue,optimizing,optimized
    local request,pending,requestedKey,checkedKey=0,false
    local byteLimit=X.BYTE_LIMIT
    local heading=Theme.CreateText(view,"GameFontNormalSmall","muted")
    heading:SetPoint("TOPLEFT",0,-6)
    heading:SetText(T("EX_DETAIL"))
    local profiles=segment(view,X.PROFILES,"PROFILE_",function(id)
        X.setProfile(id)
        refresh()
    end,146)
    profiles[1]:SetPoint("TOPLEFT",heading,"BOTTOMLEFT",0,-8)

    for _,button in ipairs(profiles) do button:SetTip(T("EX_WHY_"..button.id)) end
    local dateFormat=L.lang()=="de" and "%d.%m.%Y %H:%M:%S" or "%Y-%m-%d %H:%M:%S"
    local periodHead=Theme.CreateText(view,"GameFontNormalSmall","muted")
    periodHead:SetPoint("TOPLEFT",0,-64)
    periodHead:SetText(T("EX_PERIOD_HEAD"))
    local choosePeriod=Theme.CreateButton(view,T("EX_PERIOD_ALL"),326,24,"default",function()
        local from,to=X.period()
        local now=time()
        S.OpenDates(function(range)
            if not X.setPeriod(range.from,range.to) then return false end
            refresh()
            return true
        end,from or now-6*86400,to or now)
    end)
    choosePeriod:SetPoint("LEFT",periodHead,"RIGHT",12,0)
    choosePeriod:SetTip(T("EX_PERIOD_CHANGE"))
    local clearPeriod=Theme.CreateButton(view,T("EX_PERIOD_RESET"),84,24,"default",function()
        X.setPeriod()
        refresh()
    end)
    clearPeriod:SetPoint("LEFT",choosePeriod,"RIGHT",6,0)

    local topicTitle=Theme.CreateText(view,"GameFontNormalSmall","muted")
    topicTitle:SetPoint("TOPLEFT",0,-90)
    local allTopics=Theme.CreateCheckbox(view,T("EX_TOPIC_ALL"),function(self)
        X.setAllTopics(self:GetChecked()==true)
        refresh()
    end)
    allTopics:SetPoint("LEFT",topicTitle,"RIGHT",16,0)
    Theme.SetTip(allTopics,T("EX_TOPIC_ALL_TIP"))
    local topicButtons={}
    local topicTips={messages="EX_TOPIC_TIP_messages",addons="EX_TOPIC_TIP_addons",technical="EX_TOPIC_TIP_technical"}
    local previous
    for index,id in ipairs(X.TOPICS) do
        local box=Theme.CreateCheckbox(view,T("EX_TOPIC_"..id),function(self)
            X.setTopic(id,self:GetChecked()==true)
            refresh()
        end)
        if index==1 or index==7 then box:SetPoint("TOPLEFT",0,index==1 and -110 or -132)
        else box:SetPoint("LEFT",previous.label,"RIGHT",14,0) end
        Theme.SetTip(box,T(topicTips[id] or "EX_TOPIC_TIP"))
        topicButtons[id]=box
        previous=box
    end

    local selected,groups={},{}
    local function types(category)
        if not groups[category] then groups[category]=ns.Recording.typesOf(category) end
        return groups[category]
    end
    local function count(kinds)
        local on=0
        for _,kind in ipairs(kinds) do if selected[kind] then on=on+1 end end
        return on,#kinds
    end
    local model={}
    function model.state(node)
        if node.kind then return selected[node.kind] and "on" or "off" end
        local on,total=count(types(node.category))
        return on==0 and "off" or on==total and "on" or "some"
    end
    function model.info(node)
        if node.category then
            local on,total=count(types(node.category))
            return on.."/"..total
        end
    end
    function model.toggle(node)
        local kinds=node.kind and {node.kind} or types(node.category)
        X.setSources(kinds,model.state(node)~="on")
        refresh()
    end
    local examples=Theme.CreatePanel(view,"dark","border")
    examples:SetPoint("TOPRIGHT",0,-193)
    examples:SetPoint("BOTTOMRIGHT",0,108)
    examples:SetWidth(262)
    local title=Theme.CreateText(examples,"GameFontNormalSmall","text")
    title:SetPoint("TOPLEFT",10,-9)
    title:SetText(T("EX_QUESTIONS"))
    local scroll=CreateFrame("ScrollFrame",nil,examples,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",8,-28); scroll:SetPoint("BOTTOMRIGHT",-26,5)
    local list=CreateFrame("Frame",nil,scroll)
    list:SetSize(216,1)
    scroll:SetScrollChild(list)
    scroll:SetScript("OnSizeChanged",function(_,width) list:SetWidth(width) end)
    local questions={
        {key="ADVENTURE","world.zone","movement.block","quest.state","npc.gossip","chat.message",
            "combat.player","player.aura","player.cast","combat.kill","item.action","game.notice"},
        {key="MONEY","economy.delta"},
        {key="LOOT","item.lootsource","item.lootposition"},
        {key="PROGRESS","player.xp","quest.state"},
        {key="CHAT","chat.message"},
        {key="CAST","player.cast"},
        {key="WORLD","world.zone","movement.block"},
        {key="PLAYERS","combat.player","combat.presence"},
        {key="MESSAGES","game.notice"},
        {key="ADDONS","integration.status"},
        {key="TECHNICAL","coverage.gap","journal.recording"},
    }
    for _,q in ipairs(questions) do
        q.title=Theme.CreateText(list,"GameFontHighlightSmall","text")
        q.state=Theme.CreateText(list,"GameFontNormalSmall","muted")
        for _,label in ipairs({q.title,q.state}) do
            label:SetJustifyH("LEFT")
            label:SetWordWrap(true)
            label:SetPoint("RIGHT",-2,0)
        end
        q.title:SetText(T("EX_Q_"..q.key))
    end
    local function refreshQuestions()
        local y=0
        for _,q in ipairs(questions) do
            local absent,empty={},{}
            for _,kind in ipairs(q) do
                local label=L.label(ns.Catalog.types[kind])
                if not selected[kind] then absent[#absent+1]=label
                elseif preview and not preview.counts[kind] then empty[#empty+1]=label end
            end
            local hint=T("EX_Q_ON")
            if #absent>0 then hint=T(#absent==#q and "EX_Q_OFF" or "EX_Q_PART",table.concat(absent,", ")) end
            if #empty>0 then
                local missing=T("EX_Q_EMPTY",table.concat(empty,", "))
                hint=#absent>0 and hint.." · "..missing or missing
            end
            q.title:SetPoint("TOPLEFT",0,-y)
            q.state:SetText(hint)
            y=y+q.title:GetStringHeight()+2
            q.state:SetPoint("TOPLEFT",0,-y)
            y=y+q.state:GetStringHeight()+9
        end
        list:SetHeight(math.max(1,y))
    end
    local tree=ns.UI.Tree.Create(view,model)
    tree.box:SetPoint("TOPLEFT",0,-193)
    tree.box:SetPoint("BOTTOMRIGHT",examples,"BOTTOMLEFT",-12,0)
    local sourceCount=Theme.CreateText(view,"GameFontNormalSmall","muted")
    local search=S.SearchBox(view,210,function(value) tree:SetQuery(value) end,T("EX_SOURCE_SEARCH"))
    search:SetPoint("TOPLEFT",0,-161)
    sourceCount:SetPoint("LEFT",search,"RIGHT",10,0)
    local resetSources=Theme.CreateButton(view,T("EX_SOURCE_RESET"),174,24,"default",function()
        X.resetSources()
        refresh()
    end)
    resetSources:SetPoint("TOPRIGHT",0,-161)

    local period=Theme.CreateText(view,"GameFontHighlightSmall","text")
    period:SetPoint("BOTTOMLEFT",0,86)
    period:SetPoint("RIGHT",0,0)
    period:SetJustifyH("LEFT")
    local stats=Theme.CreateText(view,"GameFontHighlightSmall","muted")
    stats:SetPoint("BOTTOMLEFT",0,68)
    stats:SetPoint("RIGHT",0,0)
    stats:SetJustifyH("LEFT")
    local function exportStats(fit)
        local summary=T("EX_DONE",L.number(fit.rows),L.bytes(fit.bytes))
        if fit.skipped>0 then
            summary=summary.." · "..T(fit.skipped==1 and "EX_SKIPPED_ONE" or "EX_SKIPPED",L.number(fit.skipped))
            local kind=next(fit.omitted)
            if kind and not next(fit.omitted,kind) then
                local entry=ns.Catalog.types[kind]
                summary=summary.." ("..(entry and L.label(entry) or kind)..")"
            end
        end
        return summary
    end

    local pseudo=Theme.CreateCheckbox(view,T("EX_PSEUDO"),function(self)
        X.setPseudonymize(self:GetChecked()==true)
        refresh()
    end)
    pseudo:SetPoint("BOTTOMLEFT",0,45)
    local multipart=Theme.CreateCheckbox(view,T("EX_MULTIPART"),function(self)
        X.setMultipart(self:GetChecked()==true)
        refresh()
    end)
    multipart:SetPoint("LEFT",pseudo.label,"RIGHT",16,0)
    Theme.SetTip(multipart,T("EX_MULTIPART_TIP"))

    local message=Theme.CreateText(view,"GameFontHighlightSmall","muted")
    message:SetPoint("LEFT",multipart.label,"RIGHT",16,0)
    message:SetPoint("RIGHT",0,0)
    message:SetJustifyH("LEFT")
    message:SetWordWrap(true)

    local run=Theme.CreateButton(view,T("EX_RUN"),170,28,"primary",function()
        if not preview or X.running or X.fitting then return end
        local frame=ns.UI.CopyWindow
        local parts=preview.parts
        if parts and #parts>1 then
            local function showPart(index)
                local part=parts[index]
                local note=T("EX_PART_COPY").." "..T(index<#parts and "EX_PART_NEXT" or "EX_PART_LAST")
                local format=date or os.date
                local dates=T("EX_PERIOD_TEXT",format(dateFormat,part.lo),format(dateFormat,part.hi))
                frame:ShowText(part.output,T("EX_PART_TITLE",index,#parts),dates.." · "..exportStats(part).."\n"..note,
                    {index=index,total=#parts,show=showPart})
                if frame.frame and frame.frame.Raise then frame.frame:Raise() end
            end
            showPart(1)
            return
        end
        local content=parts and parts[1] or preview
        frame:ShowText(content.output,T("EX_WINDOW"),period:GetText().." · "..exportStats(preview).."\n"..T("EX_COPY"))
        if not frame.lost then
            if frame.frame and frame.frame.Raise then frame.frame:Raise() end
            return
        end
        local held=tonumber(frame.held) or 0
        frame:Hide()
        if byteLimit==X.BYTE_LIMIT then
            byteLimit=held>0 and math.floor(held*0.9) or math.floor(X.BYTE_LIMIT*0.6)
            checkPeriod(false)
        else
            preview,issue=nil,"copy"
            refresh(false)
        end
    end)
    run:SetPoint("BOTTOMLEFT",0,5)
    local optimize=Theme.CreateButton(view,T("EX_OPTIMIZE"),160,28,"default",function()
        if issue=="too-large" and not X.settings().multipart then checkPeriod(true) end
    end)
    optimize:SetPoint("LEFT",run,"RIGHT",8,0)
    local extended=Theme.CreateButton(view,T("EX_EXTENDED"),150,28,"default",function() S.ShowCompanionDialog() end)
    extended:SetPoint("LEFT",optimize,"RIGHT",8,0)
    extended:SetTip(T("EX_ARCHIVE"))
    local help=Theme.CreateButton(view,T("EX_ASK_AI"),140,28,"default",function()
        S.Select("help")
        ns.UI.Help.Select(S.views.help,"ai_data")
    end)
    help:SetPoint("BOTTOMRIGHT",0,5)
    help:SetTip(T("EX_SPLIT_TIP"))

    local errors={empty="EX_EMPTY",journal="EX_JOURNAL",changed="EX_CHANGED",copy="EX_COPY_REJECTED",["too-large"]="EX_TOO_LARGE"}
    refresh=function(recheck)
        local settings=X.settings()
        local busy=pending or X.fitting or X.running
        selected=X.selection(settings.profile)
        local on,total=count(types("all"))
        if recheck~=false then
            local key=X.previewKey()
            if on==0 then
                request=request+1
                pending,preview,issue,checkedKey=false,nil,"empty",key
            elseif key~=checkedKey and (not pending or key~=requestedKey) then
                checkPeriod(false)
                return
            end
        end
        profiles.mark(settings.profile)
        pseudo:SetChecked(settings.pseudonymize==true)
        multipart:SetChecked(settings.multipart==true)
        local from,to=X.period()
        local format=date or os.date
        choosePeriod:SetLabel(from and T("EX_PERIOD_TEXT",format(dateFormat,from),format(dateFormat,to)) or T("EX_PERIOD_ALL"))
        clearPeriod:SetShown(from~=nil)
        local active=type(settings.topics)=="table" and settings.topics or nil
        topicTitle:SetText(T(active and "EX_TOPICS" or "EX_TOPIC_DEFAULT"))
        allTopics:SetChecked(X.allTopicsSelected(active))
        for id,button in pairs(topicButtons) do
            button:SetChecked(active and active[id]==true or false)
        end
        sourceCount:SetText(T("EX_SOURCE_COUNT",on,total))
        resetSources:SetEnabled(X.customSources())
        tree:Refresh()
        refreshQuestions()
        if preview then
            period:SetText(T("EX_ACTUAL",T("EX_PERIOD_TEXT",format(dateFormat,preview.lo),format(dateFormat,preview.hi))))
            stats:SetText(exportStats(preview))
        else
            period:SetText("")
            stats:SetText("")
        end
        if pending then message:SetText(T(optimizing and "EX_OPTIMIZING" or "EX_FITTING"))
        elseif preview and preview.parts and #preview.parts>1 then message:SetText(T("EX_MULTIPART_READY",#preview.parts))
        elseif preview then message:SetText(T(optimized and "EX_OPTIMIZED" or "EX_FITS"))
        elseif issue=="too-large" and settings.multipart then message:SetText(T("EX_PART_TOO_LARGE"))
        elseif issue=="too-large" and optimizing then message:SetText(T("EX_NO_OPTIMUM"))
        elseif issue then message:SetText(T(errors[issue] or "EX_FAILED",tostring(issue)))
        else message:SetText("") end
        run:SetEnabled(not busy and preview~=nil)
        optimize:SetEnabled(not busy and issue=="too-large" and not settings.multipart)
        extended:SetEnabled(on>0)
    end
    checkPeriod=function(fitPeriod)
        request=request+1
        local current=request
        local after=C_Timer and C_Timer.After
        pending,requestedKey,checkedKey=true,X.previewKey(),nil
        preview,issue,optimizing,optimized=nil,nil,fitPeriod,false
        local function start()
            if request~=current then return end
            if after and (X.fitting or X.running) then after(0.05,start); return end
            local key=X.previewKey()
            requestedKey=key
            local ok,err=X.prepare(nil,function(fit,why)
                if request~=current then return end
                if why=="changed" and X.previewKey()~=key then
                    checkPeriod(fitPeriod)
                    return
                end
                if fit and fitPeriod and fit.cut then
                    X.setPeriod(fit.lo,fit.hi)
                    optimized=true
                end
                pending,preview,issue=false,fit,why
                checkedKey=optimized and X.previewKey() or key
                refresh(false)
            end,byteLimit,fitPeriod,X.settings().multipart==true)
            if not ok and err and request==current then
                pending,issue,checkedKey=false,err,key
                refresh(false)
            end
        end
        refresh(false)
        if after and not fitPeriod then after(0.12,start) else start() end
    end
    view.update=refresh
    -- for the tests and the tour: the controls of the page
    view.profiles,view.choosePeriod,view.clearPeriod,view.allTopics,view.topics=profiles,choosePeriod,clearPeriod,allTopics,topicButtons
    view.tree,view.sourceCount,view.resetSources,view.pseudo,view.multipart=tree,sourceCount,resetSources,pseudo,multipart
    view.period,view.stats,view.message,view.run,view.optimize,view.extended,view.help=period,stats,message,run,optimize,extended,help
end

S.RegisterPage("export","NAV_EXPORT",build,function(view) view.update() end)
