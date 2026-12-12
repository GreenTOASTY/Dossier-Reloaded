local _,ns=...
-- P6.6 Page "Storage" of the new Dossier window: current size, personal growth, preliminary forecast
-- with warning stages, largest data types and what can be done (switch off, export, Companion).
local S=ns.UI.Standalone
local L=ns.Locale
local F=ns.Forecast
local function T(key,...) return L.get(key,...) end

local TEXT={
    de={ST_NOW="Aktueller Stand",ST_GROWTH="Dein Wachstum",ST_FORECAST="Prognose (vorläufig)",ST_LARGEST="Datentypen der letzten 30 Tage",
        ST_FILES="Lokale Dateien",ST_MEASURED="Zuletzt mit dem Companion gemessen: %s",
        ST_NO_MEASURE="Noch keine Messung. Nach dem Archivieren im Companion erscheint sie im Spiel.",
        ST_FILE_LINE="%s: %s",ST_FILE_UNKNOWN="unbekannt",ST_RAM="Dossier-Arbeitsspeicher: nicht messbar",ST_RAM_NOW="Dossier-Arbeitsspeicher (Lua, jetzt gemessen): %s",ST_RAM_HISTORY="%s, davon Dossier_History %s",ST_RAM_COMBAT="Dossier-Arbeitsspeicher: wird außerhalb des Kampfes gemessen",
        ST_FILE_SUM="Summe erfasster Dateigrößen",ST_DISK="Belegter Plattenplatz dieser Dateien (nach Clustern, jede Datei einmal)",ST_PARTIAL_SUM="Teilsumme erfasster Dateigrößen",
        ST_FILE_SIZES="Logische Dateigrößen ohne Dateisystem-Overhead. Archiv, Historie und Exporte sind eigene Dateien; ihre Inhalte überschneiden sich.",
        ST_FILE_saves="Dossier-SavedVariables und .bak",ST_FILE_combat="Combat Log im Spielordner",
        ST_FILE_archiveBytes="Journalarchiv des zuletzt archivierten Kontos",ST_FILE_historyBytes="Dossier_History",
        ST_FILE_vault="Gemeinsame Sicherung von Journal und Combat Log",
        ST_FILE_sqlite="SQLite-Analysen im aktuellen Exportordner",ST_FILE_zipBytes="ZIP-Pakete im aktuellen Exportordner",
        ST_SORT="Sortierung: %s", ST_SORT_bytes_desc="Speicher ↓",ST_SORT_bytes_asc="Speicher ↑",
        ST_SORT_rows_desc="Ereignisse ↓",ST_SORT_rows_asc="Ereignisse ↑",
        ST_SORT_name="Alphabetisch",ST_SORT_category="Kategorien", ST_UNKNOWN="Sonstige",
        ST_BREAKDOWN="%s: %s · %s Ereignisse%s",ST_BREAKDOWN_EMPTY="Für diesen Zeitraum liegen keine Messwerte vor.",
        ST_SIZE="Gespeichert im Spiel: ≈ %s · %s Ereignisse · %s archiviert",ST_STAGE="Stufe: %s",
        STAGE_ok="unbedenklich",STAGE_notice="Hinweis",STAGE_warning="Warnung",STAGE_critical="kritisch",
        ST_RATE="≈ %s je Spielstunde · ≈ %s Spielzeit je Tag · ≈ %s je Tag",
        ST_BASIS="Grundlage: %s Spieltage, %s gespielt",
        QUALITY_default="Noch zu wenig Daten: Startwerte aus einer Messung, die Prognose wird mit jedem Spieltag genauer.",
        QUALITY_few="Wenige Daten: Prognose noch grob, sie passt sich mit jedem Spieltag an.",
        QUALITY_good="Prognose aus deinen eigenen Daten; sie passt sich laufend an.",
        ST_HOURS="Annahme Spielzeit: %s",ST_HOURS_auto="automatisch",ST_HOURS_N="%s h je Tag",
        H_7="7 Tage",H_30="30 Tage",H_90="90 Tage",H_182="6 Monate",H_365="1 Jahr",H_730="2 Jahre",H_1825="5 Jahre",
        ST_ROW="%s: ≈ %s (%s)",ST_NEXT="Nächste Stufe „%s“ in etwa %s Tagen.",ST_NONEXT="Keine weitere Stufe in Sicht.",
        ST_TYPE="%s: %s",ST_ADVICE_ok="Alles im grünen Bereich.",
        ST_ADVICE_notice="Tipp: Mit dem Companion lassen sich ältere Daten verlustfrei archivieren; das Spiel lädt dann schneller.",
        ST_ADVICE_warning="Empfehlung: Ältere Daten mit dem Companion archivieren oder große Datentypen in „Aufzeichnung“ abschalten.",
        ST_ADVICE_critical="Dringend: Die gespeicherten Daten sind sehr groß. Mit dem Companion archivieren oder große Datentypen abschalten.",
        ST_TO_RECORDING="Aufzeichnung anpassen",ST_TO_COMPANION="Companion …",
        ST_NOTE="Schwellen sind vorläufig (Ladezeitmessung steht aus) und lassen sich später anpassen.",
        ST_KEEP="Im Spiel behalten: %s",KEEP_default="neueste 50.000 Ereignisse (Standard)",KEEP_days="letzte %d Tage",
        KEEP_events="neueste %s Ereignisse",ST_STEADY="Mit regelmäßigem Archivieren durch den Companion pendelt sich die Spieldatei bei ≈ %s ein.",
        ST_ARCHIVED="Archiviert und aus dem Spiel entfernt: %s Ereignisse%s. Entfernt wird nur, was im Archiv geprüft gesichert ist.",
        ST_ARCHIVE_ID=" (Archiv %s)",
        ST_LIMIT="Ladegrenze des Spiels: %s belegt (%s von %s verschiedenen Werten)",ST_LIMIT_WAIT="Ladegrenze des Spiels: wird gezählt …",
        ST_LIMIT_HINT="Über der Grenze verwirft das Spiel die ganze Speicherdatei. Ab 90 % zeichnet Dossier nur noch das Kompaktprofil auf, ab 97 % nur Notwendiges.",
        STAGE_protect="Schutz aktiv: nur Kompaktprofil",STAGE_emergency="Notschutz: nur Notwendiges",
        ST_ADVICE_protect="Dringend: Die Speicherdatei ist fast voll. Bitte den Companion ausführen (Archivieren und Entlasten); danach zeichnet Dossier wieder alles auf.",
        ST_ADVICE_emergency="Sofort: Die Speicherdatei ist fast an der Ladegrenze. Den Companion ausführen, bevor du weiterspielst."},
    en={ST_NOW="Current state",ST_GROWTH="Your growth",ST_FORECAST="Forecast (preliminary)",ST_LARGEST="Data types in the last 30 days",
        ST_FILES="Local files",ST_MEASURED="Last measured by the Companion: %s",
        ST_NO_MEASURE="No measurement yet. Archive with the Companion to see it in the game.",
        ST_FILE_LINE="%s: %s",ST_FILE_UNKNOWN="unknown",ST_RAM="Dossier memory usage: not available",ST_RAM_NOW="Dossier memory usage (Lua, measured now): %s",ST_RAM_HISTORY="%s, of which Dossier_History %s",ST_RAM_COMBAT="Dossier memory usage: measured outside combat",
        ST_FILE_SUM="Total measured file sizes",ST_DISK="Disk space these files occupy (by cluster, each file once)",ST_PARTIAL_SUM="Subtotal of measured file sizes",
        ST_FILE_SIZES="Logical file sizes exclude filesystem overhead. Archive, history and exports are separate files with overlapping contents.",
        ST_FILE_saves="Dossier SavedVariables and .bak",ST_FILE_combat="Combat Log in the game folder",
        ST_FILE_archiveBytes="Journal archive for the last archived account",ST_FILE_historyBytes="Dossier_History",
        ST_FILE_vault="Combined journal and Combat Log backup",
        ST_FILE_sqlite="SQLite analyses in the current export folder",ST_FILE_zipBytes="ZIP packages in the current export folder",
        ST_SORT="Sort: %s", ST_SORT_bytes_desc="Storage ↓",ST_SORT_bytes_asc="Storage ↑",
        ST_SORT_rows_desc="Events ↓",ST_SORT_rows_asc="Events ↑",
        ST_SORT_name="Alphabetical",ST_SORT_category="Categories", ST_UNKNOWN="Other",
        ST_BREAKDOWN="%s: %s · %s events%s",ST_BREAKDOWN_EMPTY="No measurements are available for this period.",
        ST_SIZE="Stored in the game: ≈ %s · %s events · %s archived",ST_STAGE="Stage: %s",
        STAGE_ok="fine",STAGE_notice="notice",STAGE_warning="warning",STAGE_critical="critical",
        ST_RATE="≈ %s per played hour · ≈ %s played per day · ≈ %s per day",
        ST_BASIS="Basis: %s days played, %s played",
        QUALITY_default="Not enough data yet: start values from a measurement; the forecast improves with every day played.",
        QUALITY_few="Little data: the forecast is rough and adapts with every day played.",
        QUALITY_good="Forecast from your own data; it keeps adapting.",
        ST_HOURS="Assumed play time: %s",ST_HOURS_auto="automatic",ST_HOURS_N="%s h per day",
        H_7="7 days",H_30="30 days",H_90="90 days",H_182="6 months",H_365="1 year",H_730="2 years",H_1825="5 years",
        ST_ROW="%s: ≈ %s (%s)",ST_NEXT="Next stage \"%s\" in about %s days.",ST_NONEXT="No further stage ahead.",
        ST_TYPE="%s: %s",ST_ADVICE_ok="All fine.",
        ST_ADVICE_notice="Tip: the Companion can archive older data without loss; the game then loads faster.",
        ST_ADVICE_warning="Recommendation: archive older data with the Companion or switch off large data types in \"Recording\".",
        ST_ADVICE_critical="Urgent: the stored data is very large. Archive with the Companion or switch off large data types.",
        ST_TO_RECORDING="Adjust recording",ST_TO_COMPANION="Companion …",
        ST_NOTE="Thresholds are preliminary (load time measurement pending) and can be adjusted later.",
        ST_KEEP="Keep in the game: %s",KEEP_default="newest 50,000 events (default)",KEEP_days="last %d days",
        KEEP_events="newest %s events",ST_STEADY="With regular archiving by the Companion the save file settles at about %s.",
        ST_ARCHIVED="Archived and removed from the game: %s events%s. Only data verified in the archive is removed.",
        ST_ARCHIVE_ID=" (archive %s)",
        ST_LIMIT="Game load limit: %s used (%s of %s distinct values)",ST_LIMIT_WAIT="Game load limit: counting …",
        ST_LIMIT_HINT="Above the limit the game discards the whole save file. From 90 % on Dossier records only the compact profile, from 97 % on only what is necessary.",
        STAGE_protect="Protection on: compact profile only",STAGE_emergency="Emergency protection: necessary only",
        ST_ADVICE_protect="Urgent: the save file is almost full. Please run the Companion (archive and relieve); Dossier then records everything again.",
        ST_ADVICE_emergency="Now: the save file is close to the load limit. Run the Companion before you play on."},
}
for lang,t in pairs(TEXT) do for k,v in pairs(t) do L.TEXT[lang][k]=v end end

local HOURS={"auto",1,2,4,8}
-- BL-13: the client's own per-add-on Lua memory figure. The scan walks every add-on, so it runs only
-- while this page is refreshed, at most every 10 seconds and never in combat.
local RAM_SECONDS=10
local ramAt,ramText
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,value=pcall(fn,...)
    if ok then return value end
end
local function memoryText()
    if type(UpdateAddOnMemoryUsage)~="function" or type(GetAddOnMemoryUsage)~="function" then return T("ST_RAM") end
    local now=tonumber(call(GetTime)) or 0
    if ramText and ramAt and now-ramAt<RAM_SECONDS then return ramText end
    if call(InCombatLockdown)==true or call(UnitAffectingCombat,"player")==true then return ramText or T("ST_RAM_COMBAT") end
    call(UpdateAddOnMemoryUsage)
    local kb=tonumber(call(GetAddOnMemoryUsage,"Dossier"))
    if not kb or kb<0 then return T("ST_RAM") end
    local text=L.bytes(math.floor(kb*1024))
    local history=tonumber(call(GetAddOnMemoryUsage,"Dossier_History"))
    if history and history>0 then text=T("ST_RAM_HISTORY",L.bytes(math.floor((kb+history)*1024)),L.bytes(math.floor(history*1024))) end
    ramAt,ramText=now,T("ST_RAM_NOW",text)
    return ramText
end
local STORAGE_FIELDS={"saves","combat","archiveBytes","historyBytes","vault","sqlite","zipBytes"}
local SORTS={"bytes_desc","bytes_asc","rows_desc","rows_asc","name","category"}
local function breakdown(mode)
    local K=ns.Catalog
    local list=F.volumeByType()
    local total=0
    for _,e in ipairs(list) do
        local entry=K.types[e.kind]
        e.label=entry and L.label(entry) or e.kind
        local categories={}
        for _,id in ipairs(K.path(entry and entry.category)) do
            if id~="all" and K.categories[id] then categories[#categories+1]=L.label(K.categories[id]) end
        end
        e.category=#categories>0 and table.concat(categories," / ") or T("ST_UNKNOWN")
        total=total+e.bytes
    end
    local field,direction=mode:match("^(%a+)_(%a+)$")
    table.sort(list,function(a,b)
        if field and a[field]~=b[field] then
            if direction=="asc" then return a[field]<b[field] end
            return a[field]>b[field]
        end
        if mode=="category" and a.category~=b.category then return a.category<b.category end
        local x,y=a.label:lower(),b.label:lower()
        if x~=y then return x<y end
        return a.kind<b.kind
    end)
    return list,total
end

-- M4e: the page scrolls and its cards grow with their text, so nothing overlaps in a small window
-- (ingame report enhanced.52). view.layout() stacks the lines after each refresh and on resize.
local function card(parent,title,anchor)
    local Theme=ns.Theme
    local c=Theme.CreateCard(parent,title)
    if anchor then c:SetPoint("TOPLEFT",anchor,"BOTTOMLEFT",0,-10) else c:SetPoint("TOPLEFT") end
    c:SetPoint("RIGHT"); c:SetHeight(60)
    c.lines={}
    return c
end
local function line(parent,font,color)
    local t=ns.Theme.CreateText(parent,font or "GameFontHighlightSmall",color or "text")
    t:SetPoint("RIGHT",-12,0); t:SetJustifyH("LEFT")
    parent.lines[#parent.lines+1]=t
    return t
end
local function height(t)
    local h=tonumber(t:GetStringHeight()) or 14
    return math.max(12,h)
end
-- two columns when there is room, one otherwise
local function grid(parent,list,y,width)
    local cols=(width or 700)>=620 and 2 or 1
    local colW=math.floor(((width or 700)-24)/cols)
    for i,t in ipairs(list) do
        local col=(i-1)%cols
        local row=math.floor((i-1)/cols)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT",12+col*colW,y-row*18)
        t:SetWidth(colW-12)
    end
    return y-math.ceil(#list/cols)*18
end

local function build(view)
    local Theme=ns.Theme
    local scroll=CreateFrame("ScrollFrame",nil,view,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT"); scroll:SetPoint("BOTTOMRIGHT",-24,40)
    local content=CreateFrame("Frame",nil,scroll)
    content:SetSize(700,600)
    scroll:SetScrollChild(content)
    view.scroll,view.content=scroll,content
    local now=card(content,T("ST_NOW"))
    view.size=line(now,"GameFontHighlight")
    view.stage=line(now)
    view.limit=line(now)
    view.limitHint=line(now,nil,"muted")
    local files=card(content,T("ST_FILES"),now)
    view.fileDate=line(files,nil,"muted")
    view.fileSizes={}
    for _,key in ipairs(STORAGE_FIELDS) do view.fileSizes[key]=line(files) end
    view.fileSum=line(files,"GameFontHighlight")
    view.disk=line(files)
    view.fileNote=line(files,nil,"muted")
    view.memory=line(files,nil,"muted")
    local growth=card(content,T("ST_GROWTH"),files)
    view.rate=line(growth)
    view.basis=line(growth,nil,"muted")
    view.quality=line(growth,nil,"muted")
    local hours=Theme.CreateButton(growth,"",190,22,"default",function()
        local s=F.settings()
        local idx=1
        for i,h in ipairs(HOURS) do if tostring(h)==tostring(s.hours) then idx=i end end
        s.hours=HOURS[idx%#HOURS+1]
        view.refresh()
    end)
    hours:SetPoint("TOPRIGHT",-10,-6)
    view.hours=hours
    local forecast=card(content,T("ST_FORECAST"),growth)
    view.rows={}
    for i=1,#F.HORIZONS do
        local t=Theme.CreateText(forecast,"GameFontHighlightSmall","text")
        t:SetJustifyH("LEFT"); t:SetWordWrap(false)
        view.rows[i]=t
    end
    view.next=Theme.CreateText(forecast,"GameFontHighlightSmall","muted")
    view.note=Theme.CreateText(forecast,"GameFontHighlightSmall","muted")
    local largest=card(content,T("ST_LARGEST"),forecast)
    view.types={}
    view.sort=Theme.CreateButton(largest,"",220,22,"default",function()
        local settings=F.settings()
        local idx=1
        for i,mode in ipairs(SORTS) do if mode==settings.breakdownSort then idx=i; break end end
        settings.breakdownSort=SORTS[idx%#SORTS+1]
        view.refresh()
    end)
    view.sort:SetPoint("TOPLEFT",12,-30)
    local function setBreakdownRow(index,text,indent,color)
        local row=view.types[index]
        if not row then
            row=Theme.CreateText(largest,"GameFontHighlightSmall","text")
            row:SetJustifyH("LEFT"); row:SetWordWrap(false)
            view.types[index]=row
        end
        row:SetText(text)
        row:SetTextColor(Theme.Color(color))
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT",12+indent,-60-(index-1)*18)
        row:SetPoint("RIGHT",-12,0)
        row:Show()
    end
    view.advice=Theme.CreateText(content,"GameFontHighlightSmall","text")
    view.advice:SetPoint("TOPLEFT",largest,"BOTTOMLEFT",0,-12); view.advice:SetPoint("RIGHT"); view.advice:SetJustifyH("LEFT")
    view.archived=Theme.CreateText(content,"GameFontHighlightSmall","muted")
    view.archived:SetPoint("TOPLEFT",view.advice,"BOTTOMLEFT",0,-8); view.archived:SetPoint("RIGHT"); view.archived:SetJustifyH("LEFT")
    view.steady=Theme.CreateText(content,"GameFontHighlightSmall","text")
    view.steady:SetPoint("TOPLEFT",view.archived,"BOTTOMLEFT",0,-6); view.steady:SetPoint("RIGHT"); view.steady:SetJustifyH("LEFT")
    local keep=Theme.CreateButton(view,"",320,26,"default",function() F.cycleRetention(); view.refresh() end)
    keep:SetPoint("BOTTOMRIGHT",0,4)
    view.keep=keep
    local toRecording=Theme.CreateButton(view,T("ST_TO_RECORDING"),180,26,"default",function() S.Select("recording") end)
    toRecording:SetPoint("BOTTOMLEFT",0,4)
    local toCompanion=Theme.CreateButton(view,T("ST_TO_COMPANION"),150,26,"default",function() S.ShowCompanionDialog() end)
    toCompanion:SetPoint("LEFT",toRecording,"RIGHT",8,0)
    view.cards={now=now,files=files,growth=growth,forecast=forecast,largest=largest}

    function view.layout()
        local width=tonumber(scroll:GetWidth()) or 700
        content:SetWidth(width)
        local total=0
        for _,c in ipairs({now,files,growth}) do
            local y=-28
            for i,t in ipairs(c.lines) do
                t:ClearAllPoints()
                -- the play time button sits top right in "growth": keep the first line clear of it
                if t:IsShown() then
                    t:SetPoint("TOPLEFT",12,y); t:SetPoint("RIGHT",(c==growth and i==1) and -210 or -12,0)
                    y=y-height(t)-4
                end
            end
            c:SetHeight(-y+8)
            total=total+(-y+8)+10
        end
        local y=grid(forecast,view.rows,-28,width)-4
        for _,t in ipairs({view.next,view.note}) do
            t:ClearAllPoints(); t:SetPoint("TOPLEFT",12,y); t:SetPoint("RIGHT",-12,0)
            y=y-height(t)-4
        end
        forecast:SetHeight(-y+8)
        total=total+(-y+8)+10
        y=-60-(view.typeCount or 0)*18
        largest:SetHeight(-y+10)
        total=total+(-y+10)+12
        total=total+height(view.advice)+8+height(view.archived)+6+height(view.steady)+8
        content:SetHeight(math.max(1,total))
    end
    scroll:SetScript("OnSizeChanged",function() view.layout() end)

    function view.refresh()
        local J=ns.ReloadedJournal
        local store=J and J.store
        local f=F.forecast()
        local m=f.model
        view.size:SetText(T("ST_SIZE",L.bytes(f.current),L.number(store and store.size or 0),L.number(store and store.base or 0)))
        -- the load limit (distinct values, ns.StorageGuard) decides; the byte stage only adds load time
        local G=ns.StorageGuard
        local g=G and G.status()
        local rank={ok=0,notice=1,warning=2,critical=3,protect=3,emergency=4}
        local stage=f.stage
        if g and rank[g.stage]>=rank[stage] then stage=g.stage end
        view.stage:SetText(T("ST_STAGE",T("STAGE_"..stage)))
        view.stage:SetTextColor(Theme.Color((stage=="ok" and "text") or (stage=="notice" and "accent") or (stage=="warning" and "warning") or "danger"))
        if g then
            view.limit:SetText(T("ST_LIMIT",math.floor(g.share*100+0.5).." %",L.number(math.floor(g.count)),L.number(g.limit)))
        else
            view.limit:SetText(T("ST_LIMIT_WAIT"))
            if G and not G.running() then G.scan(function() if view:IsShown() then view.refresh() end end) end
        end
        view.limitHint:SetText(T("ST_LIMIT_HINT"))
        local measurement=ns.StorageReceipt
        local stamp=type(measurement)=="table" and measurement.version==1 and measurement.measuredAt
        local measured=type(stamp)=="number" and stamp>0 and stamp<4102444800
        view.fileDate:SetText(measured and T("ST_MEASURED",date("%d.%m.%Y %H:%M",stamp)) or T("ST_NO_MEASURE"))
        local total,known=0,0
        for _,key in ipairs(STORAGE_FIELDS) do
            local row=view.fileSizes[key]
            if measured then
                local value=measurement[key]
                local valid=type(value)=="number" and value>=0 and value<2^53
                if valid then total=total+value; known=known+1 end
                row:SetText(T("ST_FILE_LINE",T("ST_FILE_"..key),valid and L.bytes(value) or T("ST_FILE_UNKNOWN")))
                row:Show()
            else
                row:Hide()
            end
        end
        view.fileSum:SetShown(known>0)
        if known>0 then
            local label=known==#STORAGE_FIELDS and "ST_FILE_SUM" or "ST_PARTIAL_SUM"
            view.fileSum:SetText(T("ST_FILE_LINE",T(label),L.bytes(total)))
        end
        local disk=measured and measurement.diskBytes
        local diskValid=type(disk)=="number" and disk>=0 and disk<2^53
        view.disk:SetShown(diskValid)
        if diskValid then view.disk:SetText(T("ST_FILE_LINE",T("ST_DISK"),L.bytes(disk))) end
        view.fileNote:SetText(T("ST_FILE_SIZES"))
        view.fileNote:SetShown(measured)
        view.memory:SetText(memoryText())
        view.rate:SetText(T("ST_RATE",L.bytes(m.bytesPerHour),L.duration(m.hoursPerDay*3600),L.bytes(m.bytesPerDay)))
        view.basis:SetText(T("ST_BASIS",L.number(m.days),L.duration(m.hours*3600)))
        view.quality:SetText(T("QUALITY_"..m.quality))
        local s=F.settings()
        view.hours:SetLabel(T("ST_HOURS",s.hours=="auto" and T("ST_HOURS_auto") or T("ST_HOURS_N",tostring(s.hours))))
        for i,row in ipairs(f.rows) do
            view.rows[i]:SetText(T("ST_ROW",T("H_"..row.days),L.bytes(row.bytes),T("STAGE_"..row.stage)))
        end
        view.next:SetText(f.next and f.nextDays and T("ST_NEXT",T("STAGE_"..f.next),L.number(f.nextDays)) or T("ST_NONEXT"))
        view.note:SetText(T("ST_NOTE"))
        local mode=s.breakdownSort or SORTS[1]
        if not L.TEXT[L.lang()]["ST_SORT_"..mode] then mode=SORTS[1] end
        view.sort:SetLabel(T("ST_SORT",T("ST_SORT_"..mode)))
        local list,total=breakdown(mode)
        local category,index=nil,0
        for _,e in ipairs(list) do
            if mode=="category" and category~=e.category then
                category=e.category
                index=index+1
                setBreakdownRow(index,category,0,"accent")
            end
            index=index+1
            local share=total>0 and (" · "..L.number(math.floor(e.bytes*1000/total+0.5)/10).." %") or ""
            setBreakdownRow(index,T("ST_BREAKDOWN",e.label,L.bytes(e.bytes),L.number(e.rows),share),category and 12 or 0,"text")
        end
        if index==0 then index=1; setBreakdownRow(index,T("ST_BREAKDOWN_EMPTY"),0,"muted") end
        for i=index+1,#view.types do view.types[i]:Hide() end
        view.typeCount=index
        local worst=stage
        for _,row in ipairs(f.rows) do if row.days<=90 and row.stage~="ok" and worst=="ok" then worst="notice" end end
        view.advice:SetText(T("ST_ADVICE_"..worst))
        local r=F.retention()
        local keepText=r.mode=="days" and T("KEEP_days",r.days) or (r.mode=="events" and T("KEEP_events",L.number(r.events)) or T("KEEP_default"))
        view.keep:SetLabel(T("ST_KEEP",keepText))
        view.steady:SetText(T("ST_STEADY",L.bytes(F.steady(m))))
        local a=F.archived()
        view.archived:SetText(T("ST_ARCHIVED",L.number(a.removed),a.archive and T("ST_ARCHIVE_ID",a.archive) or ""))
        view.layout()
    end
end

S.RegisterPage("storage","NAV_STORAGE",build,function(view) view.refresh() end)
