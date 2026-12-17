local _,ns=...
-- P6.5 Page "AI export" of the new OmniView window: profile, period, export filter tree, size display,
-- export in steps, extended export through the Companion (order + download link, no URL opening).
local S=ns.UI.Standalone
local L=ns.Locale
local X=ns.AIBrief
local function T(key,...) return L.get(key,...) end
local function targetLabel(id) return T("TARGET_"..id) end

local TEXT={
    de={EX_PERIOD_HEAD="ZEITRAUM DES EXPORTS",EX_PERIOD_FIT="OPTIMIERT · GENAU DIESER ZEITRAUM WIRD EXPORTIERT",
        EX_CAN="Was du damit auswerten kannst",EX_ASK_AI="Was sage ich jetzt der KI?",TIP_EX_ASK_AI="Öffnet fertige Fragen, die du mit deinem Export bei der KI einfügen kannst.",EX_CAN_NOTE="Einzelne Kampflog-Treffer stehen nie im KI-Export. Im Spiel gibt es sie als Element, außerhalb in der Datenbank des Companion.",
        EX_WHY_compact="Für schnelle Fragen: Was habe ich verdient, gelevelt, geschafft? Braucht am wenigsten Platz und deckt deshalb den längsten Zeitraum ab.",
        EX_WHY_detailed="Für genaue Fragen: Wo lohnt sich das Farmen, wie spiele ich, was war los? Braucht viel mehr Platz, also eher einzelne Tage.",
        EX_WHY_complete="Wenn wirklich nichts fehlen darf, auch Marktpreise und andere Spieler. Nur für kurze Zeiträume.",
        EX_WHY_custom="Deine eigene Auswahl. Links hakst du an, was mit soll.",
        EX_Q1="Gold: Einnahmen, Ausgaben, pro Stunde",EX_Q2="Kills, Erfahrung und Quests",EX_Q3="Eigene Auktionen und Post",
        EX_Q4="Tode, Bosskämpfe, Schlachtfelder",EX_Q5="Ausrüstung und Talente",EX_Q6="Beute mit Fundort",
        EX_Q7="Laufwege und Farmrouten",EX_Q8="Zauber, Auren, Abklingzeiten",EX_Q9="Chat und Spielmeldungen",
        EX_Q10="Gegner und Spieler, die du gesehen hast",EX_Q11="Marktpreise aus dem Auktionshaus",EX_Q12="Ausrüstung anderer und /wer",EX_Q13="Aktionsleisten und Tastenbelegung",
        EX_PROFILE="Profil",EX_PERIOD="Zeitraum",PROFILE_compact="Kompakt",PROFILE_detailed="Detailliert",
        PROFILE_complete="Vollständig",PROFILE_custom="Benutzerdefiniert",RANGE_session="Sitzung",RANGE_today="Heute",RANGE_7="7 Tage",
        RANGE_30="30 Tage",RANGE_90="90 Tage",RANGE_all="Alles",RANGE_custom="Eigener",EX_OPTIMIZE="Zeitraum optimieren",EX_FITTING="Passenden Zeitraum berechnen … Du kannst das Fenster schließen oder die Seite wechseln.",EX_OPTIMIZE_TIP="Behält den jüngsten Teil des gewählten Zeitraums, der mit den gewählten Quellen ins Größenziel passt.",EX_FIT_CHANGED="Auswahl geändert. Bitte erneut optimieren.",SPAN_D="Tage",SPAN_H="Stunden",SPAN_M="Minuten",SPAN_S="Sekunden",EX_FIT_EMPTY="Der Exportkopf passt. Kein Ereignis passt in die Auswahl oder das gewählte Ziel.",EX_FIT_OK="Passt: die letzten %s (%s bis %s), %s Ereignisse, %d %% des Ziels.",
        EX_PERIOD_TEXT="%s bis %s",EX_START="Beginn",EX_TODAY="heute",EX_NOW="jetzt",EX_PSEUDO="Namen pseudonymisieren",
        EX_TARGET="Exportgröße: %s",EX_TARGET_TIP="„Chat“ ist die Voreinstellung. Wenn die Nachricht beim Senden hängen bleibt, wähle „Chat, kurz“ und erstelle den Export neu. „Zum Speichern“ ist für lange Texte, die du zum Beispiel in einen Texteditor kopierst. Große Dateien erstellt der erweiterte Export.",
        TARGET_chat="Chat (empfohlen)",TARGET_short="Chat, kurz",TARGET_copy="Zum Speichern",
        EX_SIZE="Geschätzt %s · ca. %s Token · %s Ereignisse · Grenze %s Byte",
        EX_RUN="KI-Export erstellen",EX_RUNNING="Export läuft … %d %%",EX_EXTENDED="Erweiterter Export …",
        BLOCK_journal="Das Journal ist noch nicht bereit.",BLOCK_running="Ein Export läuft bereits.",
        BLOCK_empty="Im gewählten Zeitraum gibt es keine Daten dieser Auswahl.",
        BLOCK_too_large="Zu viel für einmal Kopieren. Beim Erstellen wird der jüngste Teil genommen, der hineinpasst. Alles auf einmal geht nur mit dem erweiterten Export.",
        EX_OVER="Mehr, als das Ziel erlaubt. Beim Erstellen wird der jüngste Teil genommen, der hineinpasst.",EX_READY="Bereit.",
        EX_CUT="Nur die letzten %s passten ins Größenziel. ",EX_DONE="Fertig: %s Ereignisse, %s. Alles ist markiert. Strg+C kopiert den Text.",EX_FAILED="Export fehlgeschlagen: %s",
        EX_SHRINK="Das Spiel hat nur %s von %s angenommen. OmniView verkürzt den Zeitraum und erstellt den Export neu.",EX_COPY="Alles ist markiert (%s Byte). Strg+C kopiert den Text in die Zwischenablage.",
        EX_WINDOW="OmniView KI-Export",EX_NO_OPTIMUM="Selbst die jüngste Sekunde dieser Auswahl ist zu groß. Weniger Datentypen oder ein größeres Ziel wählen.",
        DLG_TITLE="Erweiterter Export mit dem OmniView Companion",
        DLG_TEXT="Größere Exporte, archivierte Daten und Dateien erstellt der OmniView Companion (Windows) außerhalb des Spiels. Add-ons dürfen keine Webseiten öffnen: Der Link unten ist markiert, mit Strg+C kopieren und im Browser einfügen.\n\nDein Exportauftrag wird in den gespeicherten Add-on-Daten abgelegt. Das Spiel schreibt diese Daten erst beim Neuladen der Oberfläche oder beim Ausloggen; danach findet der Companion den Auftrag.",
        DLG_RETRY="Jetzt Oberfläche neu laden",DLG_CLOSE="Schließen",
        DLG_QUEUED="Auftrag angelegt. Bleibt dieses Fenster offen, nach dem Kampf neu laden oder /reload eingeben. Danach im Companion „Offene Exportaufträge ausführen“ wählen.",
        DLG_QUEUE_RELOAD="Exportauftrag anlegen und neu laden",
        DLG_RELOAD_HINT="Ein Klick legt den Auftrag an und lädt die Oberfläche neu (wie /reload). Danach den Companion starten."},
    en={EX_PERIOD_HEAD="EXPORT PERIOD",EX_PERIOD_FIT="OPTIMIZED · EXACTLY THIS PERIOD IS EXPORTED",
        EX_CAN="What you can evaluate with it",EX_ASK_AI="What do I tell the AI now?",TIP_EX_ASK_AI="Opens ready-made questions you can paste into the AI together with your export.",EX_CAN_NOTE="Single combat log hits are never part of the AI export. In the game they are available as an element, outside in the Companion's database.",
        EX_WHY_compact="For quick questions: what did I earn, level, get done? Takes the least space and so covers the longest period.",
        EX_WHY_detailed="For precise questions: where is farming worth it, how do I play, what happened? Takes far more space, so rather single days.",
        EX_WHY_complete="When nothing may be missing, including market prices and other players. Only for short periods.",
        EX_WHY_custom="Your own selection. Tick on the left what should be included.",
        EX_Q1="Gold: income, expenses, per hour",EX_Q2="Kills, experience and quests",EX_Q3="Own auctions and mail",
        EX_Q4="Deaths, boss fights, battlegrounds",EX_Q5="Gear and talents",EX_Q6="Loot with its location",
        EX_Q7="Paths and farming routes",EX_Q8="Spells, auras, cooldowns",EX_Q9="Chat and game messages",
        EX_Q10="Enemies and players you saw",EX_Q11="Market prices from the auction house",EX_Q12="Gear of others and /who",EX_Q13="Action bars and key bindings",
        EX_PROFILE="Profile",EX_PERIOD="Period",PROFILE_compact="Compact",PROFILE_detailed="Detailed",
        PROFILE_complete="Complete",PROFILE_custom="Custom",RANGE_session="Session",RANGE_today="Today",RANGE_7="7 days",
        RANGE_30="30 days",RANGE_90="90 days",RANGE_all="All",RANGE_custom="Custom",EX_OPTIMIZE="Optimize period",EX_FITTING="Finding a period that fits … You can close the window or switch pages.",EX_OPTIMIZE_TIP="Keeps the most recent part of the selected period whose selected sources fit the size limit.",EX_FIT_CHANGED="Selection changed. Optimize again.",SPAN_D="days",SPAN_H="hours",SPAN_M="minutes",SPAN_S="seconds",EX_FIT_EMPTY="The export header fits. No event matches the selection or fits the target.",EX_FIT_OK="Fits: the last %s (%s to %s), %s events, %d %% of the target.",
        EX_PERIOD_TEXT="%s to %s",EX_START="start",EX_TODAY="today",EX_NOW="now",EX_PSEUDO="Pseudonymize names",
        EX_TARGET="Export size: %s",EX_TARGET_TIP="“Chat” is the default. If sending the message fails, choose “Chat, short” and create a fresh export. “For saving” makes a long export you can copy into a text editor. Use the extended export for large files.",
        TARGET_chat="Chat (recommended)",TARGET_short="Chat, short",TARGET_copy="For saving",
        EX_SIZE="Estimated %s · around %s tokens · %s events · limit %s bytes",
        EX_RUN="Create AI export",EX_RUNNING="Exporting … %d %%",EX_EXTENDED="Extended export …",
        BLOCK_journal="The journal is not ready yet.",BLOCK_running="An export is already running.",
        BLOCK_empty="There is no data of this selection in the chosen period.",
        BLOCK_too_large="Too much for one copy. Creating takes the most recent part that fits. Only the extended export takes everything at once.",
        EX_OVER="More than the target allows. Creating takes the most recent part that fits.",EX_READY="Ready.",
        EX_CUT="Only the last %s fitted the size target. ",EX_DONE="Done: %s events, %s. Everything is selected. Press Ctrl+C to copy.",EX_FAILED="Export failed: %s",
        EX_SHRINK="The game took only %s of %s. OmniView shortens the period and creates the export again.",EX_COPY="Everything is selected (%s bytes). Ctrl+C copies the text to the clipboard.",
        EX_WINDOW="OmniView AI export",EX_NO_OPTIMUM="Even the newest second exceeds the target. Select fewer data types or a larger target.",
        DLG_TITLE="Extended export with the OmniView Companion",
        DLG_TEXT="Larger exports, archived data and files are created by the OmniView Companion (Windows) outside the game. Add-ons may not open web pages: the link below is selected, copy it with Ctrl+C and paste it into your browser.\n\nYour export order is stored in the saved add-on data. The game writes that data only when the interface reloads or you log out; the Companion finds the order afterwards.",
        DLG_RETRY="Reload interface now",DLG_CLOSE="Close",
        DLG_QUEUED="Order saved. If this window stays open, reload after combat or enter /reload. Then run the export orders in the Companion.",
        DLG_QUEUE_RELOAD="Create export order and reload",
        DLG_RELOAD_HINT="One click creates the order and reloads the interface (like /reload). Then start the Companion."},
}
for lang,t in pairs(TEXT) do for k,v in pairs(t) do L.TEXT[lang][k]=v end end

-- QA-056: what a selection can answer, derived from the very types the export takes over
S.EXPORT_QUESTIONS={{"economy.delta","economy.receipt"},{"combat.kill","player.xp","quest.state"},
    {"economy.auction","economy.invoice","economy.mail"},{"player.life","encounter.state","pvp.match"},
    {"character.equipment","character.talents"},{"item.batch","item.lootsource","item.lootposition"},
    {"movement.block","world.zone"},{"player.cast","player.aura","cooldown.start"},{"chat.message","game.notice"},
    {"combat.unit","combat.player"},{"auction.seen"},{"inspect.gear","who.result"},{"character.actions","character.bindings"}}
function S.ExportAnswers(i)
    for _,kind in ipairs(S.EXPORT_QUESTIONS[i]) do if not X.included(kind) then return false end end
    return true
end

-- "5,2 Tage", "3,5 Stunden", "10 Minuten", "40 Sekunden" for a span of seconds
function S.Span(seconds)
    seconds=math.max(1,math.floor(seconds or 0))
    local value,key
    if seconds>=86400 then value,key=seconds/86400,"SPAN_D"
    elseif seconds>=3600 then value,key=seconds/3600,"SPAN_H"
    elseif seconds>=60 then value,key=seconds/60,"SPAN_M"
    else value,key=seconds,"SPAN_S" end
    local text=(key=="SPAN_S" or value>=10) and tostring(math.floor(value+0.5)) or string.format("%.1f",value)
    if L.lang()=="de" then text=text:gsub("%.",",") end
    return text.." "..T(key)
end
local function exportModel(view)
    local K,R=ns.Catalog,ns.Recording
    local model={}
    function model.state(node)
        if node.kind then return X.included(node.kind) and "on" or "off" end
        return X.categoryState(node.category)
    end
    function model.toggle(node)
        if node.kind then X.set({node.kind},not X.included(node.kind))
        else X.set(R.typesOf(node.category),X.categoryState(node.category)~="on") end
        view.update()
    end
    function model.tooltip(node,tip)
        if node.kind and K.types[node.kind].persons then tip:AddLine(T("TIP_PERSONS"),0.9,0.8,0.5,true) end
    end
    return model
end

local function segment(parent,ids,prefix,onClick,width)
    local Theme=ns.Theme
    local buttons,prev={},nil
    for _,id in ipairs(ids) do
        local b=Theme.CreateButton(parent,T(prefix..id),width or 96,22,"default",function() onClick(id) end)
        if prev then b:SetPoint("LEFT",prev,"RIGHT",4,0) end
        b.id=id
        buttons[#buttons+1]=b
        prev=b
    end
    function buttons.mark(current)
        for _,b in ipairs(buttons) do b:SetLabel((b.id==current and "• " or "")..T(prefix..b.id)) end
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
    local profileLabel=Theme.CreateText(view,"GameFontNormalSmall","muted")
    profileLabel:SetPoint("TOPLEFT",0,-4); profileLabel:SetText(T("EX_PROFILE")); profileLabel:SetWidth(70)
    view.profiles=segment(view,X.PROFILES,"PROFILE_",function(id)
        if id=="custom" then X.set({},true) else X.setProfile(id) end
        view.update()
    end)
    view.profiles[1]:SetPoint("LEFT",profileLabel,"RIGHT",4,0)
    local periodLabel=Theme.CreateText(view,"GameFontNormalSmall","muted")
    periodLabel:SetPoint("TOPLEFT",0,-34); periodLabel:SetText(T("EX_PERIOD")); periodLabel:SetWidth(70)
    -- R1-06: running session (exact to the second) and own period (whole days) besides the presets
    view.ranges=segment(view,X.RANGES,"RANGE_",function(id)
        if id=="custom" and S.OpenDates then
            local st=ns.JournalStats
            local now=(time or os.time)()
            S.OpenDates(function(r)
                X.setRange("custom",st.day(r.from),st.day(r.to))
                view.update()
                return true
            end,math.max(0,now-6*86400),now,"day")
            return
        end
        X.setRange(id); view.update()
    end,84)
    view.ranges[1]:SetPoint("LEFT",periodLabel,"RIGHT",4,0)
    -- QA-134: "create" shortens the period by itself when it is too much; after() then exports
    local function fitPeriod(after)
        view.message:SetText(T("EX_FITTING"))
        local ok,err=X.optimize(nil,function(from,why)
            view.update()
            local fit=X.settings().fit
            if not why and fit and fit.empty then
                view.message:SetText(T("EX_FIT_EMPTY"))
            elseif not why and fit then
                local format=date or os.date
                view.message:SetText(T("EX_FIT_OK",S.Span(fit.hi-fit.lo+1),format("%d.%m. %H:%M:%S",fit.lo),
                    format("%d.%m. %H:%M:%S",fit.hi),L.number(fit.rows),math.floor(fit.bytes*100/math.max(fit.limit or 1,1))))
            end
            if why then
                local key=why=="too-large" and "EX_NO_OPTIMUM" or why=="empty" and "BLOCK_empty"
                    or why=="changed" and "EX_FIT_CHANGED" or "EX_FAILED"
                view.message:SetText(T(key,tostring(why)))
            elseif type(after)=="function" then after() end
        end)
        if ok and X.fitting then view.update(true)
        elseif not ok and err=="journal" then view.message:SetText(T("BLOCK_journal")) end
    end
    local optimize=Theme.CreateButton(view,T("EX_OPTIMIZE"),150,22,"default",function() fitPeriod() end)
    -- QA-055: the period that is really exported, large and on its own line
    local card=Theme.CreatePanel(view,"dark","border")
    card:SetPoint("TOPLEFT",0,-60); card:SetPoint("RIGHT",0,0); card:SetHeight(46)
    view.periodCard=card
    view.periodHead=Theme.CreateText(card,"GameFontNormalSmall","muted")
    view.periodHead:SetPoint("TOPLEFT",10,-7)
    optimize:SetParent(card)
    optimize:SetPoint("RIGHT",-10,0)
    optimize:SetTip(T("EX_OPTIMIZE_TIP"))
    view.optimize=optimize
    local spinner=CreateFrame("Frame",nil,card)
    spinner:SetSize(14,14)
    spinner:SetPoint("RIGHT",optimize,"LEFT",-5,0)
    local dots={}
    for i=1,8 do
        local angle=i*math.pi/4
        local dot=spinner:CreateTexture(nil,"ARTWORK")
        dot:SetSize(2,2)
        dot:SetColorTexture(Theme.Color("accent"))
        dot:SetPoint("CENTER",math.sin(angle)*5,math.cos(angle)*5)
        dots[i]=dot
    end
    local tick,elapsed=0,0
    spinner:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        local step=math.floor(elapsed/0.09)
        if step==0 then return end
        elapsed=elapsed-step*0.09
        tick=(tick+step)%#dots
        for i,dot in ipairs(dots) do dot:SetAlpha(1-((tick-i)%#dots)/#dots) end
    end)
    spinner:Hide()
    view.optimizeSpinner=spinner
    view.periodText=Theme.CreateText(card,"GameFontHighlightLarge","text")
    view.periodText:SetPoint("TOPLEFT",10,-21); view.periodText:SetPoint("RIGHT",spinner,"LEFT",-4,0)
    view.periodText:SetJustifyH("LEFT"); view.periodText:SetWordWrap(false)
    local pseudo=Theme.CreateCheckbox(view,T("EX_PSEUDO"),function(self)
        X.setPseudonymize(self:GetChecked()==true)
        view.update()
    end)
    pseudo:SetPoint("TOPLEFT",0,-113)
    view.pseudo=pseudo
    local target=ns.WorkspaceChrome.dropdown(view,300,function(self)
        local s=X.settings()
        local entries={}
        for _,preset in ipairs(X.TARGETS) do
            local id=preset.id
            local selected=id==s.target
            entries[#entries+1]={(selected and "✓ " or "")..targetLabel(id),function()
                if id==s.target then return end
                X.restorePeriod()
                s.target=id
                view.update()
            end,key=id}
        end
        S.BoardPopup(self,entries)
    end)
    target:SetPoint("TOPRIGHT",0,-112)
    Theme.SetTip(target,T("EX_TARGET_TIP"))
    view.target=target
    local search=S.SearchBox(view,300,function(text) view.tree:SetQuery(text) end)
    search:SetPoint("TOPLEFT",0,-141)
    local tree=ns.UI.Tree.Create(view,exportModel(view))
    tree.box:SetPoint("TOPLEFT",0,-169); tree.box:SetPoint("BOTTOMRIGHT",-296,96)
    -- what the selection can and cannot answer
    local can=Theme.CreatePanel(view,"dark","border")
    can:SetPoint("TOPRIGHT",0,-141); can:SetPoint("BOTTOMRIGHT",0,96); can:SetWidth(286)
    view.can=can
    can.title=Theme.CreateText(can,"GameFontHighlight","text"); can.title:SetPoint("TOPLEFT",10,-9); can.title:SetText(T("EX_CAN"))
    local scroll=CreateFrame("ScrollFrame",nil,can,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",10,-28); scroll:SetPoint("BOTTOMRIGHT",-28,36)
    -- QA-095: from the export straight to the questions
    view.askAI=Theme.CreateButton(can,T("EX_ASK_AI"),266,22,"default",function()
        S.Select("help"); ns.UI.Help.Select(S.views.help,"ai_ask")
    end)
    view.askAI:SetPoint("BOTTOMLEFT",10,8)
    local body=CreateFrame("Frame",nil,scroll)
    can.body=body
    body:SetSize(248,340); scroll:SetScrollChild(body)
    can.why=Theme.CreateText(body,"GameFontHighlightSmall","muted")
    can.why:SetPoint("TOPLEFT",0,0); can.why:SetWidth(244); can.why:SetJustifyH("LEFT"); can.why:SetWordWrap(true)
    can.rows={}
    local above=can.why
    for i=1,#S.EXPORT_QUESTIONS do
        local row=Theme.CreateText(body,"GameFontHighlightSmall","text")
        row:SetPoint("TOPLEFT",above,"BOTTOMLEFT",i==1 and 18 or 0,i==1 and -8 or -4)
        row:SetWidth(226); row:SetJustifyH("LEFT"); row:SetText(T("EX_Q"..i))
        row.mark=body:CreateTexture(nil,"ARTWORK")
        row.mark:SetSize(13,13); row.mark:SetPoint("RIGHT",row,"LEFT",-4,0)
        can.rows[i]=row
        above=row
    end
    can.note=Theme.CreateText(body,"GameFontHighlightSmall","muted")
    can.note:SetPoint("TOPLEFT",above,"BOTTOMLEFT",-18,-8); can.note:SetWidth(244); can.note:SetJustifyH("LEFT"); can.note:SetWordWrap(true)
    can.note:SetText(T("EX_CAN_NOTE"))
    view.tree=tree
    view.size=Theme.CreateText(view,"GameFontHighlightSmall","text")
    view.check=view:CreateTexture(nil,"ARTWORK")
    view.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready"); view.check:SetSize(14,14); view.check:SetPoint("BOTTOMLEFT",0,75)
    view.size:SetPoint("BOTTOMLEFT",18,76); view.size:SetPoint("RIGHT",0,0); view.size:SetJustifyH("LEFT")
    local bar=Theme.CreatePanel(view,"dark","border")
    bar:SetPoint("BOTTOMLEFT",0,62); bar:SetPoint("RIGHT",0,0); bar:SetHeight(8)
    local fill=bar:CreateTexture(nil,"ARTWORK")
    fill:SetTexture("Interface\\Buttons\\WHITE8x8"); fill:SetPoint("TOPLEFT",1,-1); fill:SetPoint("BOTTOMLEFT",1,1)
    view.bar,view.fill=bar,fill
    view.message=Theme.CreateText(view,"GameFontHighlightSmall","muted")
    view.message:SetPoint("BOTTOMLEFT",0,42); view.message:SetPoint("RIGHT",0,0); view.message:SetJustifyH("LEFT")
    local run
    local function export(fitted,attempt)
        local fit=X.fit()
        local cut=fit and fit.cut and T("EX_CUT",S.Span(fit.hi-fit.lo+1)) or ""
        local ok,err=X.run({limit=X.targetBytes(X.settings().target),
            onProgress=function(done,total) run:SetLabel(T("EX_RUNNING",math.floor(done*100/math.max(total,1)))) end,
            onDone=function(text,info)
                run:SetLabel(T("EX_RUN"))
                local frame=ns.UI.CopyWindow
                if type(text)~="string" or text=="" or not frame then
                    view.update()
                    view.message:SetText(T("EX_FAILED",T("EX_WINDOW")))
                    return
                end
                -- the next export starts from the chosen period again, not from this moment
                if fitted then X.restorePeriod() end
                view.message:SetText(cut..T("EX_DONE",L.number(info.rows),L.bytes(info.bytes)))
                frame:ShowText(text,T("EX_WINDOW"),cut..T("EX_COPY",L.number(#text)))
                -- R4-148 e: the game refused the text; make it again within what it takes
                if frame.lost and (attempt or 0)<4 and X.learnCopyLimit(#text,frame.held) then
                    frame:Hide()
                    view.message:SetText(T("EX_SHRINK",L.bytes(frame.held or 0),L.bytes(#text)))
                    fitPeriod(function() export(true,(attempt or 0)+1) end)
                    return
                end
                if frame.frame and frame.frame.Raise then frame.frame:Raise() end
                view.update(true)
            end,
            onError=function(e)
                run:SetLabel(T("EX_RUN")); view.update()
                -- the estimate was too low
                if e=="too-large" and not fitted then fitPeriod(function() export(true) end); return end
                view.message:SetText(e=="too-large" and T("BLOCK_too_large") or T("EX_FAILED",tostring(e)))
            end,
        })
        if not ok and err~="too-large" then view.message:SetText(T("EX_FAILED",tostring(err))) end
        view.update(true)
    end
    run=Theme.CreateButton(view,T("EX_RUN"),200,28,"primary",function()
        -- The size target caps the complete export, including its header.
        if X.blocked()=="too-large" or X.estimate().bytes>X.targetBytes(X.settings().target) then fitPeriod(function() export(true) end) else export() end
    end)
    run:SetPoint("BOTTOMLEFT",0,4)
    view.run=run
    local extended=Theme.CreateButton(view,T("EX_EXTENDED"),180,28,"default",function() S.ShowCompanionDialog() end)
    extended:SetPoint("LEFT",run,"RIGHT",10,0)
    view.extended=extended

    function view.update(keepMessage)
        local Theme=ns.Theme
        local fit=X.fit()
        local s=X.settings()
        view.profiles.mark(s.profile)
        view.ranges.mark(s.range)
        local from,to=X.period()
        local e=X.estimate()
        local limit=X.targetBytes(s.target)
        local fits=e.bytes<=limit and e.rows>0
        local span
        if fit then
            span=fit.hi-fit.lo+1
            local format=date or os.date
            from,to=format("%d.%m.%Y %H:%M:%S",fit.lo),format("%d.%m.%Y %H:%M:%S",fit.hi)
        elseif s.range=="session" then
            local start=X.sessionStart()
            from,to=start and (date or os.date)("%d.%m.%Y %H:%M:%S",start) or nil,T("EX_NOW")
            span=start and math.max(1,(time or os.time)()-start)
        end
        view.periodText:SetText(T("EX_PERIOD_TEXT",from or T("EX_START"),to or T("EX_TODAY"))..(span and "  ·  "..S.Span(span) or ""))
        local optimized=fit~=nil and not fit.empty and fits
        view.periodHead:SetText(T(optimized and "EX_PERIOD_FIT" or "EX_PERIOD_HEAD"))
        view.periodHead:SetTextColor(Theme.Color(optimized and "good" or "muted"))
        Theme.SetBorderColor(view.periodCard,optimized and "good" or "border")
        view.can.why:SetText(T("EX_WHY_"..s.profile))
        for i,row in ipairs(view.can.rows) do
            local yes=S.ExportAnswers(i)
            row.mark:SetTexture(yes and "Interface\\RaidFrame\\ReadyCheck-Ready" or "Interface\\RaidFrame\\ReadyCheck-NotReady")
            row.yes=yes
            row:SetTextColor(Theme.Color(yes and "text" or "muted"))
        end
        local height=20+(view.can.why:GetStringHeight() or 36)+(view.can.note:GetStringHeight() or 48)
        for _,row in ipairs(view.can.rows) do height=height+4+(row:GetStringHeight() or 12) end
        view.can.body:SetHeight(height)
        view.optimize:SetEnabled(not X.running and not X.fitting)
        view.optimizeSpinner:SetShown(X.fitting==true)
        view.pseudo:SetChecked(s.pseudonymize==true)
        view.target:SetLabel(T("EX_TARGET",targetLabel(s.target)))
        view.size:SetText(T("EX_SIZE",L.bytes(e.bytes),L.number(e.tokens),L.number(e.rows),L.number(limit)))
        local share=math.min(e.bytes/math.max(limit,1),1)
        local width=(view.bar:GetWidth() or 0)-2
        view.fill:SetWidth(math.max(width*share,1))
        view.fill:SetVertexColor(Theme.Color(e.bytes>limit and "warning" or fits and "good" or "accent"))
        local blocked=X.blocked()
        view.check:SetShown(fits and (not blocked or blocked=="running"))
        if blocked=="too-large" then
            view.run:Enable()
            if not keepMessage then view.message:SetText(T("BLOCK_too_large")) end
        elseif blocked then
            view.run:Disable()
            if X.fitting then view.message:SetText(T("EX_FITTING"))
            elseif not keepMessage or blocked~="running" then view.message:SetText(T("BLOCK_"..blocked:gsub("%-","_"))) end
        else
            view.run:Enable()
            if not keepMessage then view.message:SetText(e.bytes>limit and T("EX_OVER") or T("EX_READY")) end
        end
        view.tree:Refresh()
    end
end

S.RegisterPage("export","NAV_EXPORT",build,function(view) view.update() end)
