local _,ns=...
-- P6.5 Page "AI export" of the new Dossier window: profile, period, export filter tree, size display,
-- export in steps, extended export through the Companion (order + download link, no URL opening).
local S=ns.UI.Standalone
local L=ns.Locale
local X=ns.AIExport
local function T(key,...) return L.get(key,...) end

local TEXT={
    de={EX_PROFILE="Profil",EX_PERIOD="Zeitraum",PROFILE_compact="Kompakt",PROFILE_detailed="Detailliert",
        PROFILE_complete="Vollständig",PROFILE_custom="Benutzerdefiniert",RANGE_today="Heute",RANGE_7="7 Tage",
        RANGE_30="30 Tage",RANGE_90="90 Tage",RANGE_all="Alles",RANGE_custom="Eigener",EX_OPTIMIZE="Zeitraum optimieren",EX_FITTING="Passenden Zeitraum berechnen …",EX_FIT_CHANGED="Auswahl geändert. Bitte erneut optimieren.",SPAN_D="Tage",SPAN_H="Stunden",SPAN_M="Minuten",SPAN_S="Sekunden",EX_FIT_EMPTY="Der Exportkopf passt. Kein Ereignis passt in die Auswahl oder das gewählte Ziel.",EX_FIT_OK="Passt: die letzten %s (%s bis %s), %s Ereignisse, %d %% des Ziels.",
        EX_PERIOD_TEXT="%s bis %s",EX_START="Beginn",EX_TODAY="heute",EX_PSEUDO="Namen pseudonymisieren",
        EX_TARGET="Ziel: %s",TARGET_small="kleines Chatfenster (≈ 32.000 Token)",TARGET_medium="großes Kontextfenster (≈ 128.000 Token)",
        TARGET_large="sehr großes Kontextfenster (≈ 200.000 Token)",TARGET_copy="Höchstmenge zum Kopieren im Spiel",
        EX_SIZE="≈ %s · ≈ %s Token · %s Ereignisse · Ziel ≈ %s (Schätzung, wird mit jedem Export genauer)",
        EX_RUN="KI-Export erstellen",EX_RUNNING="Export läuft … %d %%",EX_EXTENDED="Erweiterter Export …",
        BLOCK_journal="Das Journal ist noch nicht bereit.",BLOCK_running="Ein Export läuft bereits.",
        BLOCK_empty="Im gewählten Zeitraum gibt es keine Daten dieser Auswahl.",
        BLOCK_too_large="Zu groß zum Kopieren im Spiel. Zeitraum optimieren, Auswahl verkleinern oder den erweiterten Export nutzen.",
        EX_OVER="Größer als das Ziel. „Zeitraum optimieren“ passt den Zeitraum an.",EX_READY="Bereit.",
        EX_DONE="Fertig: %s Ereignisse, %s. Mit Strg+C kopieren und in die KI einfügen.",EX_FAILED="Export fehlgeschlagen: %s",
        EX_LONG="Das Fenster zeigt nur den Anfang; Strg+C kopiert trotzdem den ganzen Text.",
        EX_WINDOW="Dossier KI-Export",EX_NO_OPTIMUM="Selbst die jüngste Sekunde dieser Auswahl ist zu groß. Weniger Datentypen oder ein größeres Ziel wählen.",
        DLG_TITLE="Erweiterter Export mit dem Dossier Companion",
        DLG_TEXT="Größere Exporte, archivierte Daten und Dateien erstellt der Dossier Companion (Windows) außerhalb des Spiels. Add-ons dürfen keine Webseiten öffnen: Der Link unten ist markiert, mit Strg+C kopieren und im Browser einfügen.\n\nDein Exportauftrag wird in den gespeicherten Add-on-Daten abgelegt. Das Spiel schreibt diese Daten erst beim Neuladen der Oberfläche oder beim Ausloggen; danach findet der Companion den Auftrag.",
        DLG_RETRY="Jetzt Oberfläche neu laden",DLG_CLOSE="Schließen",
        DLG_QUEUED="Auftrag angelegt. Bleibt dieses Fenster offen, nach dem Kampf neu laden oder /reload eingeben. Danach im Companion „Offene Exportaufträge ausführen“ wählen.",
        DLG_QUEUE_RELOAD="Exportauftrag anlegen und neu laden",
        DLG_RELOAD_HINT="Ein Klick legt den Auftrag an und lädt die Oberfläche neu (wie /reload). Danach den Companion starten."},
    en={EX_PROFILE="Profile",EX_PERIOD="Period",PROFILE_compact="Compact",PROFILE_detailed="Detailed",
        PROFILE_complete="Complete",PROFILE_custom="Custom",RANGE_today="Today",RANGE_7="7 days",
        RANGE_30="30 days",RANGE_90="90 days",RANGE_all="All",RANGE_custom="Custom",EX_OPTIMIZE="Optimize period",EX_FITTING="Finding a period that fits …",EX_FIT_CHANGED="Selection changed. Optimize again.",SPAN_D="days",SPAN_H="hours",SPAN_M="minutes",SPAN_S="seconds",EX_FIT_EMPTY="The export header fits. No event matches the selection or fits the target.",EX_FIT_OK="Fits: the last %s (%s to %s), %s events, %d %% of the target.",
        EX_PERIOD_TEXT="%s to %s",EX_START="start",EX_TODAY="today",EX_PSEUDO="Pseudonymize names",
        EX_TARGET="Target: %s",TARGET_small="small chat window (≈ 32,000 tokens)",TARGET_medium="large context window (≈ 128,000 tokens)",
        TARGET_large="very large context window (≈ 200,000 tokens)",TARGET_copy="maximum for copying in the game",
        EX_SIZE="≈ %s · ≈ %s tokens · %s events · target ≈ %s (estimate, improves with every export)",
        EX_RUN="Create AI export",EX_RUNNING="Exporting … %d %%",EX_EXTENDED="Extended export …",
        BLOCK_journal="The journal is not ready yet.",BLOCK_running="An export is already running.",
        BLOCK_empty="There is no data of this selection in the chosen period.",
        BLOCK_too_large="Too large to copy in the game. Optimize the period, reduce the selection or use the extended export.",
        EX_OVER="Larger than the target. \"Optimize period\" adjusts the period.",EX_READY="Ready.",
        EX_DONE="Done: %s events, %s. Copy with Ctrl+C and paste into the AI.",EX_FAILED="Export failed: %s",
        EX_LONG="The window shows only the beginning; Ctrl+C still copies the whole text.",
        EX_WINDOW="Dossier AI export",EX_NO_OPTIMUM="Even the newest second exceeds the target. Select fewer data types or a larger target.",
        DLG_TITLE="Extended export with the Dossier Companion",
        DLG_TEXT="Larger exports, archived data and files are created by the Dossier Companion (Windows) outside the game. Add-ons may not open web pages: the link below is selected, copy it with Ctrl+C and paste it into your browser.\n\nYour export order is stored in the saved add-on data. The game writes that data only when the interface reloads or you log out; the Companion finds the order afterwards.",
        DLG_RETRY="Reload interface now",DLG_CLOSE="Close",
        DLG_QUEUED="Order saved. If this window stays open, reload after combat or enter /reload. Then run the export orders in the Companion.",
        DLG_QUEUE_RELOAD="Create export order and reload",
        DLG_RELOAD_HINT="One click creates the order and reloads the interface (like /reload). Then start the Companion."},
}
for lang,t in pairs(TEXT) do for k,v in pairs(t) do L.TEXT[lang][k]=v end end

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

local function segment(parent,ids,prefix,onClick)
    local Theme=ns.Theme
    local buttons,prev={},nil
    for _,id in ipairs(ids) do
        local b=Theme.CreateButton(parent,T(prefix..id),96,22,"default",function() onClick(id) end)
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
    local d=Theme.CreateWindow("DossierExportCompanionDialog",560,330)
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
    view.ranges=segment(view,{"today","7","30","90","all"},"RANGE_",function(id) X.setRange(id); view.update() end)
    view.ranges[1]:SetPoint("LEFT",periodLabel,"RIGHT",4,0)
    local optimize=Theme.CreateButton(view,T("EX_OPTIMIZE"),150,22,"default",function()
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
            end
        end)
        if ok and X.fitting then view.update(true)
        elseif not ok and err=="journal" then view.message:SetText(T("BLOCK_journal")) end
    end)
    optimize:SetPoint("TOPLEFT",0,-60)
    view.optimize=optimize
    view.periodText=Theme.CreateText(view,"GameFontHighlightSmall","text")
    view.periodText:SetPoint("LEFT",optimize,"RIGHT",8,0)
    local pseudo=Theme.CreateCheckbox(view,T("EX_PSEUDO"),function(self)
        X.settings().pseudonymize=self:GetChecked() and true or false
    end)
    pseudo:SetPoint("TOPLEFT",0,-86)
    view.pseudo=pseudo
    local target=Theme.CreateButton(view,"",300,22,"default",function()
        local s=X.settings()
        local order={small="medium",medium="large",large="copy",copy="small"}
        s.target=order[s.target] or "medium"
        view.update()
    end)
    target:SetPoint("TOPRIGHT",0,-85)
    view.target=target
    local search=S.SearchBox(view,300,function(text) view.tree:SetQuery(text) end)
    search:SetPoint("TOPLEFT",0,-114)
    local tree=ns.UI.Tree.Create(view,exportModel(view))
    tree.box:SetPoint("TOPLEFT",0,-142); tree.box:SetPoint("BOTTOMRIGHT",0,96)
    view.tree=tree
    view.size=Theme.CreateText(view,"GameFontHighlightSmall","text")
    view.size:SetPoint("BOTTOMLEFT",0,76); view.size:SetPoint("RIGHT",0,0); view.size:SetJustifyH("LEFT")
    local bar=Theme.CreatePanel(view,"dark","border")
    bar:SetPoint("BOTTOMLEFT",0,62); bar:SetPoint("RIGHT",0,0); bar:SetHeight(8)
    local fill=bar:CreateTexture(nil,"ARTWORK")
    fill:SetTexture("Interface\\Buttons\\WHITE8x8"); fill:SetPoint("TOPLEFT",1,-1); fill:SetPoint("BOTTOMLEFT",1,1)
    view.bar,view.fill=bar,fill
    view.message=Theme.CreateText(view,"GameFontHighlightSmall","muted")
    view.message:SetPoint("BOTTOMLEFT",0,42); view.message:SetPoint("RIGHT",0,0); view.message:SetJustifyH("LEFT")
    local run
    run=Theme.CreateButton(view,T("EX_RUN"),200,28,"primary",function()
        local ok,err=X.run({
            onProgress=function(done,total) run:SetLabel(T("EX_RUNNING",math.floor(done*100/math.max(total,1)))) end,
            onDone=function(text,info)
                run:SetLabel(T("EX_RUN"))
                view.message:SetText(T("EX_DONE",L.number(info.rows),L.bytes(info.bytes))..
                    ((info.bytes or 0)>X.SHOW_LIMIT and " "..T("EX_LONG") or ""))
                local frame=ns.UI.ExportFrame
                if frame then
                    frame:ShowText(text,T("EX_WINDOW"),false)
                    if frame.frame and frame.frame.Raise then frame.frame:Raise() end
                end
                view.update(true)
            end,
            onError=function(e)
                run:SetLabel(T("EX_RUN")); view.update()
                view.message:SetText(e=="too-large" and T("BLOCK_too_large") or T("EX_FAILED",tostring(e)))
            end,
        })
        if not ok then view.message:SetText(T("EX_FAILED",tostring(err))) end
        view.update(true)
    end)
    run:SetPoint("BOTTOMLEFT",0,4)
    view.run=run
    local extended=Theme.CreateButton(view,T("EX_EXTENDED"),180,28,"default",function() S.ShowCompanionDialog() end)
    extended:SetPoint("LEFT",run,"RIGHT",10,0)
    view.extended=extended

    function view.update(keepMessage)
        local Theme=ns.Theme
        local s=X.settings()
        view.profiles.mark(s.profile)
        view.ranges.mark(s.range)
        local from,to=X.period()
        if s.fit then
            local format=date or os.date
            from,to=format("%d.%m.%Y %H:%M:%S",s.fit.lo),format("%d.%m.%Y %H:%M:%S",s.fit.hi)
        end
        view.periodText:SetText(T("EX_PERIOD_TEXT",from or T("EX_START"),to or T("EX_TODAY")))
        view.optimize:SetEnabled(not X.running and not X.fitting)
        view.pseudo:SetChecked(s.pseudonymize==true)
        view.target:SetLabel(T("EX_TARGET",T("TARGET_"..s.target)))
        local e=X.estimate()
        local limit=X.targetBytes(s.target)
        view.size:SetText(T("EX_SIZE",L.bytes(e.bytes),L.number(e.tokens),L.number(e.rows),L.bytes(limit)))
        local share=math.min(e.bytes/math.max(limit,1),1)
        local width=(view.bar:GetWidth() or 0)-2
        view.fill:SetWidth(math.max(width*share,1))
        view.fill:SetVertexColor(Theme.Color(e.bytes>limit and "warning" or "accent"))
        local blocked=X.blocked()
        if blocked then
            view.run:Disable()
            if not keepMessage or blocked~="running" then view.message:SetText(T("BLOCK_"..blocked:gsub("%-","_"))) end
        else
            view.run:Enable()
            if not keepMessage then view.message:SetText(e.bytes>limit and T("EX_OVER") or T("EX_READY")) end
        end
        view.tree:Refresh()
    end
end

S.RegisterPage("export","NAV_EXPORT",build,function(view) view.update() end)
