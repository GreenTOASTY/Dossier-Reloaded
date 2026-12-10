local _,ns=...
-- P5.9 - Consent for the client's official combat log file (WoWCombatLog.txt). Dossier never
-- reads combat events itself (reserved for the Blizzard UI in Forever). It only asks the player
-- once per session and character whether the client should write its own combat log, and records
-- the decision and the resulting state. Choices: start now, do not start, optionally remembered
-- per character ("always" / "never"). /dossier combatlog on|off|always|never|ask|status.
-- No CVar is changed; advanced combat logging stays the player's own client setting.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read,bool=E.int,E.text,E.read,E.bool
local L={}
ns.CombatLogConsent=L

assert(J:RegisterType("combatlog.state@1","dossier.combatlog",
    {"action:text","mode:text?","remember:bool?","active:bool?","detail:text?","epoch:int?","ms:int?","anchor:ref?"}))

local function settings()
    if type(DossierDBChar)~="table" then return {mode="ask"} end
    local s=DossierDBChar.combatLog
    if type(s)~="table" or (s.mode~="ask" and s.mode~="always" and s.mode~="never") then
        s={mode="ask"}; DossierDBChar.combatLog=s
    end
    return s
end
L.settings=settings

local function record(action,f)
    if not J.active or J.loggingOut then return end
    f=f or {}
    local M=ns.MovementJournal
    if M then f.ms,f.anchor=M.now() end
    f.action,f.epoch,f.mode=action,int(read(time)),f.mode or settings().mode
    return J:Emit("combatlog.state@1",f,f.epoch)
end

local function say(message)
    local chat=DEFAULT_CHAT_FRAME
    if chat and type(chat.AddMessage)=="function" then pcall(chat.AddMessage,chat,"|cff66bbffDossier:|r "..message) end
end
L.say=say

function L.active()
    if type(LoggingCombat)~="function" then return nil end
    local ok,state=pcall(LoggingCombat)
    if ok then return bool(state) or (state==1) end
end

function L.set(on,action)
    local s=settings()
    if s.blocked then
        record(action,{active=L.active(),detail="call-blocked-before"})
        say("Das Kampfprotokoll kann von Dossier in diesem Client nicht geschaltet werden. Bitte selbst /combatlog eingeben.")
        return false
    end
    if type(LoggingCombat)~="function" then
        record(action,{detail="api-missing"})
        say("Kampfprotokoll nicht verfügbar. Bitte selbst /combatlog eingeben.")
        return false
    end
    local ok,err=pcall(LoggingCombat,on and true or false)
    local now=L.active()
    record(action,{active=now,detail=not ok and ("call-error: "..string.sub(tostring(err),1,160)) or nil})
    if now==on then
        say(on and "Kampfprotokoll läuft (Logs\\WoWCombatLog.txt). Beenden: /dossier combatlog off"
            or "Kampfprotokoll beendet.")
    else
        say("Kampfprotokoll konnte nicht geschaltet werden. Bitte selbst /combatlog eingeben.")
    end
    return now==on
end

-- The player's answer from the dialog (or a test).
function L.decide(start,remember)
    local s=settings()
    if remember then s.mode=start and "always" or "never" end
    if start then return L.set(true,remember and "start-always" or "start")
    else
        record(remember and "skip-never" or "skip",{remember=remember,active=L.active()})
        if remember then say("Kampfprotokoll wird nicht mehr angeboten. Ändern: /dossier combatlog ask") end
    end
end

local dialog
local function showDialog()
    if dialog then dialog:Show(); return end
    if type(CreateFrame)~="function" or not UIParent then return end
    local ok,frame=pcall(CreateFrame,"Frame","DossierCombatLogDialog",UIParent,"BackdropTemplate")
    if not ok or not frame then return end
    dialog=frame
    frame:SetSize(420,170); frame:SetPoint("TOP",UIParent,"TOP",0,-160); frame:SetFrameStrata("DIALOG")
    if frame.SetBackdrop then
        frame:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=32,
            insets={left=11,right=12,top=12,bottom=11}})
    end
    local label=frame:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    label:SetPoint("TOP",0,-22); label:SetWidth(380)
    label:SetText("Dossier: Soll der Client für diese Sitzung sein Kampfprotokoll schreiben (Logs\\WoWCombatLog.txt)?\n"..
        "Jederzeit auch per /dossier combatlog on | off | always | never | ask")
    local remember=CreateFrame("CheckButton",nil,frame,"UICheckButtonTemplate")
    remember:SetPoint("BOTTOMLEFT",24,46)
    local rememberText=frame:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    rememberText:SetPoint("LEFT",remember,"RIGHT",2,0)
    rememberText:SetText("Nicht mehr fragen (Auswahl für diesen Charakter merken)")
    local function button(label,x,start)
        local b=CreateFrame("Button",nil,frame,"UIPanelButtonTemplate")
        b:SetSize(150,24); b:SetPoint("BOTTOM",x,18); b:SetText(label)
        b:SetScript("OnClick",function()
            frame:Hide()
            L.decide(start,remember:GetChecked()==true)
            remember:SetChecked(false)
        end)
    end
    button("Starten",-80,true)
    button("Nicht starten",80,false)
    frame:Show()
end
L.showDialog=showDialog

local offered
local function offer(trigger)
    if offered or not J.active or not J.inWorld then return end
    offered=true
    local s=settings()
    -- The client state is not queried here: whether LoggingCombat is open to add-ons in Forever
    -- is unknown, so it is only called after a choice of the player (click, command, "always").
    if s.mode=="never" then record("never"); return end
    if s.blocked then
        record("offer-blocked")
        say("Kampfprotokoll bei Bedarf selbst mit /combatlog starten.")
        return
    end
    if s.mode=="always" then L.set(true,"auto-start"); return end
    record("offered",{detail=trigger})
    if C_Timer and C_Timer.After then C_Timer.After(3,showDialog) else showDialog() end
end
E.on("DOSSIER_SESSION_STARTED",function() offered=nil; offer("session-start") end)
E.on("PLAYER_ENTERING_WORLD",function() offer("enter-world") end)

-- Passive notice from the client when one of Dossier's calls was refused.
E.on("ADDON_ACTION_FORBIDDEN",function(addon,fn)
    if text(addon)~="Dossier" then return end
    fn=text(fn)
    record("forbidden",{detail=fn})
    if fn and fn:find("LoggingCombat",1,true) then settings().blocked=true end
end)

function L.command(arg)
    arg=arg or ""
    local s=settings()
    if arg=="on" then L.set(true,"command-on")
    elseif arg=="off" then L.set(false,"command-off")
    elseif arg=="always" or arg=="never" or arg=="ask" then
        s.mode=arg; record("mode-"..arg)
        say("Kampfprotokoll beim Login: "..({always="immer starten",never="nie starten",ask="jedes Mal fragen"})[arg])
    else
        local a=L.active()
        say("Kampfprotokoll "..(a and "läuft" or a==false and "aus" or "unbekannt")..", beim Login: "..s.mode
            ..(s.blocked and " (vom Client gesperrt)" or "")..". Befehle: on, off, always, never, ask")
    end
end
