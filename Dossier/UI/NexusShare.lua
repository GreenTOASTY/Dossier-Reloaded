local _,ns=...
-- BL-09b Sharing components and packages in the game (owner 12.12.2026). Sending happens only when the
-- player presses a send button, over the client's add-on channel (invisible add-on messages, own prefix),
-- to one player, the group, the raid or the guild. Received definitions are never stored or executed on
-- arrival: they open the normal import dialog with its check and preview, and only "Save" keeps them.
-- No chat text is read; only add-on messages with Dossier's prefix are handled, nothing is recorded.
local S=ns.UI.Standalone
local L=ns.Locale
local H=ns.NexusShare
local function T(key,...) return L.get(key,...) end

local TEXT={
    de={MENU_SHARE="Im Spiel teilen …",WS_SEND="Im Spiel teilen",SHARE_TITLE="Im Spiel teilen",
        SHARE_WHAT="Wird geteilt: %s (%s)",SHARE_TARGET="Spielername (für „An Spieler“)",
        SHARE_WHISPER="An Spieler",SHARE_PARTY="Gruppe",SHARE_RAID="Schlachtzug",SHARE_GUILD="Gilde",
        SHARE_NOTE="Übertragen wird nur diese Definition, keine aufgezeichneten Daten. Der Empfänger braucht Dossier und sieht vor dem Übernehmen eine Vorschau.",
        SHARE_SENDING="Sende … %d von %d Teilen",SHARE_SENT="Gesendet (%d Teile).",SHARE_BUSY="Es läuft bereits eine Übertragung.",
        SHARE_NO_API="Dieser Client bietet keinen Add-on-Kanal.",SHARE_NO_TARGET="Bitte einen Spielernamen eingeben.",
        SHARE_NO_GROUP="Du bist in keiner Gruppe.",SHARE_NO_RAID="Du bist in keinem Schlachtzug.",SHARE_NO_GUILD="Du bist in keiner Gilde.",
        SHARE_TOO_LARGE="Zu groß zum Teilen im Spiel. Bitte als Text exportieren.",SHARE_FAILED="Senden fehlgeschlagen.",
        SHARE_FROM="Empfangen von %s. Bitte prüfen und nur bei Vertrauen übernehmen.",SHARE_EMPTY="Nichts zum Teilen.",
        SHARE_KIND_component="Baustein",SHARE_KIND_package="Paket",SHARE_KIND_workspace="Workspace mit Anordnung"},
    en={MENU_SHARE="Share in game …",WS_SEND="Share in game",SHARE_TITLE="Share in game",
        SHARE_WHAT="Sharing: %s (%s)",SHARE_TARGET="Player name (for “To player”)",
        SHARE_WHISPER="To player",SHARE_PARTY="Party",SHARE_RAID="Raid",SHARE_GUILD="Guild",
        SHARE_NOTE="Only this definition is sent, never recorded data. The receiver needs Dossier and sees a preview before saving.",
        SHARE_SENDING="Sending … %d of %d parts",SHARE_SENT="Sent (%d parts).",SHARE_BUSY="A transfer is already running.",
        SHARE_NO_API="This client offers no add-on channel.",SHARE_NO_TARGET="Please enter a player name.",
        SHARE_NO_GROUP="You are not in a group.",SHARE_NO_RAID="You are not in a raid.",SHARE_NO_GUILD="You are not in a guild.",
        SHARE_TOO_LARGE="Too large to share in game. Please export as text.",SHARE_FAILED="Sending failed.",
        SHARE_FROM="Received from %s. Please check it and save only if you trust it.",SHARE_EMPTY="Nothing to share.",
        SHARE_KIND_component="Component",SHARE_KIND_package="Package",SHARE_KIND_workspace="Workspace with layout"}}
for lang,t in pairs(TEXT) do for k,v in pairs(t) do L.TEXT[lang][k]=v end end

local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b=pcall(fn,...)
    if ok then return a,b end
end
local function api() return type(C_ChatInfo)=="table" and type(C_ChatInfo.SendAddonMessage)=="function" end
local function lang() return L.lang and L.lang() or "de" end

-- Sending -------------------------------------------------------------------------------------------------
S.SHARE_BURST,S.SHARE_INTERVAL=4,1.2 -- stays below the client's per-prefix add-on message budget
local outgoing
local serial=0
function S.PumpShare(limit)
    local o=outgoing
    if not o then return end
    local n=0
    while o.next<=#o.parts and n<(limit or 1) do
        local ok=call(C_ChatInfo.SendAddonMessage,H.PREFIX,o.parts[o.next],o.channel,o.target)
        if ok==false then outgoing=nil; if o.done then o.done(false) end; return end
        o.next=o.next+1
        n=n+1
        if o.progress then o.progress(o.next-1,#o.parts) end
    end
    if o.next>#o.parts then
        outgoing=nil
        if o.ticker and o.ticker.Cancel then o.ticker:Cancel() end
        if o.done then o.done(true,#o.parts) end
    end
end
-- Returns true or nil, text key.
function S.SendShared(text,channel,target,progress,done)
    if not api() then return nil,"SHARE_NO_API" end
    if outgoing then return nil,"SHARE_BUSY" end
    if channel=="WHISPER" then
        target=type(target)=="string" and target:gsub("^%s+",""):gsub("%s+$","") or ""
        if target=="" or #target>48 or target:find("[%s|]") then return nil,"SHARE_NO_TARGET" end
    elseif channel=="PARTY" then
        if call(IsInGroup)~=true then return nil,"SHARE_NO_GROUP" end
        target=nil
    elseif channel=="RAID" then
        if call(IsInRaid)~=true then return nil,"SHARE_NO_RAID" end
        target=nil
    elseif channel=="GUILD" then
        if call(IsInGuild)~=true then return nil,"SHARE_NO_GUILD" end
        target=nil
    else return nil,"SHARE_FAILED" end
    serial=serial%9999+1
    local parts,why=H.fragment(text,string.format("%x%d",math.floor(tonumber(call(GetTime)) or 0)%4096,serial))
    if not parts then return nil,why=="too-large" and "SHARE_TOO_LARGE" or "SHARE_EMPTY" end
    outgoing={parts=parts,next=1,channel=channel,target=target,progress=progress,done=done}
    local o=outgoing
    S.PumpShare(S.SHARE_BURST)
    if outgoing==o and C_Timer and type(C_Timer.NewTicker)=="function" then
        o.ticker=C_Timer.NewTicker(S.SHARE_INTERVAL,function() S.PumpShare(1) end)
    end
    return true
end

function S.OpenShare(text,title,kind)
    local Theme=ns.Theme
    local d=S.shareDialog
    if not d then
        d=S.Dialog(T("SHARE_TITLE"),470,236)
        d.what=Theme.CreateText(d,"GameFontHighlightSmall","text")
        d.what:SetPoint("TOPLEFT",14,-38); d.what:SetPoint("RIGHT",-14,0); d.what:SetJustifyH("LEFT")
        local label=Theme.CreateText(d,"GameFontHighlightSmall","muted")
        label:SetPoint("TOPLEFT",14,-62); label:SetText(T("SHARE_TARGET"))
        d.target=CreateFrame("EditBox",nil,d,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(d.target,"dark","border")
        d.target:SetPoint("TOPLEFT",14,-79); d.target:SetSize(220,24)
        d.target:SetFontObject("GameFontHighlightSmall")
        d.target:SetTextInsets(8,8,0,0); d.target:SetAutoFocus(false); d.target:SetMaxLetters(48)
        d.target:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        d.note=Theme.CreateText(d,"GameFontHighlightSmall","muted")
        d.note:SetPoint("TOPLEFT",14,-112); d.note:SetPoint("RIGHT",-14,0); d.note:SetJustifyH("LEFT")
        d.note:SetText(T("SHARE_NOTE"))
        d.status=Theme.CreateText(d,"GameFontHighlightSmall","accent")
        d.status:SetPoint("TOPLEFT",14,-160); d.status:SetPoint("RIGHT",-14,0); d.status:SetJustifyH("LEFT")
        local function send(channel)
            local ok,why=S.SendShared(rawget(d,"text"),channel,d.target:GetText(),
                function(i,n) d.status:SetText(T("SHARE_SENDING",i,n)) end,
                function(success,n) d.status:SetText(success and T("SHARE_SENT",n) or T("SHARE_FAILED")) end)
            if not ok then d.status:SetText(T(why)) end
        end
        d.buttons={}
        local prev
        for _,c in ipairs({{"WHISPER","SHARE_WHISPER"},{"PARTY","SHARE_PARTY"},{"RAID","SHARE_RAID"},{"GUILD","SHARE_GUILD"}}) do
            local b=Theme.CreateButton(d,T(c[2]),104,24,c[1]=="WHISPER" and "primary" or "default",function() send(c[1]) end)
            if prev then b:SetPoint("LEFT",prev,"RIGHT",6,0) else b:SetPoint("BOTTOMLEFT",14,12) end
            d.buttons[c[1]]=b
            prev=b
        end
        S.shareDialog=d
    end
    d.text=text
    d.what:SetText(T("SHARE_WHAT",title or "?",T("SHARE_KIND_"..(kind or "component"))))
    d.status:SetText(api() and "" or T("SHARE_NO_API"))
    S.ShowWindowChild(d)
    return d
end

function S.ShareItem(index)
    local Spec=ns.NexusSpec
    local item=Spec.items(S.activeWorkspace())[index]
    local def=item and Spec.get(item.ref)
    if not def then return nil end
    local out=Spec.exportItem(def,item,lang())
    return S.OpenShare(Spec.encode(out),out.title or def.title,"component")
end
-- The whole workspace (pages, arrangement, notes and the player's own components), as workspace/2.
function S.ShareWorkspace(ws)
    ws=ws or S.activeWorkspace()
    local index=1
    for i,x in ipairs(S.nexus().workspaces) do if x==ws then index=i end end
    local name=S.workspaceName(ws,index)
    local text=ns.NexusSpec.encode(ns.NexusLayout.export(ws,name))
    return S.OpenShare(text,name,"workspace")
end

-- Receiving -----------------------------------------------------------------------------------------------
local receiver=H.receiver()
local pending={}
local lastFrom={}
S.SHARE_PENDING,S.SHARE_COOLDOWN=3,20
local CHANNELS={WHISPER=true,PARTY=true,RAID=true,GUILD=true,INSTANCE_CHAT=true}
local function own(sender)
    local me=call(UnitName,"player")
    local short=type(sender)=="string" and sender:match("^([^%-]+)") or sender
    return me and short==me
end
local function showNext()
    local d=S.importDialog
    if d and d:IsShown() and rawget(d,"shared") then return end
    local item=table.remove(pending,1)
    if not item then return end
    d=S.OpenImport()
    d.shared=true
    d.edit:SetText(item.text)
    -- set after SetText: its change handler clears the previous result
    local result,preview=S.CheckImport(item.text)
    d.result=result
    d.status:SetText(T("SHARE_FROM",item.from).."\n"..(preview or ""))
    if result then d.save:Enable() else d.save:Disable() end
    if not rawget(d,"shareHooked") and d.HookScript then
        d.shareHooked=true
        d:HookScript("OnHide",function() d.shared=nil; showNext() end)
    end
end
S.ShowNextShared=showNext
-- One add-on message. Returns the receiver status for tests and diagnostics.
function S.OnShareMessage(prefix,message,channel,sender)
    if prefix~=H.PREFIX or not CHANNELS[channel] or type(sender)~="string" or own(sender) then return nil,"ignored" end
    local now=tonumber(call(GetTime)) or 0
    local status,value=receiver:accept(sender,message,now)
    if status~="done" then
        if not status and ns.Diag then ns.Diag.info("nexus","share fragment rejected: %s",tostring(value)) end
        return status,value
    end
    if lastFrom[sender] and now-lastFrom[sender]<S.SHARE_COOLDOWN then return nil,"cooldown" end
    if #pending>=S.SHARE_PENDING then return nil,"queue" end
    local info,errs=H.inspect(value)
    if not info then
        if ns.Diag then ns.Diag.info("nexus","shared definition rejected") end
        return nil,"invalid"
    end
    lastFrom[sender]=now
    local short=sender:match("^([^%-]+)") or sender
    pending[#pending+1]={text=value,from=short}
    showNext()
    return "done",info
end

if type(C_ChatInfo)=="table" and type(C_ChatInfo.RegisterAddonMessagePrefix)=="function" then
    call(C_ChatInfo.RegisterAddonMessagePrefix,H.PREFIX)
end
if type(CreateFrame)=="function" then
    local f=CreateFrame("Frame")
    if f and f.RegisterEvent then
        f:RegisterEvent("CHAT_MSG_ADDON")
        f:SetScript("OnEvent",function(_,_,prefix,message,channel,sender)
            if prefix==H.PREFIX then S.OnShareMessage(prefix,message,channel,sender) end
        end)
    end
end
