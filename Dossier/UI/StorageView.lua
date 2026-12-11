local _,ns=...
-- P6.6 Page "Storage" of the new Dossier window: current size, personal growth, preliminary forecast
-- with warning stages, largest data types and what can be done (switch off, export, Companion).
local S=ns.UI.Standalone
local L=ns.Locale
local F=ns.Forecast
local function T(key,...) return L.get(key,...) end

local TEXT={
    de={ST_NOW="Aktueller Stand",ST_GROWTH="Dein Wachstum",ST_FORECAST="Prognose (vorläufig)",ST_LARGEST="Größte Datentypen, letzte 30 Tage",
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
    en={ST_NOW="Current state",ST_GROWTH="Your growth",ST_FORECAST="Forecast (preliminary)",ST_LARGEST="Largest data types, last 30 days",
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
    local growth=card(content,T("ST_GROWTH"),now)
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
    for i=1,6 do
        local t=Theme.CreateText(largest,"GameFontHighlightSmall","text")
        t:SetJustifyH("LEFT"); t:SetWordWrap(false)
        view.types[i]=t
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
    view.cards={now=now,growth=growth,forecast=forecast,largest=largest}

    function view.layout()
        local width=tonumber(scroll:GetWidth()) or 700
        content:SetWidth(width)
        local total=0
        for _,c in ipairs({now,growth}) do
            local y=-28
            for i,t in ipairs(c.lines) do
                t:ClearAllPoints()
                -- the play time button sits top right in "growth": keep the first line clear of it
                t:SetPoint("TOPLEFT",12,y); t:SetPoint("RIGHT",(c==growth and i==1) and -210 or -12,0)
                y=y-height(t)-4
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
        y=grid(largest,view.types,-28,width)
        largest:SetHeight(-y+10)
        total=total+(-y+10)+12
        total=total+height(view.advice)+8+height(view.archived)+6+height(view.steady)+8
        content:SetHeight(math.max(1,total))
    end
    scroll:SetScript("OnSizeChanged",function() view.layout() end)

    function view.refresh()
        local K=ns.Catalog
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
        local list=F.largest(6)
        for i=1,6 do
            local e=list[i]
            local entry=e and K.types[e.kind]
            view.types[i]:SetText(e and T("ST_TYPE",entry and L.label(entry) or e.kind,L.bytes(e.bytes)) or "")
        end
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
