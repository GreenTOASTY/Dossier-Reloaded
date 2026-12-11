local _,ns=...
-- P6.4 Texts of the new Dossier window in German and English. Language: DossierDB.ui.lang
-- ("auto", "de", "en"); "auto" follows the game client.
local L={}
ns.Locale=L

L.TEXT={
    de={
        TITLE="Dossier",SUBTITLE="Deine Spielhistorie, lokal und unter deiner Kontrolle",
        CLASSIC="Alte Ansicht",NEW_VIEW="Neue Ansicht",
        NAV_OVERVIEW="Übersicht",NAV_RECORDING="Aufzeichnung",NAV_EXPORT="KI-Export",NAV_STORAGE="Speicher",
        LANGUAGE="Sprache: %s",LANG_auto="Automatisch",LANG_de="Deutsch",LANG_en="English",
        OV_JOURNAL="Journal",OV_STATUS="Status: %s",OV_EVENTS="%s Ereignisse gespeichert, davon %s archiviert",
        OV_TODAY="Heute: %s Ereignisse, ca. %s, %s gespielt",OV_RECORDING="Aufzeichnung",
        OV_ALL_ON="Alle Datentypen werden aufgezeichnet.",OV_SOME_OFF="%d von %d abschaltbaren Datentypen sind aus.",
        OV_GLOBAL_OFF="Die Aufzeichnung ist ausgeschaltet. Nur technisch notwendige Daten werden geschrieben.",
        OV_ADJUST="Aufzeichnung anpassen",OV_EXPORT="KI-Export öffnen",OV_STORAGE="Speicher ansehen",
        REC_ACTIVE="Aufzeichnung aktiv",REC_SEARCH="Suchen, z. B. Gold, Beute, Position …",
        REC_EXPAND="Alles aufklappen",REC_COLLAPSE="Alles zuklappen",
        REC_HINT="Änderungen gelten sofort für neue Daten. Bereits gespeicherte Daten bleiben erhalten.",
        REC_ALSO_OFF="Ebenfalls aus, weil abhängig: %s",REC_NO_HITS="Keine Treffer.",
        REC_LAST30="%s · 30 Tage",
        TIP_ESSENTIAL="Technisch notwendig, immer an.",TIP_PERSONS="Enthält Namen anderer Spieler (nur lokal; Export optional pseudonymisiert).",
        TIP_TEXT="Enthält Spiel- oder Systemtext, nie Spielerchat.",TIP_VOLUME="Hohes Datenvolumen.",
        TIP_REQUIRES="Braucht: %s",TIP_DEPENDENTS="Wird gebraucht von: %s",TIP_REASON_requires="Aus, weil %s aus ist.",
        TIP_PROFILE="Im Exportprofil: %s",PROFILE_1="Kompakt",PROFILE_2="Detailliert",PROFILE_3="Vollständig",
        SOON="Dieser Bereich folgt in Kürze.",
    },
    en={
        TITLE="Dossier",SUBTITLE="Your play history, local and under your control",
        CLASSIC="Classic view",NEW_VIEW="New view",
        NAV_OVERVIEW="Overview",NAV_RECORDING="Recording",NAV_EXPORT="AI export",NAV_STORAGE="Storage",
        LANGUAGE="Language: %s",LANG_auto="Automatic",LANG_de="Deutsch",LANG_en="English",
        OV_JOURNAL="Journal",OV_STATUS="Status: %s",OV_EVENTS="%s events stored, %s of them archived",
        OV_TODAY="Today: %s events, about %s, %s played",OV_RECORDING="Recording",
        OV_ALL_ON="All data types are recorded.",OV_SOME_OFF="%d of %d switchable data types are off.",
        OV_GLOBAL_OFF="Recording is switched off. Only technically required data is written.",
        OV_ADJUST="Adjust recording",OV_EXPORT="Open AI export",OV_STORAGE="View storage",
        REC_ACTIVE="Recording on",REC_SEARCH="Search, e.g. gold, loot, position …",
        REC_EXPAND="Expand all",REC_COLLAPSE="Collapse all",
        REC_HINT="Changes apply to new data at once. Data already stored is kept.",
        REC_ALSO_OFF="Also off, because dependent: %s",REC_NO_HITS="No matches.",
        REC_LAST30="%s · 30 days",
        TIP_ESSENTIAL="Technically required, always on.",TIP_PERSONS="Contains names of other players (local only; export optionally pseudonymized).",
        TIP_TEXT="Contains game or system text, never player chat.",TIP_VOLUME="High data volume.",
        TIP_REQUIRES="Requires: %s",TIP_DEPENDENTS="Required by: %s",TIP_REASON_requires="Off because %s is off.",
        TIP_PROFILE="In export profile: %s",PROFILE_1="Compact",PROFILE_2="Detailed",PROFILE_3="Complete",
        SOON="This section follows shortly.",
    },
}

function L.lang()
    local ui=type(DossierDB)=="table" and DossierDB.ui
    local choice=type(ui)=="table" and ui.lang or "auto"
    if choice=="de" or choice=="en" then return choice end
    local locale=type(GetLocale)=="function" and GetLocale() or "enUS"
    return locale=="deDE" and "de" or "en"
end
function L.choice()
    local ui=type(DossierDB)=="table" and DossierDB.ui
    return type(ui)=="table" and ui.lang or "auto"
end
function L.cycle()
    DossierDB=DossierDB or {}
    DossierDB.ui=type(DossierDB.ui)=="table" and DossierDB.ui or {}
    local order={auto="de",de="en",en="auto"}
    DossierDB.ui.lang=order[L.choice()] or "auto"
end
function L.get(key,...)
    local t=L.TEXT[L.lang()] or L.TEXT.en
    local s=t[key] or L.TEXT.en[key] or key
    if select("#",...)>0 then return string.format(s,...) end
    return s
end
-- Catalog label or description in the chosen language.
function L.label(entry) return L.lang()=="de" and entry.de or entry.en end
function L.description(entry) return L.lang()=="de" and entry.descDe or entry.descEn end

-- Number and size formatting.
function L.number(n)
    local s=tostring(math.floor((n or 0)+0.5))
    local sep=L.lang()=="de" and "." or ","
    local out=s:reverse():gsub("(%d%d%d)","%1"..sep):reverse()
    return (out:gsub("^%"..sep,""))
end
function L.bytes(b)
    b=b or 0
    local dec=L.lang()=="de" and "," or "."
    local function f(v,unit) return (string.format("%.1f",v):gsub("%.",dec)).." "..unit end
    if b>=1048576 then return f(b/1048576,"MB") end
    if b>=1024 then return f(b/1024,"KB") end
    return math.floor(b).." B"
end
function L.duration(seconds)
    seconds=math.floor(seconds or 0)
    local h,m=math.floor(seconds/3600),math.floor(seconds%3600/60)
    if h>0 then return string.format("%d h %02d min",h,m) end
    return string.format("%d min",m)
end
